import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart'
    show InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:path/path.dart' as p;
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../app/widgets/panda_controls.dart';
import '../../../core/context/attachment.dart';
import '../../../core/context/built_in_actions.dart';
import '../../../core/context/workspace_file_index.dart';
import '../../../core/speech/speech_engine.dart';
import '../../conversations/conversation_providers.dart';
import '../../models/model_providers.dart';
import '../../projects/project_providers.dart';
import '../../settings/settings_providers.dart';
import 'mention_overlay.dart';
import 'model_selector.dart';

const _uuid = Uuid();

/// Clean, rounded composer inspired by Screenshots 1 & 2 with accurately
/// anchored popovers (`ShadAnchor`) and subtle Auto-mode visual feedback.
class ComposerBar extends ConsumerStatefulWidget {
  const ComposerBar({
    super.key,
    this.onSubmitted,
    this.openPopoversBelow = false,
    this.hintText,
  });

  final VoidCallback? onSubmitted;

  /// True when centered on the empty home hero so menus open cleanly below.
  final bool openPopoversBelow;
  final String? hintText;

  @override
  ConsumerState<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends ConsumerState<ComposerBar> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ShadPopoverController _plusController = ShadPopoverController();
  final ShadPopoverController _toolsController = ShadPopoverController();

  final List<ChatAttachment> _attachments = [];
  MentionMatch? _activeMention;
  MentionMatch? _activeFileMention;
  int _selectedMentionIndex = 0;
  List<IndexedFileEntry> _indexedFiles = const [];
  String _indexedFoldersKey = '';

