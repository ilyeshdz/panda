import '../tool_models.dart';
import 'code_execution_tool.dart';

Future<ToolExecutionRecord> executeSandboxedCode({
  required String language,
  required String code,
}) async {
  final sw = Stopwatch()..start();
  final mathResult = evaluateSafeMathExpression(code);
  sw.stop();
  if (mathResult != null) {
    final formatted = mathResult == mathResult.roundToDouble()
        ? mathResult.round().toString()
        : mathResult.toString();
    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: 'Calculated $code = $formatted',
      output: formatted,
      succeeded: true,
      durationMs: sw.elapsedMilliseconds,
    );
  }
  return ToolExecutionRecord(
    toolId: 'code_execution',
    toolName: 'Code execution',
    summary: 'Sandboxed script execution requires the desktop app',
    output: 'Full Python/JavaScript sandboxing is available on macOS, Linux, and Windows.',
    succeeded: false,
    durationMs: sw.elapsedMilliseconds,
  );
}
