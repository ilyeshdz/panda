import 'attachment.dart';

/// A friendly built-in action exposed via `+`, `Tools`, and `@`.
class BuiltInAction {
  const BuiltInAction({
    required this.id,
    required this.handle,
    required this.title,
    required this.subtitle,
    required this.instruction,
  });

  final String id;
  final String handle;
  final String title;
  final String subtitle;
  final String instruction;

  ChatAttachment toAttachment() => ChatAttachment(
    id: 'action:$id',
    type: AttachmentType.action,
    label: '@$handle',
    actionId: id,
    promptInstruction: instruction,
  );
}

const List<BuiltInAction> kBuiltInActions = [
  BuiltInAction(
    id: 'summarize',
    handle: 'summarize',
    title: 'Summarize',
    subtitle: 'Turn long text or files into crisp key points',
    instruction:
        'Provide a clear, concise summary with the most important points first.',
  ),
  BuiltInAction(
    id: 'explain',
    handle: 'explain',
    title: 'Explain simply',
    subtitle: 'Break down complex ideas in plain language',
    instruction:
        'Explain this in simple, everyday language with a short example if helpful.',
  ),
  BuiltInAction(
    id: 'rewrite',
    handle: 'rewrite',
    title: 'Rewrite',
    subtitle: 'Polish clarity, tone, and readability',
    instruction:
        'Rewrite this to be clearer, more natural, and easier to read while keeping the original meaning.',
  ),
  BuiltInAction(
    id: 'translate',
    handle: 'translate',
    title: 'Translate',
    subtitle: 'Translate cleanly into another language',
    instruction:
        'Translate accurately and naturally into the requested language (or English if unspecified).',
  ),
  BuiltInAction(
    id: 'brainstorm',
    handle: 'brainstorm',
    title: 'Brainstorm',
    subtitle: 'Generate fresh ideas and practical next steps',
    instruction:
        'Brainstorm a diverse, practical list of ideas grouped clearly.',
  ),
  BuiltInAction(
    id: 'review-code',
    handle: 'review-code',
    title: 'Review code',
    subtitle: 'Spot bugs, edge cases, and simpler approaches',
    instruction:
        'Review the code carefully for bugs, edge cases, readability, and maintainability. Give concrete suggestions.',
  ),
];

BuiltInAction? findActionById(String id) {
  for (final action in kBuiltInActions) {
    if (action.id == id) return action;
  }
  return null;
}
