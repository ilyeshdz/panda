/// User-friendly AI response style (built-in or custom) selectable globally
/// or per Project without needing prompt-engineering jargon.
class AiStyle {
  const AiStyle({
    required this.id,
    required this.name,
    required this.description,
    required this.tone,
    required this.length,
    required this.detailLevel,
    this.instructions = '',
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final String description;

  /// `'warm'`, `'neutral'`, `'direct'`, `'professional'`, `'playful'`.
  final String tone;

  /// `'short'`, `'medium'`, `'long'`.
  final String length;

  /// `'concise'`, `'balanced'`, `'detailed'`.
  final String detailLevel;
  final String instructions;
  final bool isBuiltIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'tone': tone,
    'length': length,
    'detailLevel': detailLevel,
    if (instructions.isNotEmpty) 'instructions': instructions,
    'isBuiltIn': isBuiltIn,
  };

  factory AiStyle.fromJson(Map<String, dynamic> json) => AiStyle(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Custom',
    description: json['description'] as String? ?? '',
    tone: json['tone'] as String? ?? 'warm',
    length: json['length'] as String? ?? 'medium',
    detailLevel: json['detailLevel'] as String? ?? 'balanced',
    instructions: json['instructions'] as String? ?? '',
    isBuiltIn: json['isBuiltIn'] as bool? ?? false,
  );
}

const List<AiStyle> kBuiltInStyles = [
  AiStyle(
    id: 'balanced',
    name: 'Balanced',
    description: 'Clear, natural answers for everyday conversations.',
    tone: 'warm',
    length: 'medium',
    detailLevel: 'balanced',
    isBuiltIn: true,
  ),
  AiStyle(
    id: 'concise',
    name: 'Concise',
    description: 'Short, straight-to-the-point replies.',
    tone: 'direct',
    length: 'short',
    detailLevel: 'concise',
    isBuiltIn: true,
  ),
  AiStyle(
    id: 'detailed',
    name: 'Detailed',
    description: 'Thorough explanations with examples and steps.',
    tone: 'neutral',
    length: 'long',
    detailLevel: 'detailed',
    isBuiltIn: true,
  ),
  AiStyle(
    id: 'friendly',
    name: 'Friendly',
    description: 'Warm, approachable explanations in plain language.',
    tone: 'warm',
    length: 'medium',
    detailLevel: 'balanced',
    instructions: 'Keep explanations encouraging and jargon-free.',
    isBuiltIn: true,
  ),
  AiStyle(
    id: 'technical',
    name: 'Technical',
    description: 'Precise, structured responses for coding and analysis.',
    tone: 'professional',
    length: 'medium',
    detailLevel: 'detailed',
    instructions: 'Prefer exact terminology, code snippets, and tradeoffs.',
    isBuiltIn: true,
  ),
];
