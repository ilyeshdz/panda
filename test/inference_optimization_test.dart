import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/inference/context_budget.dart';
import 'package:inline_ai/core/inference/inference_engine.dart';
import 'package:inline_ai/core/inference/stream_smoother.dart';

void main() {
  test('trimMessagesToContextBudget keeps system prompt and latest turns', () {
    final messages = [
      const InferenceMessage(role: ChatRole.system, content: 'System prompt'),
      InferenceMessage(role: ChatRole.user, content: 'a' * 1200),
      InferenceMessage(role: ChatRole.assistant, content: 'b' * 1200),
      InferenceMessage(role: ChatRole.user, content: 'c' * 1200),
      const InferenceMessage(role: ChatRole.user, content: 'Latest question'),
    ];

    final trimmed = trimMessagesToContextBudget(
      messages,
      contextTokens: 1600,
      reserveOutputTokens: 1000,
    );

    expect(trimmed.first.role, ChatRole.system);
    expect(trimmed.last.content, 'Latest question');
    expect(trimmed.length, lessThan(messages.length));
  });

  test('smoothTextStream preserves exact text order and flushes completely', () async {
    Stream<String> bursts() async* {
      yield 'Hello world, ';
      yield 'this is a smooth ';
      yield 'streaming test!';
    }

    final chunks = await smoothTextStream(
      bursts(),
      tickInterval: const Duration(milliseconds: 5),
    ).toList();

    expect(chunks.join(), 'Hello world, this is a smooth streaming test!');
    expect(chunks.length, greaterThan(3));
  });
}
