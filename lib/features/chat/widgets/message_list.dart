import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show SelectableText;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/shimmer_status.dart';
import '../../../core/context/attachment.dart';
import '../../../core/inference/inference_engine.dart';
import '../../../core/tools/tool_models.dart';
import '../../conversations/conversation_models.dart';
import '../../conversations/conversation_providers.dart';
import '../../settings/settings_providers.dart';
import 'message_minimap.dart';
import 'panda_markdown.dart';
import 'reasoning_card.dart';
import 'tool_cards.dart';

class MessageList extends ConsumerStatefulWidget {
  const MessageList({super.key});

  @override
  ConsumerState<MessageList> createState() => _MessageListState();
}

class _MessageListState extends ConsumerState<MessageList> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _userMessageKeys = {};
  int _activePromptIndex = 0;
  int _lastMessageCount = 0;
  bool _userScrolledAway = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    _userScrolledAway = pos.maxScrollExtent - pos.pixels > 96;
  }

  void _scrollToBottomIfFollowing() {
    if (_userScrolledAway || !_scrollController.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients || _userScrolledAway) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _jumpToPrompt(int index, List<ChatMessage> userMessages) {
    if (index < 0 || index >= userMessages.length) return;
    setState(() => _activePromptIndex = index);
    final key = _userMessageKeys[userMessages[index].id];
    final targetContext = key?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
      return;
    }
    if (_scrollController.hasClients && userMessages.length > 1) {
      final fraction = index / (userMessages.length - 1);
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent * fraction,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final conversation = ref.watch(activeConversationProvider);
    final chatState = ref.watch(chatControllerProvider);
    final settings = ref.watch(settingsProvider);

    if (conversation == null || conversation.messages.isEmpty) {
      return const SizedBox.shrink();
    }

    final userMessages = conversation.messages
        .where((m) => m.role == ChatRole.user)
        .toList();
    for (final m in userMessages) {
      _userMessageKeys.putIfAbsent(m.id, GlobalKey.new);
    }

    if (conversation.messages.length != _lastMessageCount) {
      _lastMessageCount = conversation.messages.length;
      if (userMessages.isNotEmpty) {
        _activePromptIndex = userMessages.length - 1;
      }
      _userScrolledAway = false;
    }

    if (chatState.isGenerating) {
      _scrollToBottomIfFollowing();
    }

    return Stack(
      children: [
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: InlineAiTheme.maxContentWidth,
              ),
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(22, 16, 36, 24),
                itemCount: conversation.messages.length,
                itemBuilder: (context, index) {
                  final message = conversation.messages[index];
                  final isLastAssistant =
                      index == conversation.messages.length - 1 &&
                      message.role == ChatRole.assistant;
                  final anchorKey = message.role == ChatRole.user
                      ? _userMessageKeys[message.id]
                      : null;

                  return _MessageItem(
                    key: anchorKey ?? ValueKey(message.id),
                    message: message,
                    isStreaming: isLastAssistant && chatState.isGenerating,
                    chatState: isLastAssistant ? chatState : null,
                    fontScale: settings.chatFontScale,
                    animate: !settings.reducedMotion,
                    onApproveTool: () => ref
                        .read(chatControllerProvider.notifier)
                        .resolvePendingApproval(true),
                    onDenyTool: () => ref
                        .read(chatControllerProvider.notifier)
                        .resolvePendingApproval(false),
                    onRegenerate: isLastAssistant && !chatState.isGenerating
                        ? () => ref
                              .read(chatControllerProvider.notifier)
                              .regenerateLastResponse()
                        : null,
                  );
                },
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Center(
            child: MessageMinimap(
              prompts: userMessages.map((m) => m.content).toList(),
              activeIndex: _activePromptIndex.clamp(
                0,
                userMessages.isEmpty ? 0 : userMessages.length - 1,
              ),
              onJumpTo: (idx) => _jumpToPrompt(idx, userMessages),
            ),
          ),
        ),
      ],
    );
  }
}

