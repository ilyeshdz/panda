import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/ai_gradient.dart';
import '../../../app/widgets/shimmer_status.dart';
import '../../../core/events/generation_event.dart';
import '../../../core/models/ai_model.dart';
import '../../../core/tools/tool_models.dart';

Future<void> _openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Renders rich, human-friendly cards for each tool executed during a turn,
/// including live `preparing` / `running` / `succeeded` / `failed` / `cancelled`
/// status badges directly from the tool orchestrator.
class ToolRecordsList extends StatelessWidget {
  const ToolRecordsList({
    super.key,
    required this.records,
    this.fontScale = 1.0,
    this.animate = true,
  });

  final List<ToolExecutionRecord> records;
  final double fontScale;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final record in records) ...[
          switch (record.toolId) {
            'web_search' => _WebSearchCard(
              record: record,
              fontScale: fontScale,
              animate: animate,
            ),
            'web_fetch' || 'web_browse' => _WebFetchCard(
              record: record,
              fontScale: fontScale,
              animate: animate,
            ),
            'code_execution' || 'run_code' => _CodeExecutionCard(
              record: record,
              fontScale: fontScale,
              animate: animate,
            ),
            final id when id.startsWith('memory_') => _MemoryPill(
              record: record,
              animate: animate,
            ),
            _ => _GenericToolCard(
              record: record,
              fontScale: fontScale,
              animate: animate,
            ),
          },
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ToolStatusBadge extends StatelessWidget {
  const _ToolStatusBadge({required this.status, required this.animate});

  final ToolExecutionStatus status;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    if (status.isActive) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AiActivityOrb(size: 8, animate: animate),
          const SizedBox(width: 5),
          ShimmerText(
            text: status.label,
            animate: animate,
            style: theme.textTheme.muted.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }
    final Color color = switch (status) {
      ToolExecutionStatus.succeeded => const Color(0xFF16A34A),
      ToolExecutionStatus.failed => theme.colorScheme.destructive,
      ToolExecutionStatus.cancelled => theme.colorScheme.mutedForeground,
      _ => theme.colorScheme.mutedForeground,
    };
    final IconData icon = switch (status) {
      ToolExecutionStatus.succeeded => LucideIcons.check,
      ToolExecutionStatus.failed => LucideIcons.circleAlert,
      ToolExecutionStatus.cancelled => LucideIcons.circleSlash,
      _ => LucideIcons.clock,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11.5, color: color),
        const SizedBox(width: 3),
        Text(
          status.label,
          style: theme.textTheme.muted.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _WebSearchCard extends StatefulWidget {
  const _WebSearchCard({
    required this.record,
    required this.fontScale,
    required this.animate,
  });

  final ToolExecutionRecord record;
  final double fontScale;
  final bool animate;

  @override
  State<_WebSearchCard> createState() => _WebSearchCardState();
}

class _WebSearchCardState extends State<_WebSearchCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final r = widget.record;
    final sources = r.sources;

    return Container(
      decoration: BoxDecoration(
        color: surfaces.sidebar.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: sources.isEmpty
                ? null
                : () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.globe,
                    size: 13.5,
                    color: r.status == ToolExecutionStatus.failed
                        ? theme.colorScheme.destructive
                        : theme.colorScheme.mutedForeground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.query != null && r.query!.isNotEmpty
                          ? (r.status.isActive
                              ? 'Searching "${r.query}"…'
                              : 'Searched "${r.query}" · ${r.summary}')
                          : r.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.small.copyWith(
                        fontSize: 12.2 * widget.fontScale,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ToolStatusBadge(status: r.status, animate: widget.animate),
                  if (sources.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Icon(
                      _expanded
                          ? LucideIcons.chevronUp
                          : LucideIcons.chevronDown,
                      size: 14,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (sources.isNotEmpty && !_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final src in sources.take(4))
                    _SourceChip(source: src),
                ],
              ),
            ),
          if (sources.isNotEmpty && _expanded) ...[
            Container(height: 1, color: surfaces.hairline),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  for (final src in sources)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openExternal(src.url),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 5,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.externalLink,
                              size: 12,
                              color: theme.colorScheme.mutedForeground,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    src.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.small.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (src.domain.isNotEmpty)
                                    Text(
                                      src.domain,
                                      style: theme.textTheme.muted.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.source});

  final WebSource source;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Semantics(
      link: true,
      label: 'Open source ${source.title}',
      child: GestureDetector(
        onTap: () => _openExternal(source.url),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: surfaces.canvas,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: surfaces.hairline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.link2,
                  size: 11,
                  color: theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    source.domain.isNotEmpty ? source.domain : source.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WebFetchCard extends StatelessWidget {
  const _WebFetchCard({
    required this.record,
    required this.fontScale,
    required this.animate,
  });

  final ToolExecutionRecord record;
  final double fontScale;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: surfaces.sidebar.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.link,
            size: 13,
            color: record.status == ToolExecutionStatus.failed
                ? theme.colorScheme.destructive
                : theme.colorScheme.mutedForeground,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              record.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.small.copyWith(
                fontSize: 12 * fontScale,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _ToolStatusBadge(status: record.status, animate: animate),
        ],
      ),
    );
  }
}

class _CodeExecutionCard extends StatefulWidget {
  const _CodeExecutionCard({
    required this.record,
    required this.fontScale,
    required this.animate,
  });

  final ToolExecutionRecord record;
  final double fontScale;
  final bool animate;

  @override
  State<_CodeExecutionCard> createState() => _CodeExecutionCardState();
}

class _CodeExecutionCardState extends State<_CodeExecutionCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    final r = widget.record;

    return Container(
      decoration: BoxDecoration(
        color: surfaces.sidebar.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: surfaces.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.terminal,
                    size: 13.5,
                    color: r.status == ToolExecutionStatus.failed
                        ? theme.colorScheme.destructive
                        : theme.colorScheme.foreground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.summary,
                      style: theme.textTheme.small.copyWith(
                        fontSize: 12.2 * widget.fontScale,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  _ToolStatusBadge(status: r.status, animate: widget.animate),
                  if (r.language != null) ...[
                    const SizedBox(width: 6),
                    ShadBadge.outline(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      child: Text(
                        r.language!,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(
                    _expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 14,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Container(height: 1, color: surfaces.hairline),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (r.code != null && r.code!.isNotEmpty) ...[
                    Text(
                      'Code',
                      style: theme.textTheme.muted.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: surfaces.canvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: surfaces.hairline),
                      ),
                      child: Text(
                        r.code!,
                        style: theme.textTheme.small.copyWith(
                          fontFamily: 'GeistMono',
                          fontSize: 11.5 * widget.fontScale,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    r.succeeded ? 'Output' : 'Error',
                    style: theme.textTheme.muted.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: surfaces.canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: surfaces.hairline),
                    ),
                    child: Text(
                      r.output.isEmpty ? '(No output)' : r.output,
                      style: theme.textTheme.small.copyWith(
                        fontFamily: 'GeistMono',
                        fontSize: 11.5 * widget.fontScale,
                        color: r.succeeded
                            ? theme.colorScheme.foreground
                            : theme.colorScheme.destructive,
                      ),
                    ),
                  ),
                  if (r.generatedFiles.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Generated files',
                      style: theme.textTheme.muted.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final f in r.generatedFiles)
                          ShadBadge.secondary(
                            child: Text(
                              '${f.name} (${ModelDownloadProgress.formatBytes(f.sizeBytes)})',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemoryPill extends StatelessWidget {
  const _MemoryPill({required this.record, required this.animate});

  final ToolExecutionRecord record;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: surfaces.sidebar,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: surfaces.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.bookmarkCheck,
              size: 12,
              color: theme.colorScheme.mutedForeground,
            ),
            const SizedBox(width: 5),
            Text(
              record.summary,
              style: theme.textTheme.muted.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (record.status.isActive) ...[
              const SizedBox(width: 6),
              AiActivityOrb(size: 7, animate: animate),
            ],
          ],
        ),
      ),
    );
  }
}

class _GenericToolCard extends StatelessWidget {
  const _GenericToolCard({
    required this.record,
    required this.fontScale,
    required this.animate,
  });

  final ToolExecutionRecord record;
  final double fontScale;
  final bool animate;

  IconData _icon() => switch (record.toolId) {
    'data_processing' || 'analyze_data' => LucideIcons.table,
    'file_analysis' || 'read_local_file' || 'read_file' => LucideIcons.fileText,
    'list_directory' => LucideIcons.folderOpen,
    'search_files' => LucideIcons.search,
    'create_file' || 'edit_file' => LucideIcons.filePen,
    'create_directory' => LucideIcons.folderPlus,
    _ => LucideIcons.wrench,
  };

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final surfaces = SurfaceTokens.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: surfaces.sidebar,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: surfaces.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _icon(),
              size: 12.5,
              color: record.status == ToolExecutionStatus.failed
                  ? theme.colorScheme.destructive
                  : theme.colorScheme.mutedForeground,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                record.serviceName != null
                    ? '${record.serviceName} · ${record.summary}'
                    : record.summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.small.copyWith(
                  fontSize: 11.8 * fontScale,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _ToolStatusBadge(status: record.status, animate: animate),
          ],
        ),
      ),
    );
  }
}
