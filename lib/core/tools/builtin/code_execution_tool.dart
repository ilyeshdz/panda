import '../inline_tool.dart';
import '../tool_models.dart';
import 'code_execution_tool_stub.dart'
    if (dart.library.io) 'code_execution_tool_io.dart';

/// Sandboxed code execution tool (enabled by default).
///
/// Runs scripts in an isolated temporary directory with a stripped environment,
/// strict timeout, and output cap — or evaluates arithmetic safely in pure Dart.
class CodeExecutionTool implements InlineTool {
  const CodeExecutionTool();

  @override
  String get id => 'code_execution';

  @override
  String get name => 'Code execution';

  @override
  String get description =>
      'Runs Python, JavaScript, or quick calculations in an isolated sandbox.';

  @override
  ChatActivityPhase get activityPhase => ChatActivityPhase.runningCode;

  @override
  ToolPermissionLevel get permissionLevel => ToolPermissionLevel.automatic;

  @override
  Future<ToolExecutionRecord> execute(Map<String, dynamic> args) {
    final language = (args['language'] as String? ?? 'python').toLowerCase();
    final code = args['code'] as String? ?? '';
    return executeSandboxedCode(language: language, code: code);
  }
}

/// Safe pure-Dart recursive-descent arithmetic evaluator for quick math.
double? evaluateSafeMathExpression(String expr) {
  final sanitized = expr
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll(',', '.')
      .trim();
  if (sanitized.isEmpty ||
      !RegExp(r'^[\d\s+\-*/().^%]+$').hasMatch(sanitized)) {
    return null;
  }
  try {
    final parser = _MathParser(sanitized);
    final value = parser.parseExpression();
    if (!parser.isAtEnd || !value.isFinite) return null;
    return value;
  } catch (_) {
    return null;
  }
}

class _MathParser {
  _MathParser(this.input);

  final String input;
  int _pos = 0;

  bool get isAtEnd {
    _skipSpaces();
    return _pos >= input.length;
  }

  void _skipSpaces() {
    while (_pos < input.length && input[_pos].trim().isEmpty) {
      _pos++;
    }
  }

  double parseExpression() {
    var left = _parseTerm();
    while (true) {
      _skipSpaces();
      if (_pos >= input.length) break;
      final ch = input[_pos];
      if (ch == '+') {
        _pos++;
        left += _parseTerm();
      } else if (ch == '-') {
        _pos++;
        left -= _parseTerm();
      } else {
        break;
      }
    }
    return left;
  }

  double _parseTerm() {
    var left = _parsePower();
    while (true) {
      _skipSpaces();
      if (_pos >= input.length) break;
      final ch = input[_pos];
      if (ch == '*') {
        _pos++;
        left *= _parsePower();
      } else if (ch == '/') {
        _pos++;
        final right = _parsePower();
        if (right == 0) throw StateError('Division by zero');
        left /= right;
      } else if (ch == '%') {
        _pos++;
        left %= _parsePower();
      } else {
        break;
      }
    }
    return left;
  }

  double _parsePower() {
    var base = _parseUnary();
    _skipSpaces();
    if (_pos < input.length && input[_pos] == '^') {
      _pos++;
      final exp = _parsePower();
      base = _pow(base, exp);
    }
    return base;
  }

  double _pow(double base, double exp) {
    if (exp == exp.roundToDouble() && exp.abs() <= 100) {
      var result = 1.0;
      final count = exp.abs().round();
      for (var i = 0; i < count; i++) {
        result *= base;
      }
      return exp < 0 ? 1.0 / result : result;
    }
    throw StateError('Non-integer exponent');
  }

  double _parseUnary() {
    _skipSpaces();
    if (_pos < input.length && input[_pos] == '-') {
      _pos++;
      return -_parseUnary();
    }
    if (_pos < input.length && input[_pos] == '+') {
      _pos++;
      return _parseUnary();
    }
    return _parsePrimary();
  }

  double _parsePrimary() {
    _skipSpaces();
    if (_pos >= input.length) throw StateError('Unexpected end');
    if (input[_pos] == '(') {
      _pos++;
      final value = parseExpression();
      _skipSpaces();
      if (_pos >= input.length || input[_pos] != ')') {
        throw StateError('Missing closing parenthesis');
      }
      _pos++;
      return value;
    }
    final start = _pos;
    while (_pos < input.length &&
        (RegExp(r'\d').hasMatch(input[_pos]) || input[_pos] == '.')) {
      _pos++;
    }
    if (start == _pos) throw StateError('Expected number');
    return double.parse(input.substring(start, _pos));
  }
}
