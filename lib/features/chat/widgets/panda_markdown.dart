import 'package:flutter/widgets.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';

/// Markdown + LaTeX + syntax-highlighted code + tables renderer built on
/// `gpt_markdown` with Geist & Geist Mono typography and full `$`/`$$` math
/// support — including multiline display math blocks inside lists.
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

  /// Normalizes common LLM LaTeX quirks outside fenced code blocks:
  /// - Converts multiline `$$\n...\n$$` (even indented inside lists) into
  ///   clean single-line `$$...$$` display math blocks.
  /// - Maps `\implies`, `\iff`, `\impliedby`, `\tfrac`, `\dfrac` for
  ///   reliable rendering in `val_latex_flutter`.
  /// - Balances unclosed triple-backtick fences during streaming.
  static String normalizeLatex(String raw, {required bool isStreaming}) {
    final segments = raw.split(RegExp(r'(```[\s\S]*?(?:```|$))'));
    final matches = RegExp(r'```[\s\S]*?(?:```|$)').allMatches(raw).toList();
    final buffer = StringBuffer();

    for (var i = 0; i < segments.length; i++) {
      buffer.write(_normalizeMathInProse(segments[i]));
      if (i < matches.length) {
        buffer.write(matches[i].group(0));
      }
    }

    var text = buffer.toString();
    if (isStreaming) {
      final fenceCount = RegExp(r'```').allMatches(text).length;
      if (fenceCount.isOdd) {
        text = '$text\n```';
      }
    }
    return text;
  }

  static String _normalizeMathInProse(String prose) {
    // Convert indented or standalone multiline $$ ... $$ blocks into single-line $$...$$
    // separated cleanly so parsers inside numbered/bulleted lists never leave raw $$.
    final blockPattern = RegExp(
      r'^[ \t]*\$\$[ \t]*\r?\n([\s\S]*?)\r?\n[ \t]*\$\$[ \t]*$',
      multiLine: true,
    );
    var out = prose.replaceAllMapped(blockPattern, (m) {
      final inner = (m.group(1) ?? '')
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .join(r' \\ ');
      return '\n\$\$$inner\$\$\n';
    });

    // Also normalize `\[ ... \]` blocks into `$$...$$` for consistency.
    out = out.replaceAllMapped(
      RegExp(r'\\\[([\s\S]*?)\\\]'),
      (m) => '\n\$\$${(m.group(1) ?? '').trim()}\$\$\n',
    );
    // And inline `\(...\)` into `$...$` when unambiguous.
    out = out.replaceAllMapped(
      RegExp(r'\\\(([^\n]*?)\\\)'),
      (m) => '\$${(m.group(1) ?? '').trim()}\$',
    );
    return out;
  }

  /// Replaces LaTeX commands unsupported by `val_latex_flutter` with standard equivalents.
  static String latexWorkaround(String tex) {
    return tex
        .replaceAll(r'\implies', r'\Rightarrow')
        .replaceAll(r'\impliedby', r'\Leftarrow')
        .replaceAll(r'\iff', r'\Leftrightarrow')
        .replaceAll(r'\tfrac', r'\frac')
        .replaceAll(r'\dfrac', r'\frac')
        .replaceAll(r'\cfrac', r'\frac')
        .trim();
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
    final prepared = normalizeLatex(data, isStreaming: isStreaming);
    final displayText = isStreaming ? '$prepared▍' : prepared;
    final baseColor = isError
        ? theme.colorScheme.destructive
        : theme.colorScheme.foreground;

    return GptMarkdown(
      displayText,
      useDollarSignsForLatex: true,
      isStreaming: isStreaming,
      latexWorkaround: latexWorkaround,
      style: theme.textTheme.p.copyWith(
        fontFamily: 'Geist',
        fontSize: 15 * fontScale,
        height: 1.58,
        color: baseColor,
      ),
      inlineCodeStyle: InlineCodeStyle(
        fontFamily: 'GeistMono',
        fontSizeFactor: 0.88,
        backgroundColor: surfaces.sidebar,
        borderColor: surfaces.hairline,
        borderWidth: 1,
        borderRadius: const Radius.circular(5),
        color: baseColor,
      ),
      styleSheet: GptMarkdownStyleSheet(
        codeBlock: CodeBlockStyle(
          fontFamily: 'GeistMono',
          fontSize: 13 * fontScale,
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
          padding: const EdgeInsets.symmetric(vertical: 6),
          scrollBlockHorizontally: true,
          textStyle: theme.textTheme.p.copyWith(
            fontSize: 15.5 * fontScale,
            color: baseColor,
          ),
        ),
      ),
      onLinkTap: _openUrl,
    );
  }
}
