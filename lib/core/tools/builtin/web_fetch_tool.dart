import 'package:dio/dio.dart';

import '../inline_tool.dart';
import '../tool_models.dart';

/// Fetches a web page URL and extracts clean readable text for local models.
class WebFetchTool implements InlineTool {
  WebFetchTool({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  static const int _maxRawBytes = 256 * 1024;
  static const int _maxTextChars = 6000;

  static const Map<String, String> _browserHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.8',
  };

  @override
  String get id => 'web_fetch';

  @override
  String get name => 'Web page reader';

  @override
  String get description =>
      'Reads a web page URL and extracts its readable text locally.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.readingWebPage;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final sw = Stopwatch()..start();
    final url = (args['url'] as String? ?? '').trim();
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return const ToolExecutionRecord(
        toolId: 'web_fetch',
        toolName: 'Web page reader',
        summary: 'Invalid URL',
        output: 'Only http:// and https:// URLs can be read.',
        succeeded: false,
        status: ToolExecutionStatus.failed,
        durationMs: 0,
      );
    }

    try {
      final response = await _dio.get<String>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.plain,
          headers: _browserHeaders,
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 8),
          followRedirects: true,
        ),
      );
      var raw = response.data ?? '';
      if (raw.length > _maxRawBytes) {
        raw = raw.substring(0, _maxRawBytes);
      }
      final text = extractReadableText(raw);
      final clipped = text.length > _maxTextChars
          ? '${text.substring(0, _maxTextChars)}\n... [truncated]'
          : text;
      sw.stop();

      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'Read ${uri.host}',
        output: 'Content from ${uri.toString()}:\n$clipped',
        succeeded: true,
        status: ToolExecutionStatus.succeeded,
        durationMs: sw.elapsedMilliseconds,
        query: uri.toString(),
      );
    } on DioException catch (error) {
      sw.stop();
      final statusCode = error.response?.statusCode;
      final detail = error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.connectionTimeout
          ? 'Request timed out'
          : (statusCode != null ? 'HTTP $statusCode' : (error.message ?? '$error'));
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'Could not read ${uri.host}',
        output: 'Failed to load web page ($detail).',
        succeeded: false,
        status: ToolExecutionStatus.failed,
        durationMs: sw.elapsedMilliseconds,
        query: uri.toString(),
      );
    } catch (error) {
      sw.stop();
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'Could not read ${uri.host}',
        output: 'Failed to load web page: $error',
        succeeded: false,
        status: ToolExecutionStatus.failed,
        durationMs: sw.elapsedMilliseconds,
        query: uri.toString(),
      );
    }
  }

  static String extractReadableText(String html) {
    return html
        .replaceAll(
          RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<noscript\b[^>]*>[\s\S]*?</noscript>', caseSensitive: false),
          ' ',
        )
        .replaceAll(
          RegExp(r'<br\s*/?>|</p>|</div>|</li>|</h[1-6]>', caseSensitive: false),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}
