import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/context/attachment.dart';

void main() {
  group('findActiveMention', () {
    test('detects mention at start of text', () {
      final match = findActiveMention('@sum', 4);
      expect(match, isNotNull);
      expect(match!.start, 0);
      expect(match.end, 4);
      expect(match.query, 'sum');
    });

    test('detects bare @ immediately after space or newline', () {
      final afterSpace = findActiveMention('hello @', 7);
      expect(afterSpace, isNotNull);
      expect(afterSpace!.query, '');

      final afterNewline = findActiveMention('hello\n@exp', 10);
      expect(afterNewline, isNotNull);
      expect(afterNewline!.query, 'exp');
    });

    test('ignores email addresses', () {
      expect(findActiveMention('contact user@example.com', 24), isNull);
    });

    test('stops matching after whitespace', () {
      expect(findActiveMention('@summarize this text', 20), isNull);
    });

    test('replaceMention removes token cleanly', () {
      const text = 'Please @sum this';
      final match = findActiveMention(text, 11)!;
      expect(replaceMention(text, match), 'Please this');
    });
  });
}
