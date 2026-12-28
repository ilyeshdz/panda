import 'dart:convert';

import 'package:dio/dio.dart';

import '../../events/generation_event.dart';
import '../inline_tool.dart';
import '../tool_models.dart';

/// Reliable, keyless web search using a 3-stage cascade:
/// 1. DuckDuckGo HTML search (`html.duckduckgo.com`) with `uddg=` decoding.
/// 2. DuckDuckGo Instant Answer API parsed via `ResponseType.plain` +
///    explicit `jsonDecode` (avoids Dio's `application/x-javascript` String cast bug).
/// 3. Wikipedia Search API fallback when DuckDuckGo returns no hits.
class WebSearchTool implements InlineTool {
  WebSearchTool({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  static const Map<String, String> _browserHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept':
        'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9,fr;q=0.8',
  };

  @override
  String get id => 'web_search';

  @override
  String get name => 'Web search';

  @override
  String get description =>
      'Searches the web using DuckDuckGo (with Wikipedia fallback) — no API key required.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.searchingWeb;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final sw = Stopwatch()..start();
    final query = (args['query'] as String? ?? '').trim();
    if (query.isEmpty) {
      return const ToolExecutionRecord(
        toolId: 'web_search',
        toolName: 'Web search',
        summary: 'Empty search query',
        output: '',
        succeeded: false,
        status: ToolExecutionStatus.failed,
        durationMs: 0,
      );
    }

    final errors = <String>[];
    List<WebSource> results = const [];

    // 1. DuckDuckGo HTML search (most reliable real web results)
    try {
      results = await _searchDuckDuckGoHtml(query);
    } catch (error) {
      errors.add('DuckDuckGo HTML: $error');
    }

    // 2. DuckDuckGo Instant Answer API (parsed safely from plain text)
    if (results.isEmpty) {
      try {
        results = await _searchInstantAnswer(query);
      } catch (error) {
        errors.add('DuckDuckGo API: $error');
      }
    }

    // 3. Wikipedia API fallback for factual / entity queries
    if (results.isEmpty) {
      try {
        results = await _searchWikipedia(query);
      } catch (error) {
        errors.add('Wikipedia API: $error');
      }
    }

    sw.stop();

    if (results.isEmpty) {
      final hasOnlyErrors = errors.length >= 3;
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: hasOnlyErrors
            ? 'Web search unavailable'
            : 'No results for "$query"',
        output: hasOnlyErrors
            ? 'Could not reach search services: ${errors.join(' | ')}'
            : 'No web search results found for "$query".',
        succeeded: !hasOnlyErrors,
        status: hasOnlyErrors
            ? ToolExecutionStatus.failed
            : ToolExecutionStatus.succeeded,
        durationMs: sw.elapsedMilliseconds,
        query: query,
      );
    }

