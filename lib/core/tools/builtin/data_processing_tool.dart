import 'dart:convert';
import 'dart:math' as math;

import '../inline_tool.dart';
import '../tool_models.dart';

/// Pure-Dart analyzer for CSV and JSON data (works on all platforms including Web).
class DataProcessingTool implements InlineTool {
  const DataProcessingTool();

  @override
  String get id => 'data_processing';

  @override
  String get name => 'Data processing';

  @override
  String get description =>
      'Inspects CSV and JSON tables and calculates summary statistics.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.processingData;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) async {
    final sw = Stopwatch()..start();
    final raw = (args['data'] as String? ?? '').trim();
    final label = args['label'] as String? ?? 'Data';

    if (raw.isEmpty) {
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'No data provided',
        output: '',
        succeeded: false,
        durationMs: sw.elapsedMilliseconds,
      );
    }

    try {
      String report;
      if (raw.startsWith('{') || raw.startsWith('[')) {
        report = _analyzeJson(raw, label);
      } else {
        report = _analyzeCsv(raw, label);
      }
      sw.stop();
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'Analyzed $label',
        output: report,
        succeeded: true,
        durationMs: sw.elapsedMilliseconds,
      );
    } catch (error) {
      sw.stop();
      return ToolExecutionRecord(
        toolId: id,
        toolName: name,
        summary: 'Could not parse $label',
        output: 'Data parsing error: $error',
        succeeded: false,
        durationMs: sw.elapsedMilliseconds,
      );
    }
  }

  String _analyzeJson(String raw, String label) {
    final decoded = jsonDecode(raw);
    final buffer = StringBuffer()..writeln('JSON summary ($label):');
    if (decoded is List) {
      buffer.writeln('- Items: ${decoded.length}');
      if (decoded.isNotEmpty && decoded.first is Map) {
        final keys = (decoded.first as Map).keys.take(12).join(', ');
        buffer.writeln('- Keys: $keys');
        _writeNumericStatsFromMaps(
          decoded.whereType<Map<dynamic, dynamic>>().toList(),
          buffer,
        );
      }
      final sample = decoded.take(3).toList();
      buffer.writeln('- Sample: ${jsonEncode(sample)}');
    } else if (decoded is Map) {
      buffer.writeln('- Top-level keys (${decoded.length}): ${decoded.keys.take(15).join(', ')}');
      for (final entry in decoded.entries.take(8)) {
        final value = entry.value;
        final kind = value is List
            ? 'list(${value.length})'
            : value is Map
            ? 'object(${value.length})'
            : value.runtimeType.toString();
        buffer.writeln('  - ${entry.key}: $kind');
      }
    } else {
      buffer.writeln('- Value type: ${decoded.runtimeType}');
    }
    return buffer.toString().trim();
  }

  String _analyzeCsv(String raw, String label) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'Empty CSV ($label).';

    final delimiter = lines.first.contains('\t')
        ? '\t'
        : (lines.first.contains(';') && !lines.first.contains(','))
        ? ';'
        : ',';
    final headers = _splitRow(lines.first, delimiter);
    final rows = lines.skip(1).map((l) => _splitRow(l, delimiter)).toList();

    final buffer = StringBuffer()
      ..writeln('CSV summary ($label):')
      ..writeln('- Rows: ${rows.length}')
      ..writeln('- Columns (${headers.length}): ${headers.join(', ')}');

    for (var col = 0; col < headers.length && col < 12; col++) {
      final nums = <double>[];
      var nonEmpty = 0;
      for (final row in rows) {
        if (col >= row.length) continue;
        final cell = row[col].trim();
        if (cell.isEmpty) continue;
        nonEmpty++;
        final parsed = double.tryParse(cell.replaceAll(',', ''));
        if (parsed != null && parsed.isFinite) {
          nums.add(parsed);
        }
      }
      if (nums.isNotEmpty && nums.length >= (nonEmpty * 0.6)) {
        final sum = nums.fold<double>(0, (a, b) => a + b);
        final mean = sum / nums.length;
        final minVal = nums.reduce(math.min);
        final maxVal = nums.reduce(math.max);
        buffer.writeln(
          '  - ${headers[col]}: numeric (n=${nums.length}, min=${_fmt(minVal)}, max=${_fmt(maxVal)}, mean=${_fmt(mean)}, sum=${_fmt(sum)})',
        );
      } else {
        buffer.writeln('  - ${headers[col]}: text ($nonEmpty values)');
      }
    }

    if (rows.isNotEmpty) {
      buffer.writeln('- First rows:');
      for (final row in rows.take(3)) {
        buffer.writeln('  ${row.join(' | ')}');
      }
    }
    return buffer.toString().trim();
  }

  void _writeNumericStatsFromMaps(
    List<Map<dynamic, dynamic>> maps,
    StringBuffer buffer,
  ) {
    final keys = maps.first.keys.take(10);
    for (final key in keys) {
      final nums = <double>[];
      for (final map in maps) {
        final v = map[key];
        if (v is num && v.isFinite) nums.add(v.toDouble());
      }
      if (nums.length >= 2) {
        final sum = nums.fold<double>(0, (a, b) => a + b);
        final minVal = nums.reduce(math.min);
        final maxVal = nums.reduce(math.max);
        buffer.writeln(
          '  - $key: min=${_fmt(minVal)}, max=${_fmt(maxVal)}, mean=${_fmt(sum / nums.length)}',
        );
      }
    }
  }

  List<String> _splitRow(String line, String delimiter) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == delimiter && !inQuotes) {
        result.add(current.toString().trim());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    result.add(current.toString().trim());
    return result;
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
}
