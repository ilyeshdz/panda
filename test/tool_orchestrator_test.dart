import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/tools/builtin/code_execution_tool.dart';
import 'package:inline_ai/core/tools/builtin/data_processing_tool.dart';
import 'package:inline_ai/core/tools/inline_tool.dart';
import 'package:inline_ai/core/tools/tool_models.dart';
import 'package:inline_ai/core/tools/tool_orchestrator.dart';
import 'package:inline_ai/features/settings/settings_model.dart';

class _StubTool implements InlineTool {
  _StubTool({
    required this.id,
    required this.name,
    required this.activityPhase,
    required this.responseText,
  });

  @override
  final String id;

  @override
  final String name;

  @override
  String get description => 'Stub tool';

  @override
  final ChatActivityPhase activityPhase;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  final String responseText;
  bool wasCalled = false;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    wasCalled = true;
    return ToolExecutionRecord(
      toolId: id,
      toolName: name,
      summary: 'Used $name',
      output: responseText,
      succeeded: true,
      durationMs: 1,
    );
  }
}

void main() {
  test('evaluates safe math expressions accurately', () {
    expect(evaluateSafeMathExpression('(125 * 4) + 18'), 518);
    expect(evaluateSafeMathExpression('2 ^ 8'), 256);
    expect(evaluateSafeMathExpression('import os'), isNull);
  });

  test('DataProcessingTool analyzes CSV and JSON payloads', () async {
    const tool = DataProcessingTool();
    final csvRecord = await tool.execute({
      'label': 'sales.csv',
      'data': 'item,price\nApple,2\nPear,4\nOrange,6',
    });
    expect(csvRecord.succeeded, isTrue);
    expect(csvRecord.output, contains('Rows: 3'));
    expect(csvRecord.output, contains('mean=4'));

    final jsonRecord = await tool.execute({
      'label': 'items.json',
      'data': '[{"name":"A","score":10},{"name":"B","score":20}]',
    });
    expect(jsonRecord.succeeded, isTrue);
    expect(jsonRecord.output, contains('Items: 2'));
    expect(jsonRecord.output, contains('mean=15'));
  });

  test('ToolOrchestrator triggers web fetch for URLs and reports phases', () async {
    final fetchStub = _StubTool(
      id: 'web_fetch',
      name: 'Web page reader',
      activityPhase: ChatActivityPhase.readingWebPage,
      responseText: 'Page content here',
    );
    final orchestrator = ToolOrchestrator(webFetchTool: fetchStub);
    final phases = <ChatActivityPhase>[];

    final bundle = await orchestrator.prepareContext(
      prompt: 'Summarize https://example.com/article',
      attachments: const [],
      settings: const AppSettings(),
      onPhase: (phase, _) => phases.add(phase),
    );

    expect(fetchStub.wasCalled, isTrue);
    expect(phases, contains(ChatActivityPhase.readingWebPage));
    expect(bundle.records.first.toolId, 'web_fetch');
    expect(bundle.enrichedPrompt, contains('Page content here'));
  });

  test('ToolOrchestrator auto-runs math calculation when code execution enabled', () async {
    final orchestrator = ToolOrchestrator();
    final phases = <ChatActivityPhase>[];

    final bundle = await orchestrator.prepareContext(
      prompt: 'Calculate (12 * 10) + 5',
      attachments: const [],
      settings: const AppSettings(enableCodeExecution: true),
      onPhase: (phase, _) => phases.add(phase),
    );

    expect(phases, contains(ChatActivityPhase.runningCode));
    expect(bundle.records.first.output, '125');
  });

  test('ToolOrchestrator asks approval for unattached local path when enabled', () async {
    var askedApproval = false;
    final orchestrator = ToolOrchestrator();

    final bundle = await orchestrator.prepareContext(
      prompt: 'Inspect /Users/test/Documents/secret.txt',
      attachments: const [],
      settings: const AppSettings(confirmSensitiveActions: true),
      onApprovalRequired: (approval) async {
        askedApproval = true;
        expect(approval.targetSummary, '/Users/test/Documents/secret.txt');
        return false;
      },
    );

    expect(askedApproval, isTrue);
    expect(bundle.records, isEmpty);
  });

  test('parses model-emitted tool_call block', () {
    final call = ToolOrchestrator.parseModelToolCall(
      'Let me check.\n<tool_call>{"tool":"web_search","args":{"query":"flutter"}}</tool_call>',
    );
    expect(call, isNotNull);
    expect(call!.toolId, 'web_search');
    expect(call.args['query'], 'flutter');
  });
}