    final topResults = results.take(6).toList();
    final buffer = StringBuffer()..writeln('Web search results for "$query":');
    for (final item in topResults) {
      buffer.writeln('- ${item.title}');
      if (item.snippet.isNotEmpty) buffer.writeln('  ${item.snippet}');
      if (item.url.isNotEmpty) buffer.writeln('  Source: ${item.url}');
    }
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Found ${topResults.length} web result${topResults.length == 1 ? '' : 's'}',
      output: buffer.toString().trim(),
      succeeded: true,
      status: ToolExecutionStatus.succeeded,
      durationMs: sw.elapsedMilliseconds,
      query: query,
      sources: topResults,
    );
  }

  Future<List<WebSource>> _searchDuckDuckGoHtml(String query) async {
    final response = await _dio.get<String>(
      'https://html.duckduckgo.com/html/',
      queryParameters: {'q': query},
      options: Options(
        responseType: ResponseType.plain,
        headers: _browserHeaders,
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
      ),
    );
    final html = response.data ?? '';
    return parseDuckDuckGoHtml(html);
  }

  /// Parses DuckDuckGo HTML/Lite search result pages and decodes `uddg=` redirects.
  static List<WebSource> parseDuckDuckGoHtml(String html) {
    final hits = <WebSource>[];
    final patterns = [
      (
        link: RegExp(
          r'<a[^>]+class="[^"]*result__a[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
          dotAll: true,
        ),
        snippet: RegExp(
          r'<a[^>]+class="[^"]*result__snippet[^"]*"[^>]*>(.*?)</a>|<div[^>]+class="[^"]*result__snippet[^"]*"[^>]*>(.*?)</div>',
          dotAll: true,
        ),
      ),
      (
        link: RegExp(
          r'<a[^>]+class="result-link"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
          dotAll: true,
        ),
        snippet: RegExp(
          r'<td[^>]+class="result-snippet"[^>]*>(.*?)</td>',
          dotAll: true,
        ),
      ),
    ];

    for (final pattern in patterns) {
      final links = pattern.link.allMatches(html).toList();
      final snippets = pattern.snippet.allMatches(html).toList();
      for (var i = 0; i < links.length && i < 6; i++) {
        final rawHref = links[i].group(1) ?? '';
        final url = decodeDuckDuckGoUrl(rawHref);
        final title = _stripTags(links[i].group(2) ?? '');
        final snippetMatch = i < snippets.length ? snippets[i] : null;
        final rawSnippet = snippetMatch == null
            ? ''
            : (snippetMatch.group(1) ??
                  (snippetMatch.groupCount >= 2 ? snippetMatch.group(2) : null) ??
                  '');
        final snippet = _stripTags(rawSnippet);
        if (title.isNotEmpty && url.startsWith('http')) {
          hits.add(WebSource(title: title, snippet: snippet, url: url));
        }
      }
      if (hits.isNotEmpty) break;
    }
    return hits;
  }

  static String decodeDuckDuckGoUrl(String raw) {
    final unescaped = raw.replaceAll('&amp;', '&').trim();
    final withScheme =
        unescaped.startsWith('//') ? 'https:$unescaped' : unescaped;
    final uri = Uri.tryParse(withScheme);
    final target = uri?.queryParameters['uddg'];
    if (target != null && target.isNotEmpty) {
      return Uri.decodeFull(target);
    }
    return withScheme;
  }

  Future<List<WebSource>> _searchInstantAnswer(String query) async {
    // IMPORTANT: api.duckduckgo.com returns `application/x-javascript`, which
    // Dio returns as a raw String. Always request ResponseType.plain and decode.
    final response = await _dio.get<String>(
      'https://api.duckduckgo.com/',
      queryParameters: {
        'q': query,
        'format': 'json',
        'no_html': '1',
        'skip_disambig': '1',
      },
      options: Options(
        responseType: ResponseType.plain,
        headers: _browserHeaders,
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
      ),
    );
    final raw = response.data ?? '';
    if (raw.trim().isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return const [];

    final hits = <WebSource>[];
    final abstractText = (decoded['AbstractText'] as String? ?? '').trim();
    if (abstractText.isNotEmpty) {
      hits.add(
        WebSource(
          title: (decoded['Heading'] as String? ?? query).trim(),
          snippet: abstractText,
          url: (decoded['AbstractURL'] as String? ?? '').trim(),
        ),
      );
    }
    final related = decoded['RelatedTopics'];
    if (related is List) {
      for (final topic in related.take(6)) {
        if (topic is Map<String, dynamic>) {
          final text = (topic['Text'] as String? ?? '').trim();
          final url = (topic['FirstURL'] as String? ?? '').trim();
          if (text.isNotEmpty && url.isNotEmpty) {
            hits.add(
              WebSource(title: _shortTitle(text), snippet: text, url: url),
            );
          }
        }
      }
    }
    return hits;
  }

  Future<List<WebSource>> _searchWikipedia(String query) async {
    final response = await _dio.get<String>(
      'https://en.wikipedia.org/w/api.php',
      queryParameters: {
        'action': 'query',
        'list': 'search',
        'srsearch': query,
        'format': 'json',
        'utf8': '1',
        'srlimit': '5',
      },
      options: Options(
        responseType: ResponseType.plain,
        headers: {
          'User-Agent': 'Panda/0.1.0 (https://github.com/ilyeshdz/Panda)',
          'Accept': 'application/json',
        },
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
      ),
    );
    final raw = response.data ?? '';
    if (raw.trim().isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return const [];

    final queryMap = decoded['query'];
    if (queryMap is! Map<String, dynamic>) return const [];
    final searchList = queryMap['search'];
    if (searchList is! List) return const [];

    final hits = <WebSource>[];
    for (final entry in searchList) {
      if (entry is! Map<String, dynamic>) continue;
      final title = (entry['title'] as String? ?? '').trim();
      final snippet = _stripTags(entry['snippet'] as String? ?? '');
      if (title.isEmpty) continue;
      final encoded = Uri.encodeComponent(title.replaceAll(' ', '_'));
      hits.add(
        WebSource(
          title: title,
          snippet: snippet,
          url: 'https://en.wikipedia.org/wiki/$encoded',
        ),
      );
    }
    return hits;
  }

  static String _shortTitle(String text) {
    final dash = text.indexOf(' - ');
    if (dash > 0 && dash < 70) return text.substring(0, dash);
    return text.length > 70 ? '${text.substring(0, 70)}…' : text;
  }

  static String _stripTags(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
