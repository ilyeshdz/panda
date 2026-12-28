import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/context/attachment.dart';
import 'package:inline_ai/core/tools/builtin/code_execution_tool.dart';
import 'package:inline_ai/core/tools/builtin/code_execution_tool_io.dart';
import 'package:inline_ai/core/tools/builtin/web_fetch_tool.dart';
import 'package:inline_ai/core/tools/builtin/web_search_tool.dart';
import 'package:inline_ai/core/tools/builtin/workspace_file_tools.dart';
import 'package:inline_ai/core/tools/tool_models.dart';
import 'package:inline_ai/core/tools/tool_orchestrator.dart';
import 'package:path/path.dart' as p;

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  group('WebSearchTool', () {
    test('parses DuckDuckGo HTML results and decodes uddg= redirects', () async {
      const sampleHtml = '''
      <div class="result">
        <a class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Farticle&amp;rut=abc">
          Example Article
        </a>
        <a class="result__snippet">Short summary of the page.</a>
      </div>
      ''';
      final parsed = WebSearchTool.parseDuckDuckGoHtml(sampleHtml);
      expect(parsed, hasLength(1));
      expect(parsed.first.title, 'Example Article');
      expect(parsed.first.url, 'https://example.com/article');
      expect(parsed.first.snippet, 'Short summary of the page.');
    });

    test(
      'handles application/x-javascript String response from DuckDuckGo API without cast error',
      () async {
        final dio = Dio()
          ..httpClientAdapter = _StubAdapter((options) async {
            if (options.uri.host == 'html.duckduckgo.com') {
              return ResponseBody.fromString('<html></html>', 200);
            }
            if (options.uri.host == 'api.duckduckgo.com') {
              final jsonText = jsonEncode({
                'Heading': 'Flutter',
                'AbstractText': 'UI toolkit from Google.',
                'AbstractURL': 'https://flutter.dev',
              });
              return ResponseBody.fromString(
                jsonText,
                200,
                headers: {
                  Headers.contentTypeHeader: ['application/x-javascript'],
                },
              );
            }
            return ResponseBody.fromString('', 404);
          });

        final tool = WebSearchTool(dio: dio);
        final result = await tool.execute({'query': 'Flutter'});
        expect(result.succeeded, isTrue);
        expect(result.status, ToolExecutionStatus.succeeded);
        expect(result.sources, hasLength(1));
        expect(result.sources.first.url, 'https://flutter.dev');
      },
    );

    test('falls back to Wikipedia when DuckDuckGo returns no hits', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          if (options.uri.host == 'en.wikipedia.org') {
            return ResponseBody.fromString(
              jsonEncode({
                'query': {
                  'search': [
                    {
                      'title': 'Ada Lovelace',
                      'snippet': 'English <span>mathematician</span>.',
                    },
                  ],
                },
              }),
              200,
            );
          }
          return ResponseBody.fromString('', 200);
        });

      final tool = WebSearchTool(dio: dio);
      final result = await tool.execute({'query': 'Ada Lovelace'});
      expect(result.succeeded, isTrue);
      expect(result.sources.first.title, 'Ada Lovelace');
      expect(result.sources.first.snippet, 'English mathematician.');
      expect(result.sources.first.url, contains('wikipedia.org/wiki/Ada_Lovelace'));
    });

    test('reports failed status cleanly when all search services fail', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'offline',
          );
        });

      final tool = WebSearchTool(dio: dio);
      final result = await tool.execute({'query': 'anything'});
      expect(result.succeeded, isFalse);
      expect(result.status, ToolExecutionStatus.failed);
      expect(result.summary, 'Web search unavailable');
    });
  });

  group('WebFetchTool', () {
    test('extracts readable text and fails cleanly on invalid URL', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          return ResponseBody.fromString(
            '<html><head><title>Demo</title></head><body><script>ignore()</script><p>Hello Panda</p></body></html>',
            200,
            headers: {
              Headers.contentTypeHeader: ['text/html'],
            },
          );
        });
      final tool = WebFetchTool(dio: dio);
      final ok = await tool.execute({'url': 'https://example.com'});
      expect(ok.succeeded, isTrue);
      expect(ok.output, contains('Hello Panda'));
      expect(ok.output, isNot(contains('ignore()')));

      final bad = await tool.execute({'url': 'ftp://invalid'});
      expect(bad.succeeded, isFalse);
    });
  });

  group('CodeExecutionTool', () {
    test('normalizes double-escaped newlines emitted by models', () {
      const raw = r"result = (22 - 2) / 20\nprint(f'x = {result}')";
      final normalized = normalizeModelCode(raw);
      expect(normalized, "result = (22 - 2) / 20\nprint(f'x = {result}')");
    });

    test('evaluates arithmetic expressions via fast math path', () async {
      const tool = CodeExecutionTool();
      final res = await tool.execute({'language': 'python', 'code': '(22 - 2) / 20'});
      expect(res.succeeded, isTrue);
      expect(res.status, ToolExecutionStatus.succeeded);
      expect(res.output, '1');
    });

    test('executes real Python script in isolated sandbox without xcrun failure', () async {
      final python = resolveRuntimeBinary(isJs: false);
      if (python == null) return;
      const tool = CodeExecutionTool();
      final res = await tool.execute({
        'language': 'python',
        'code': r"result = (22 - 2) / 20\nprint(f'The solution is x = {result}')",
      });
      expect(res.succeeded, isTrue, reason: res.output);
      expect(res.output, contains('The solution is x = 1.0'));
      expect(res.output, isNot(contains('xcrun')));
    });

    test('captures generated sandbox artifact files and syntax errors', () async {
      final python = resolveRuntimeBinary(isJs: false);
      if (python == null) return;
      const tool = CodeExecutionTool();
      final ok = await tool.execute({
        'language': 'python',
        'code': 'open("note.txt", "w").write("panda")\nprint("done")',
      });
      expect(ok.succeeded, isTrue);
      expect(ok.generatedFiles.map((f) => f.name), contains('note.txt'));

      final err = await tool.execute({
        'language': 'python',
        'code': 'raise RuntimeError("boom")',
      });
      expect(err.succeeded, isFalse);
      expect(err.status, ToolExecutionStatus.failed);
      expect(err.output, contains('boom'));
    });
  });

  group('WorkspaceFileTools', () {
    late Directory root;
    late Directory outside;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('panda_ws_root_');
      outside = await Directory.systemTemp.createTemp('panda_ws_out_');
      await File(p.join(root.path, 'notes.md')).writeAsString('Panda alpha notes');
      await File(p.join(outside.path, 'secret.txt')).writeAsString('do not read');
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
      if (await outside.exists()) await outside.delete(recursive: true);
    });

    test('lists, searches, reads, creates, edits, and creates dirs inside authorized root', () async {
      final roots = [root.path];
      final listTool = WorkspaceListDirectoryTool(roots);
      final searchTool = WorkspaceSearchFilesTool(roots);
      final readTool = WorkspaceReadFileTool(roots);
      final createTool = WorkspaceCreateFileTool(roots);
      final editTool = WorkspaceEditFileTool(roots);
      final mkdirTool = WorkspaceCreateDirectoryTool(roots);

      final listed = await listTool.execute({'path': root.path});
      expect(listed.succeeded, isTrue);
      expect(listed.output, contains('notes.md'));

      final found = await searchTool.execute({'query': 'alpha'});
      expect(found.succeeded, isTrue);
      expect(found.output, contains('notes.md'));

      final read = await readTool.execute({'path': p.join(root.path, 'notes.md')});
      expect(read.succeeded, isTrue);
      expect(read.output, contains('Panda alpha notes'));

      final mkdir = await mkdirTool.execute({'path': p.join(root.path, 'docs')});
      expect(mkdir.succeeded, isTrue);

      final createdPath = p.join(root.path, 'docs', 'summary.txt');
      final created = await createTool.execute({'path': createdPath, 'content': 'v1'});
      expect(created.succeeded, isTrue);

      final edited = await editTool.execute({
        'path': createdPath,
        'old_text': 'v1',
        'new_text': 'v2',
      });
      expect(edited.succeeded, isTrue);
      expect(await File(createdPath).readAsString(), 'v2');
    });

    test('strictly blocks path traversal and outside directories', () async {
      final roots = [root.path];
      final readTool = WorkspaceReadFileTool(roots);
      final traversal = await readTool.execute({
        'path': p.join(root.path, '..', p.basename(outside.path), 'secret.txt'),
      });
      expect(traversal.succeeded, isFalse);
      expect(traversal.status, ToolExecutionStatus.failed);

      final direct = await readTool.execute({
        'path': p.join(outside.path, 'secret.txt'),
      });
      expect(direct.succeeded, isFalse);
    });
  });

  group('ToolOrchestrator.shouldAutoWebSearch', () {
    test('searches proactively for personalities, entities, and factual questions (FR & EN)', () {
      expect(ToolOrchestrator.shouldAutoWebSearch('Qui est Ricky Sosa ?'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Who is Ada Lovelace'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Ricky Sosa'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Capital of Japan'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Latest Flutter version'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Tell me about Mistral AI'), isTrue);
      expect(ToolOrchestrator.shouldAutoWebSearch('Capitale du Japon ?'), isTrue);
    });

    test('skips greetings, pure math, creative prompts, and file-only requests', () {
      expect(ToolOrchestrator.shouldAutoWebSearch('Bonjour !'), isFalse);
      expect(ToolOrchestrator.shouldAutoWebSearch('hi'), isFalse);
      expect(ToolOrchestrator.shouldAutoWebSearch('Merci'), isFalse);
      expect(ToolOrchestrator.shouldAutoWebSearch('Calculate 20 * 5'), isFalse);
      expect(ToolOrchestrator.shouldAutoWebSearch('Solve 20x + 2 = 22'), isFalse);
      expect(ToolOrchestrator.shouldAutoWebSearch('Write a haiku about rain'), isFalse);
      expect(
        ToolOrchestrator.shouldAutoWebSearch(
          'Explain this document',
          attachments: const [
            ChatAttachment(
              id: 'f1',
              type: AttachmentType.file,
              label: 'doc.md',
            ),
          ],
        ),
        isFalse,
      );
    });
  });
}
