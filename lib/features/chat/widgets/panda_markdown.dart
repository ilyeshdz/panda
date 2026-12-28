import 'package:flutter/widgets.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';

/// Markdown + LaTeX + syntax-highlighted code + tables renderer built on
/// `gpt_markdown`, designed to stay clean and unbroken during live streaming.
class PandaMarkdownView extends StatelessWidget {
  const PandaMarkdownView({
    super.key,
    required this.data,
    this.isStreaming = false,
    this.fontScale = 1.0,
    this.isError = false,
  });

  final String data;
  final bool isStreaming;
  final double fontScale;
  final bool isError;

  /// Balances unclosed triple-backtick fences during streaming so partial code
  /// renders cleanly instead of flickering raw backticks.
  static String prepareForStreaming(String raw, {required bool isStreaming}) {
    if (!isStreaming) return raw;
    var text = raw;
    final fenceCount = RegExp(r'```').allMatches(text).length;
    if (fenceCount.isOdd) {
      text = '$text\n```';
    }
    return text;
  }

  Future<void> _openUrl(String url, String title) async {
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
    final prepared = prepareForStreaming(data, isStreaming: isStreaming);
    final displayText = isStreaming ? '$prepared▍' : prepared;
    final baseColor = isError
        ? theme.colorScheme.destructive
        : theme.colorScheme.foreground;

    return GptMarkdown(
      displayText,
      style: theme.textTheme.p.copyWith(
        fontSize: 15 * fontScale,
        height: 1.58,
        color: baseColor,
      ),
      styleSheet: GptMarkdownStyleSheet(
        codeBlock: CodeBlockStyle(
          backgroundColor: surfaces.sidebar,
          borderColor: surfaces.hairline,
          borderWidth: 1,
          borderRadius: const Radius.circular(12),
        ),
        table: TableStyle(
          borderColor: surfaces.hairline,
          borderWidth: 1,
          borderRadius: const Radius.circular(8),
        ),
        blockQuote: BlockQuoteStyle(
          backgroundColor: surfaces.sidebar.withValues(alpha: 0.45),
        ),
        latex: LatexStyle(
          textStyle: theme.textTheme.p.copyWith(
            fontSize: 15 * fontScale,
            color: baseColor,
          ),
        ),
      ),
      onLinkTap: _openUrl,
    );
  }
}