  VoiceInputStatus _voiceStatus = VoiceInputStatus.idle;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _focusNode.dispose();
    _plusController.dispose();
    _toolsController.dispose();
    super.dispose();
  }

  Future<void> _ensureFileIndex() async {
    final project = ref.read(activeProjectProvider);
    final folders = project?.authorizedFolderPaths ?? const <String>[];
    final extraFiles = project?.attachedFilePaths ?? const <String>[];
    final key = '${folders.join('|')}||${extraFiles.join('|')}';
    if (key == _indexedFoldersKey) return;
    _indexedFoldersKey = key;
    if (folders.isEmpty && extraFiles.isEmpty) {
      if (mounted) setState(() => _indexedFiles = const []);
      return;
    }
    final entries = await const WorkspaceFileIndex().indexFolders(
      authorizedFolders: folders,
      extraFiles: extraFiles,
    );
    if (mounted && _indexedFoldersKey == key) {
      setState(() => _indexedFiles = entries);
    }
  }

  void _onTextChanged() {
    final selection = _textController.selection;
    final cursor = selection.baseOffset >= 0
        ? selection.baseOffset
        : _textController.text.length;
    final atMatch = findActiveMention(_textController.text, cursor);
    final fileMatch =
        atMatch == null ? findActiveFileMention(_textController.text, cursor) : null;

    if (fileMatch != null) {
      _ensureFileIndex();
    }

    final changed =
        _activeMention?.query != atMatch?.query ||
        (_activeMention == null) != (atMatch == null) ||
        _activeFileMention?.query != fileMatch?.query ||
        (_activeFileMention == null) != (fileMatch == null);

    if (changed) {
      setState(() {
        _activeMention = atMatch;
        _activeFileMention = fileMatch;
        _selectedMentionIndex = 0;
      });
    } else {
      setState(() {});
    }
  }

  List<MentionItem> get _mentionItems {
    final fileMatch = _activeFileMention;
    if (fileMatch != null) {
      final hits = WorkspaceFileIndex.search(_indexedFiles, fileMatch.query);
      final items = <MentionItem>[
        for (final entry in hits)
          MentionItem(
            id: 'file:${entry.absolutePath}',
            kind: MentionItemKind.attachment,
            title: entry.name,
            subtitle: entry.relativePath,
            icon: LucideIcons.fileText,
            attachment: ChatAttachment(
              id: 'file:${entry.absolutePath}',
              type: AttachmentType.file,
              label: entry.name,
              path: entry.absolutePath,
            ),
          ),
      ];
      items.add(
        const MentionItem(
          id: 'pick:file_from_hash',
          kind: MentionItemKind.pickFile,
          title: 'Attach file…',
          subtitle: 'Browse files on your Mac',
          icon: LucideIcons.paperclip,
        ),
      );
      return items;
    }

    final match = _activeMention;
    if (match == null) return const [];
    return buildMentionItems(
      query: match.query,
      knownAttachments: _attachments,
    );
  }

  void _addAttachment(ChatAttachment attachment) {
    if (_attachments.any((a) => a.id == attachment.id)) return;
    setState(() {
      _attachments.add(attachment);
    });
  }

  void _removeAttachment(String id) {
    setState(() {
      _attachments.removeWhere((a) => a.id == id);
    });
  }

  Future<void> _pickFiles() async {
    _plusController.hide();
    try {
      final result = await FilePicker.pickFiles();
      if (result.isEmpty) return;
      for (final file in result) {
        final filePath = file.path;
        final label = file.name.isNotEmpty
            ? file.name
            : (filePath != null ? p.basename(filePath) : 'File');
        _addAttachment(
          ChatAttachment(
            id: 'file:${filePath ?? _uuid.v4()}',
            type: AttachmentType.file,
            label: label,
            path: filePath,
          ),
        );
      }
    } catch (error) {
      _showToast('Could not attach files', error.toString());
    }
  }

  Future<void> _pickFolder() async {
    _plusController.hide();
    try {
      final folderUri = await FilePicker.pickDirectory();
      if (folderUri == null) return;
      final folderPath = folderUri.scheme == 'file'
          ? folderUri.toFilePath()
          : folderUri.toString();
      if (folderPath.isEmpty) return;
      _addAttachment(
        ChatAttachment(
          id: 'folder:$folderPath',
          type: AttachmentType.folder,
          label: p.basename(folderPath),
          path: folderPath,
        ),
      );
    } catch (error) {
      _showToast('Could not attach folder', error.toString());
    }
  }

  void _toggleAction(BuiltInAction action) {
    final id = 'action:${action.id}';
    final exists = _attachments.any((a) => a.id == id);
    setState(() {
      if (exists) {
        _attachments.removeWhere((a) => a.id == id);
      } else {
        _attachments.add(action.toAttachment());
      }
    });
  }

  Future<void> _handleMentionSelect(MentionItem item) async {
    final match = _activeMention ?? _activeFileMention;
    if (match != null) {
      final updatedText = replaceMention(_textController.text, match);
      _textController.value = TextEditingValue(
        text: updatedText,
        selection: TextSelection.collapsed(
          offset: match.start.clamp(0, updatedText.length),
        ),
      );
    }
    setState(() {
      _activeMention = null;
      _activeFileMention = null;
      _selectedMentionIndex = 0;
    });

    switch (item.kind) {
      case MentionItemKind.action:
        if (item.action != null) _addAttachment(item.action!.toAttachment());
        break;
      case MentionItemKind.attachment:
        if (item.attachment != null) _addAttachment(item.attachment!);
        break;
      case MentionItemKind.pickFile:
        await _pickFiles();
        break;
      case MentionItemKind.pickFolder:
        await _pickFolder();
        break;
    }
    _focusNode.requestFocus();
  }

  Future<void> _handleVoiceToggle() async {
    final speech = ref.read(speechEngineProvider);
    if (!speech.isSupported) {
      _showToast(
        'Voice input unavailable here',
        'Offline Whisper voice input runs on desktop and mobile apps.',
      );
      return;
    }

    final recommendation = ref.read(modelRecommendationProvider);
    final speechModelId = recommendation?.speechModel.id ?? 'whisper-base';

    if (_voiceStatus == VoiceInputStatus.recording) {
      setState(() => _voiceStatus = VoiceInputStatus.transcribing);
      try {
        final transcript = await speech.stopAndTranscribe(speechModelId);
        if (!mounted) return;
        if (transcript.isNotEmpty) {
          final current = _textController.text;
          final spacer =
              current.isNotEmpty && !current.endsWith(' ') ? ' ' : '';
          final next = '$current$spacer$transcript';
          _textController.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
        }
        setState(() => _voiceStatus = VoiceInputStatus.idle);
      } on VoiceInputException catch (error) {
        if (!mounted) return;
        setState(() => _voiceStatus = VoiceInputStatus.idle);
        _showToast(
          error.isPermissionDenied
              ? 'Microphone access needed'
              : 'Voice transcription failed',
          error.message,
          actionLabel: error.isPermissionDenied ? 'Open Settings' : null,
          onAction: error.isPermissionDenied ? _openMicSettings : null,
        );
      } catch (error) {
        if (!mounted) return;
        setState(() => _voiceStatus = VoiceInputStatus.idle);
        _showToast('Voice transcription failed', error.toString());
      }
      return;
    }

    if (_voiceStatus != VoiceInputStatus.idle) return;

    try {
      final hasModel = await speech.isModelDownloaded(speechModelId);
      if (!hasModel) {
        setState(() => _voiceStatus = VoiceInputStatus.downloadingModel);
        _showToast(
          'Downloading offline voice model',
          'This only happens once. Audio stays on your device.',
        );
        await speech.downloadModel(speechModelId);
        await ref.read(modelDownloadsProvider.notifier).refresh();
      }

      if (!mounted) return;
      await speech.startRecording();
      setState(() => _voiceStatus = VoiceInputStatus.recording);
    } on VoiceInputException catch (error) {
      if (!mounted) return;
      setState(() => _voiceStatus = VoiceInputStatus.idle);
      _showToast(
        error.isPermissionDenied
            ? 'Microphone access needed'
            : (error.isNoDevice
                  ? 'No microphone found'
                  : 'Could not start voice input'),
        error.message,
        actionLabel: error.isPermissionDenied ? 'Open Settings' : null,
        onAction: error.isPermissionDenied ? _openMicSettings : null,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _voiceStatus = VoiceInputStatus.idle);
      _showToast('Could not start voice input', error.toString());
    }
  }

  Future<void> _openMicSettings() async {
    final uri = Uri.parse(
      'x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _submit() async {
    final text = _textController.text.trim();
    final attachments = List<ChatAttachment>.from(_attachments);
    if (text.isEmpty && attachments.isEmpty) return;

    _textController.clear();
    setState(() {
      _attachments.clear();
      _activeMention = null;
      _activeFileMention = null;
      _selectedMentionIndex = 0;
    });
    widget.onSubmitted?.call();
    await ref
        .read(chatControllerProvider.notifier)
        .sendMessage(text: text, attachments: attachments);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final mentionItems = _mentionItems;
    if (mentionItems.isNotEmpty) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() {
          _selectedMentionIndex =
              (_selectedMentionIndex + 1) % mentionItems.length;
        });
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() {
          _selectedMentionIndex =
              (_selectedMentionIndex - 1 + mentionItems.length) %
              mentionItems.length;
        });
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() {
          _activeMention = null;
          _activeFileMention = null;
          _selectedMentionIndex = 0;
        });
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.tab) {
        _handleMentionSelect(mentionItems[_selectedMentionIndex]);
        return KeyEventResult.handled;
      }
    }

    final enterToSend = ref.read(settingsProvider).enterToSend;
    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (enterToSend &&
        isEnter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _submit();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _showToast(
    String title,
    String description, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    ShadToaster.of(context).show(
      ShadToast(
        title: Text(title),
        description: Text(description),
        action: (actionLabel != null && onAction != null)
            ? ShadButton.outline(
                size: ShadButtonSize.sm,
                onPressed: onAction,
                child: Text(actionLabel),
              )
            : null,
      ),
    );
  }

  ShadAnchor _leftMenuAnchor() {
    if (widget.openPopoversBelow) {
      return const ShadAnchor(
        childAlignment: Alignment.topLeft,
        overlayAlignment: Alignment.bottomLeft,
        offset: Offset(0, 8),
      );
    }
    return const ShadAnchor(
      childAlignment: Alignment.bottomLeft,
      overlayAlignment: Alignment.topLeft,
      offset: Offset(0, -8),
    );
  }

  ShadDecoration _popoverDecoration(SurfaceTokens surfaces) {
    return ShadDecoration(
      color: surfaces.popover,
      border: ShadBorder.all(
        color: surfaces.hairline,
        radius: BorderRadius.circular(InlineAiTheme.popoverRadius),
      ),
      shadows: [
        BoxShadow(
          color: surfaces.popoverShadow,
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final chatState = ref.watch(chatControllerProvider);
    final mentionItems = _mentionItems;
    final isRecording = _voiceStatus == VoiceInputStatus.recording;
    final canSend =
        !chatState.isGenerating &&
        (_textController.text.trim().isNotEmpty || _attachments.isNotEmpty);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((_activeMention != null || _activeFileMention != null) &&
            mentionItems.isNotEmpty)
          MentionOverlay(
            items: mentionItems,
            selectedIndex: _selectedMentionIndex.clamp(
              0,
              mentionItems.length - 1,
            ),
            onSelect: _handleMentionSelect,
          ),
        AnimatedContainer(
          key: const Key('composer_card'),
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          decoration: BoxDecoration(
            color: surfaces.composer,
            borderRadius: BorderRadius.circular(InlineAiTheme.composerRadius),
            border: Border.all(
              color: isRecording
                  ? AiGradientPalette.rose.withValues(alpha: 0.7)
                  : surfaces.composerBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: isRecording
                    ? AiGradientPalette.rose.withValues(alpha: 0.14)
                    : surfaces.composerShadow,
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final att in _attachments)
                      _AttachmentChip(
                        attachment: att,
                        onRemove: () => _removeAttachment(att.id),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Material(
                type: MaterialType.transparency,
                child: Focus(
                  onKeyEvent: _handleKeyEvent,
                  child: TextField(
                    key: const Key('composer_input'),
                    controller: _textController,
                    focusNode: _focusNode,
                    minLines: 1,
                    maxLines: 7,
                    textInputAction: TextInputAction.newline,
                    style: theme.textTheme.p.copyWith(
                      fontSize: 15,
                      height: 1.45,
                      color: theme.colorScheme.foreground,
                    ),
                    cursorColor: theme.colorScheme.foreground,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 4,
                      ),
                      hintText: widget.hintText ?? 'Ask anything...',
                      hintStyle: theme.textTheme.p.copyWith(
                        fontSize: 15,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildPlusButton(context, surfaces),
                  Container(
                    width: 1,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: surfaces.hairline,
                  ),
                  _buildToolsButton(context, surfaces),
                  const SizedBox(width: 4),
                  _buildThinkingToggle(context, surfaces),
                  const Spacer(),
                  _buildMicButton(context),
                  const SizedBox(width: 4),
                  ModelSelector(preferBelow: widget.openPopoversBelow),
                  const SizedBox(width: 6),
                  _buildSendOrStopButton(context, chatState, canSend),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlusButton(BuildContext context, SurfaceTokens surfaces) {
    return ShadPopover(
      controller: _plusController,
      anchor: _leftMenuAnchor(),
      padding: const EdgeInsets.all(6),
      reverseDuration: InlineAiTheme.menuReverseDuration,
      effects: const [
        FadeEffect(
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
        ScaleEffect(
          begin: Offset(0.96, 0.96),
          end: Offset(1, 1),
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
      ],
      decoration: _popoverDecoration(surfaces),
      popover: (popoverContext) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 238, maxWidth: 264),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PopoverItem(
              key: const Key('plus_attach_files'),
              icon: LucideIcons.paperclip,
              title: 'Attach files',
              subtitle: 'Documents, notes, CSV, or code',
              onTap: _pickFiles,
            ),
            _PopoverItem(
              key: const Key('plus_attach_folder'),
              icon: LucideIcons.folderPlus,
              title: 'Attach folder',
              subtitle: 'Include a local project folder',
              onTap: _pickFolder,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Container(height: 1, color: surfaces.hairline),
            ),
            for (final action in kBuiltInActions.take(4))
              _PopoverItem(
                icon: LucideIcons.sparkles,
                title: action.title,
                subtitle: '@${action.handle}',
                onTap: () {
                  _plusController.hide();
                  _toggleAction(action);
                },
              ),
          ],
        ),
      ),
      child: PandaToolbarButton(
        key: const Key('composer_plus_button'),
        semanticLabel: 'Attach files, folders, or actions',
        icon: LucideIcons.plus,
        onPressed: _plusController.toggle,
      ),
    );
  }

  Widget _buildToolsButton(BuildContext context, SurfaceTokens surfaces) {
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    return ShadPopover(
      controller: _toolsController,
      anchor: _leftMenuAnchor(),
      padding: const EdgeInsets.all(6),
      reverseDuration: InlineAiTheme.menuReverseDuration,
      effects: const [
        FadeEffect(
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
        ScaleEffect(
          begin: Offset(0.96, 0.96),
          end: Offset(1, 1),
          duration: InlineAiTheme.menuDuration,
          curve: Curves.easeOutCubic,
        ),
      ],
      decoration: _popoverDecoration(surfaces),
      popover: (popoverContext) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 256, maxWidth: 288),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
              child: Text(
                'Capabilities',
                style: ShadTheme.of(context).textTheme.muted.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            _PopoverItem(
              icon: LucideIcons.globe,
              title: 'Web search',
              subtitle: 'Search the web when needed',
              selected: settings.enableWebSearch,
              onTap: () => settingsNotifier.update(
                (s) => s.copyWith(enableWebSearch: !s.enableWebSearch),
              ),
            ),
            _PopoverItem(
              icon: LucideIcons.terminal,
              title: 'Code execution',
              subtitle: 'Run code in an isolated sandbox',
              selected: settings.enableCodeExecution,
              onTap: () => settingsNotifier.update(
                (s) => s.copyWith(enableCodeExecution: !s.enableCodeExecution),
              ),
            ),
            _PopoverItem(
              icon: LucideIcons.table,
              title: 'Data processing',
              subtitle: 'Analyze CSV and JSON tables',
              selected: settings.enableDataProcessing,
              onTap: () => settingsNotifier.update(
                (s) =>
                    s.copyWith(enableDataProcessing: !s.enableDataProcessing),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Container(height: 1, color: surfaces.hairline),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
              child: Text(
                'Quick actions',
                style: ShadTheme.of(context).textTheme.muted.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            for (final action in kBuiltInActions.take(4))
              _PopoverItem(
                icon: LucideIcons.sparkles,
                title: action.title,
                subtitle: action.subtitle,
                selected: _attachments.any((a) => a.id == 'action:${action.id}'),
                onTap: () {
                  _toolsController.hide();
                  _toggleAction(action);
                },
              ),
          ],
        ),
      ),
      child: PandaToolbarButton(
        key: const Key('composer_tools_button'),
        semanticLabel: 'Tools and capabilities',
        icon: LucideIcons.slidersHorizontal,
        label: 'Tools',
        onPressed: _toolsController.toggle,
      ),
    );
  }

  Widget _buildThinkingToggle(BuildContext context, SurfaceTokens surfaces) {
    final settings = ref.watch(settingsProvider);
    final enabled = settings.thinkingModeEnabled;

    return PandaToolbarButton(
      key: const Key('composer_thinking_toggle'),
      semanticLabel: enabled ? 'Disable thinking mode' : 'Enable thinking mode',
      icon: LucideIcons.brain,
      label: 'Thinking',
      selected: enabled,
      accentActive: true,
      onPressed: () => ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(thinkingModeEnabled: !enabled)),
    );
  }

  Widget _buildMicButton(BuildContext context) {
    final theme = ShadTheme.of(context);
    final isRecording = _voiceStatus == VoiceInputStatus.recording;
    final isBusy =
        _voiceStatus == VoiceInputStatus.downloadingModel ||
        _voiceStatus == VoiceInputStatus.transcribing;

    return PandaToolbarButton(
      key: const Key('composer_mic_button'),
      semanticLabel: isRecording ? 'Stop voice recording' : 'Start voice input',
      enabled: !isBusy,
      selected: isRecording,
      leading: isBusy
          ? SizedBox(
              width: 14,
              height: 14,
              child: ShadProgress(
                minHeight: 3,
                backgroundColor: theme.colorScheme.border,
              ),
            )
          : Icon(
              isRecording ? LucideIcons.square : LucideIcons.mic,
              size: isRecording ? 13 : 16,
              color: isRecording
                  ? theme.colorScheme.destructive
                  : theme.colorScheme.foreground.withValues(alpha: 0.88),
            ),
      onPressed: isBusy ? null : _handleVoiceToggle,
    );
  }

  Widget _buildSendOrStopButton(
    BuildContext context,
    ChatRunState chatState,
    bool canSend,
  ) {
    final theme = ShadTheme.of(context);
    if (chatState.isGenerating) {
      return Semantics(
        button: true,
        label: 'Stop generation',
        child: ShadIconButton(
          key: const Key('composer_stop_button'),
          width: 32,
          height: 32,
          decoration: ShadDecoration(
            border: ShadBorder(radius: BorderRadius.circular(999)),
          ),
          icon: const Icon(LucideIcons.square, size: 12),
          onPressed: () =>
              ref.read(chatControllerProvider.notifier).stopGeneration(),
        ),
      );
    }

    return Semantics(
      button: true,
      enabled: canSend,
      label: 'Send message',
      child: ShadIconButton(
        key: const Key('composer_send_button'),
        width: 32,
        height: 32,
        enabled: canSend,
        decoration: ShadDecoration(
          border: ShadBorder(radius: BorderRadius.circular(999)),
        ),
        backgroundColor: canSend
            ? theme.colorScheme.primary
            : theme.colorScheme.muted,
        foregroundColor: canSend
            ? theme.colorScheme.primaryForeground
            : theme.colorScheme.mutedForeground,
        icon: const Icon(LucideIcons.arrowUp, size: 15),
        onPressed: canSend ? _submit : null,
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.attachment, required this.onRemove});

  final ChatAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final icon = switch (attachment.type) {
      AttachmentType.file => LucideIcons.fileText,
      AttachmentType.folder => LucideIcons.folder,
      AttachmentType.action => LucideIcons.sparkles,
    };

    return Container(
      key: Key('attachment_chip_${attachment.id}'),
      padding: const EdgeInsets.fromLTRB(9, 4, 4, 4),
      decoration: BoxDecoration(
        color: surfaces.sidebar,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: theme.colorScheme.mutedForeground),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              attachment.label,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.small.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 2),
          GestureDetector(
            onTap: onRemove,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                LucideIcons.x,
                size: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PopoverItem extends StatefulWidget {
  const _PopoverItem({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool selected;

  @override
  State<_PopoverItem> createState() => _PopoverItemState();
}

class _PopoverItemState extends State<_PopoverItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _hovered ? surfaces.hoverFill : null,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 15,
                color: widget.selected
                    ? theme.colorScheme.foreground
                    : theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: theme.textTheme.small.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (widget.selected) ...[
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: theme.colorScheme.foreground,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
