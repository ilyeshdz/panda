import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../core/context/attachment.dart';
import '../../../core/events/generation_event.dart';
import '../../../core/tools/tool_models.dart';
import '../../conversations/conversation_providers.dart';

enum ActivityTab {
  overview('Overview'),
  sources('Sources'),
  searches('Searches'),
  tools('Tools'),
  files('Files');

  const ActivityTab(this.label);

  final String label;
}

/// Optional collapsible right-side Activity & Sources panel summarizing
/// everything Panda did across the current conversation.
class ActivityPanel extends ConsumerStatefulWidget {
  const ActivityPanel({super.key, this.onClose});

  final VoidCallback? onClose;

  @override
  ConsumerState<ActivityPanel> createState() => _ActivityPanelState();
}

class _ActivityPanelState extends ConsumerState<ActivityPanel> {
  ActivityTab _tab = ActivityTab.overview;

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final conv = ref.watch(activeConversationProvider);

    final allRecords = <ToolExecutionRecord>[
      for (final msg in conv?.messages ?? const []) ...msg.toolRecords,
    ];
    final allSources = <WebSource>[
      for (final msg in conv?.messages ?? const []) ...msg.sources,
      for (final r in allRecords) ...r.sources,
    ];
    final uniqueSources = <String, WebSource>{
      for (final s in allSources)
        if (s.url.isNotEmpty) s.url: s,
    }.values.toList();

    final searches = allRecords
        .where((r) => r.toolId == 'web_search' && (r.query?.isNotEmpty ?? false))
        .toList();

    final attachedFiles = <ChatAttachment>[
      for (final msg in conv?.messages ?? const [])
        ...msg.attachments.where((a) => a.type != AttachmentType.action),
    ];
    final generatedFiles = <GeneratedFileArtifact>[
      for (final r in allRecords) ...r.generatedFiles,
    ];

    return Container(
      key: const Key('activity_panel'),
      color: surfaces.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: InlineAiTheme.titleBarHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
              child: Row(
                children: [
                  Text(
                    'Activity',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                  const Spacer(),
                  if (widget.onClose != null)
                    Semantics(
                      button: true,
                      label: 'Close activity panel',
                      child: ShadIconButton.ghost(
                        width: 28,
                        height: 28,
                        icon: Icon(
                          LucideIcons.x,
                          size: 15,
                          color: theme.colorScheme.mutedForeground,
                        ),
                        onPressed: widget.onClose,
                      ),
                    ),
                ],
              ),
            ),
          ),
          // 5 tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                for (final tab in ActivityTab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 2, bottom: 8),
                    child: GestureDetector(
                      key: Key('activity_tab_${tab.name}'),
                      onTap: () => setState(() => _tab = tab),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 110),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _tab == tab ? surfaces.selectedFill : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tab.label,
                          style: theme.textTheme.small.copyWith(
                            fontSize: 12,
                            fontWeight: _tab == tab
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: _tab == tab
                                ? theme.colorScheme.foreground
                                : theme.colorScheme.mutedForeground,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(height: 1, color: surfaces.hairline),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: switch (_tab) {
                ActivityTab.overview => _OverviewSection(
                  searchCount: searches.length,
                  sourceCount: uniqueSources.length,
                  toolCount: allRecords.length,
                  fileCount: attachedFiles.length + generatedFiles.length,
                ),
                ActivityTab.sources => _SourcesSection(
                  sources: uniqueSources,
                  onOpen: _openUrl,
                ),
                ActivityTab.searches => _SearchesSection(searches: searches),
                ActivityTab.tools => _ToolsSection(records: allRecords),
                ActivityTab.files => _FilesSection(
                  attached: attachedFiles,
                  generated: generatedFiles,
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewSection extends StatelessWidget {
  const _OverviewSection({
    required this.searchCount,
    required this.sourceCount,
    required this.toolCount,
    required this.fileCount,
  });

  final int searchCount;
  final int sourceCount;
  final int toolCount;
  final int fileCount;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);

    Widget stat(IconData icon, String label, int count) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaces.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: theme.colorScheme.mutedForeground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: theme.textTheme.small.copyWith(fontSize: 12.5)),
          ),
          Text(
            '$count',
            style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stat(LucideIcons.globe, 'Web searches', searchCount),
        const SizedBox(height: 8),
        stat(LucideIcons.link2, 'Sources discovered', sourceCount),
        const SizedBox(height: 8),
        stat(LucideIcons.wrench, 'Tool runs', toolCount),
        const SizedBox(height: 8),
        stat(LucideIcons.fileText, 'Files referenced & generated', fileCount),
      ],
    );
  }
}

class _SourcesSection extends StatelessWidget {
  const _SourcesSection({required this.sources, required this.onOpen});

  final List<WebSource> sources;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    if (sources.isEmpty) {
      return Text(
        'No web sources used in this conversation yet.',
        style: theme.textTheme.muted.copyWith(fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final src in sources) ...[
          GestureDetector(
            onTap: () => onOpen(src.url),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: surfaces.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: surfaces.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      src.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.small.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      src.domain,
                      style: theme.textTheme.muted.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _SearchesSection extends StatelessWidget {
  const _SearchesSection({required this.searches});

  final List<ToolExecutionRecord> searches;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    if (searches.isEmpty) {
      return Text(
        'No web searches yet.',
        style: theme.textTheme.muted.copyWith(fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in searches) ...[
          Row(
            children: [
              Icon(
                LucideIcons.search,
                size: 13,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.query ?? s.summary,
                  style: theme.textTheme.small.copyWith(fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ToolsSection extends StatelessWidget {
  const _ToolsSection({required this.records});

  final List<ToolExecutionRecord> records;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    if (records.isEmpty) {
      return Text(
        'No tools have run in this conversation yet.',
        style: theme.textTheme.muted.copyWith(fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in records) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: surfaces.canvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: surfaces.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.toolName,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  r.summary,
                  style: theme.textTheme.muted.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _FilesSection extends StatelessWidget {
  const _FilesSection({required this.attached, required this.generated});

  final List<ChatAttachment> attached;
  final List<GeneratedFileArtifact> generated;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    if (attached.isEmpty && generated.isEmpty) {
      return Text(
        'No files attached or generated yet.',
        style: theme.textTheme.muted.copyWith(fontSize: 12.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (attached.isNotEmpty) ...[
          Text(
            'Attached',
            style: theme.textTheme.muted.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          for (final a in attached) ...[
            Row(
              children: [
                Icon(
                  a.type == AttachmentType.folder
                      ? LucideIcons.folder
                      : LucideIcons.fileText,
                  size: 13.5,
                  color: theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (generated.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Generated',
            style: theme.textTheme.muted.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          for (final g in generated) ...[
            Row(
              children: [
                Icon(
                  LucideIcons.fileCode2,
                  size: 13.5,
                  color: theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    g.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}
