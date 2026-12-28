import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../events/generation_event.dart';
import '../tool_models.dart';
import 'code_execution_tool.dart';

const int _maxOutputBytes = 16 * 1024;
const int _maxArtifactPreviewBytes = 4 * 1024;
const Duration _executionTimeout = Duration(seconds: 10);

/// Resolves real Python/Node executables, preferring standalone Homebrew or
/// python.org installs over `/usr/bin/python3` (which invokes Apple's `xcrun`
/// shim and fails inside sandboxed environments).
String? resolveRuntimeBinary({required bool isJs}) {
  final candidates = isJs
      ? const [
          '/opt/homebrew/bin/node',
          '/usr/local/bin/node',
          '/usr/bin/node',
        ]
      : const [
          '/opt/homebrew/bin/python3',
          '/opt/homebrew/bin/python3.13',
          '/opt/homebrew/bin/python3.12',
          '/opt/homebrew/bin/python3.11',
          '/usr/local/bin/python3',
          '/Library/Frameworks/Python.framework/Versions/Current/bin/python3',
          '/usr/bin/python3',
        ];

  for (final candidate in candidates) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

/// Normalizes double-escaped `\n` / `\t` sequences emitted by some local LLMs
/// (e.g. `result = (22 - 2) / 20\nprint(result)`) into real newlines/tabs.
String normalizeModelCode(String raw) {
  final trimmed = raw.trim();
  if (!trimmed.contains('\n') && trimmed.contains(r'\n')) {
    return trimmed
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\t', '\t');
  }
  return trimmed;
}

Future<ToolExecutionRecord> executeSandboxedCode({
  required String language,
  required String code,
}) async {
  final sw = Stopwatch()..start();
  final normalizedCode = normalizeModelCode(code);
  if (normalizedCode.isEmpty) {
    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: 'Empty code snippet',
      output: '',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: 0,
      code: code,
      language: language,
    );
  }

  // Fast path: evaluate pure arithmetic expressions without spawning a process.
  final mathResult = evaluateSafeMathExpression(normalizedCode);
  if (mathResult != null) {
    sw.stop();
    final formatted = mathResult == mathResult.roundToDouble()
        ? mathResult.round().toString()
        : mathResult.toString();
    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: 'Calculated = $formatted',
      output: formatted,
      succeeded: true,
      status: ToolExecutionStatus.succeeded,
      durationMs: sw.elapsedMilliseconds,
      code: normalizedCode,
      language: 'math',
    );
  }

  final isJs = language == 'js' || language == 'javascript' || language == 'node';
  final normalizedLang = isJs ? 'javascript' : 'python';
  final executable = resolveRuntimeBinary(isJs: isJs);

  if (executable == null) {
    sw.stop();
    final name = isJs ? 'Node.js' : 'Python 3';
    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: '$name not found',
      output:
          '$name is not installed on this Mac. Install it with Homebrew (`brew install ${isJs ? "node" : "python3"}`) to run $normalizedLang code.',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      code: normalizedCode,
      language: normalizedLang,
    );
  }

  final extension = isJs ? 'js' : 'py';
  Directory? sandboxDir;
  try {
    sandboxDir = await Directory.systemTemp.createTemp('panda_sandbox_');
    final scriptName = 'script.$extension';
    final scriptFile = File(p.join(sandboxDir.path, scriptName));
    await scriptFile.writeAsString(normalizedCode);

    final args = isJs ? [scriptFile.path] : ['-I', scriptFile.path];
    final process = await Process.start(
      executable,
      args,
      workingDirectory: sandboxDir.path,
      includeParentEnvironment: false,
      environment: {
        'PATH': '/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin',
        'HOME': sandboxDir.path,
        'TMPDIR': sandboxDir.path,
        'PYTHONDONTWRITEBYTECODE': '1',
      },
    );

    final stdoutBuf = StringBuffer();
    final stderrBuf = StringBuffer();
    final stdoutSub = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((chunk) {
          if (stdoutBuf.length < _maxOutputBytes) stdoutBuf.write(chunk);
        });
    final stderrSub = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((chunk) {
          if (stderrBuf.length < _maxOutputBytes) stderrBuf.write(chunk);
        });

    var timedOut = false;
    final exitCode = await process.exitCode.timeout(
      _executionTimeout,
      onTimeout: () {
        timedOut = true;
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    await stdoutSub.cancel();
    await stderrSub.cancel();
    sw.stop();

    // Collect any artifacts generated inside the isolated sandbox before cleanup.
    final artifacts = <GeneratedFileArtifact>[];
    try {
      await for (final entity in sandboxDir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name == scriptName) continue;
        final length = await entity.length();
        var preview = '';
        if (length > 0 && length <= _maxArtifactPreviewBytes) {
          try {
            preview = await entity.readAsString();
          } catch (_) {}
        }
        artifacts.add(
          GeneratedFileArtifact(
            name: name,
            sizeBytes: length,
            previewContent: preview,
          ),
        );
      }
    } catch (_) {}

    if (timedOut) {
      return ToolExecutionRecord(
        toolId: 'code_execution',
        toolName: 'Code execution',
        summary: 'Timed out after 10s',
        output: 'Execution stopped after reaching the 10-second safety limit.',
        succeeded: false,
        status: ToolExecutionStatus.failed,
        durationMs: sw.elapsedMilliseconds,
        code: normalizedCode,
        language: normalizedLang,
        generatedFiles: artifacts,
      );
    }

    final out = stdoutBuf.toString().trim();
    final err = stderrBuf.toString().trim();
    final succeeded = exitCode == 0;
    final combined = succeeded
        ? (out.isEmpty ? '(No output)' : out)
        : [
            if (out.isNotEmpty) out,
            if (err.isNotEmpty) 'Error:\n$err',
          ].join('\n\n');

    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: succeeded
          ? 'Ran ${isJs ? "JavaScript" : "Python"} in sandbox'
          : 'Exit code $exitCode',
      output: combined.length > _maxOutputBytes
          ? '${combined.substring(0, _maxOutputBytes)}\n... [truncated]'
          : combined,
      succeeded: succeeded,
      status: succeeded
          ? ToolExecutionStatus.succeeded
          : ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      code: normalizedCode,
      language: normalizedLang,
      generatedFiles: artifacts,
    );
  } catch (error) {
    sw.stop();
    return ToolExecutionRecord(
      toolId: 'code_execution',
      toolName: 'Code execution',
      summary: 'Sandbox error',
      output: 'Could not run code in sandbox: $error',
      succeeded: false,
      status: ToolExecutionStatus.failed,
      durationMs: sw.elapsedMilliseconds,
      code: normalizedCode,
      language: normalizedLang,
    );
  } finally {
    if (sandboxDir != null && await sandboxDir.exists()) {
      try {
        await sandboxDir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
