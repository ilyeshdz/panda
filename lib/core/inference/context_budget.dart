import 'inference_engine.dart';

/// Conservative token estimator (~4 characters per token for English/French text).
int estimateMessageTokens(InferenceMessage message) {
  final toolChars = message.toolCalls.fold<int>(
    0,
    (sum, tc) => sum + tc.name.length + tc.rawJson.length + 16,
  );
  return ((message.content.length + toolChars) / 3.8).ceil() + 8;
}

/// Trims older middle conversation turns so prompts reliably stay within the
/// active model's context budget while always preserving:
/// - the leading system message (if any), and
/// - the latest user request (plus any active tool round messages).
List<InferenceMessage> trimMessagesToContextBudget(
  List<InferenceMessage> messages, {
  required int contextTokens,
  int reserveOutputTokens = 1024,
}) {
  if (messages.isEmpty) return messages;
  final budget = (contextTokens - reserveOutputTokens).clamp(512, contextTokens);

  final hasSystem = messages.first.role == ChatRole.system;
  final systemMsg = hasSystem ? messages.first : null;
  final remainder = hasSystem ? messages.sublist(1) : messages;
  if (remainder.isEmpty) return messages;

  var usedTokens = systemMsg != null ? estimateMessageTokens(systemMsg) : 0;
  final keptReversed = <InferenceMessage>[];

  // Always retain the most recent message first.
  for (var i = remainder.length - 1; i >= 0; i--) {
    final msg = remainder[i];
    final cost = estimateMessageTokens(msg);
    if (keptReversed.isNotEmpty && usedTokens + cost > budget) {
      break;
    }
    keptReversed.add(msg);
    usedTokens += cost;
  }

  return [
    ?systemMsg,
    ...keptReversed.reversed,
  ];
}