class _MessageItem extends StatelessWidget {
  const _MessageItem({
    super.key,
    required this.message,
    required this.isStreaming,
    this.chatState,
    this.fontScale = 1.0,
    this.animate = true,
    this.onApproveTool,
    this.onDenyTool,
    this.onRegenerate,
  });

  final ChatMessage message;
  final bool isStreaming;
  final ChatRunState? chatState;
  final double fontScale;
  final bool animate;
  final VoidCallback? onApproveTool;
  final VoidCallback? onDenyTool;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final isUser = message.role == ChatRole.user;

    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (message.attachments.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.end,
                    children: [
                      for (final att in message.attachments)
                        ShadBadge.outline(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                att.type == AttachmentType.folder
                                    ? LucideIcons.folder
                                    : att.type == AttachmentType.action
                                    ? LucideIcons.layers
                                    : LucideIcons.fileText,
                                size: 11,
                              ),
                              const SizedBox(width: 4),
                              Text(att.label),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: surfaces.userBubble,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SelectableText(
                    message.content,
                    style: theme.textTheme.p.copyWith(
                      fontSize: 15 * fontScale,
                      height: 1.45,
                      color: theme.colorScheme.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final liveReasoning =
        (isStreaming && (chatState?.liveReasoning.isNotEmpty ?? false))
        ? chatState!.liveReasoning
        : (message.reasoningText ?? '');
    final isReasoningActive =
        isStreaming && (chatState?.isReasoningActive ?? false);

    // Show live tool executions immediately, independent of Thinking!
    final visibleToolRecords =
        (isStreaming && (chatState?.liveToolRecords.isNotEmpty ?? false))
        ? chatState!.liveToolRecords
        : message.toolRecords;

    final activePhase = chatState?.phase ?? ChatActivityPhase.thinking;
    final showActivity =
        isStreaming &&
        (chatState?.pendingApproval != null ||
            activePhase == ChatActivityPhase.downloadingModel ||
            activePhase == ChatActivityPhase.loadingModel ||
            (!isReasoningActive && message.content.isEmpty));

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (visibleToolRecords.isNotEmpty)
            ToolRecordsList(
              records: visibleToolRecords,
              fontScale: fontScale,
              animate: animate,
            ),
          if (isReasoningActive || liveReasoning.isNotEmpty)
            ReasoningCard(
              reasoningText: liveReasoning,
              isActive: isReasoningActive,
              startedAt: chatState?.reasoningStartedAt,
              durationMs: message.reasoningDurationMs,
              fontScale: fontScale,
              animate: animate,
            ),
          if (showActivity)
            InlineActivityIndicator(
              phase: activePhase,
              phaseDetail: chatState?.phaseDetail,
              inlineDownload: chatState?.inlineDownload,
              pendingApproval: chatState?.pendingApproval,
              onApprove: onApproveTool,
              onDeny: onDenyTool,
              animate: animate,
            ),
          if (message.content.isNotEmpty)
            PandaMarkdownView(
              data: message.content,
              isStreaming: isStreaming,
              fontScale: fontScale,
              isError: message.isError,
            ),
          if (!isStreaming && message.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (message.sourceCaption != null) ...[
                  Text(
                    message.sourceCaption!,
                    style: theme.textTheme.muted.copyWith(fontSize: 11.5),
                  ),
                  const SizedBox(width: 8),
                ],
                Semantics(
                  button: true,
                  label: 'Copy response',
                  child: ShadIconButton.ghost(
                    width: 26,
                    height: 26,
                    icon: Icon(
                      LucideIcons.copy,
                      size: 13,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: message.content));
                      ShadToaster.of(context).show(
                        const ShadToast(
                          description: Text('Copied to clipboard'),
                        ),
                      );
                    },
                  ),
                ),
                if (onRegenerate != null)
                  Semantics(
                    button: true,
                    label: 'Regenerate response',
                    child: ShadIconButton.ghost(
                      width: 26,
                      height: 26,
                      icon: Icon(
                        LucideIcons.rotateCw,
                        size: 13,
                        color: theme.colorScheme.mutedForeground,
                      ),
                      onPressed: onRegenerate,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
