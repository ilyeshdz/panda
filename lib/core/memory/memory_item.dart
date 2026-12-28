/// A single user-controlled memory entry stored strictly on the local device.
///
/// When [projectId] is non-null, the memory belongs strictly to that project's
/// isolated store and is never shared with global chats or other projects.
class MemoryItem {
  const MemoryItem({
    required this.id,
    required this.content,
    this.category = 'general',
    required this.createdAt,
    required this.updatedAt,
    this.source = 'user',
    this.projectId,
    this.embedding,
  });

  final String id;
  final String content;

  /// `'preference'`, `'profile'`, `'project'`, `'fact'`, or `'general'`.
  final String category;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// `'user'` or `'assistant'`.
  final String source;
  final String? projectId;
  final List<double>? embedding;

  MemoryItem copyWith({
    String? content,
    String? category,
    DateTime? updatedAt,
    String? projectId,
    List<double>? embedding,
  }) {
    return MemoryItem(
      id: id,
      content: content ?? this.content,
      category: category ?? this.category,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source,
      projectId: projectId ?? this.projectId,
      embedding: embedding ?? this.embedding,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'category': category,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'source': source,
    if (projectId != null) 'projectId': projectId,
    if (embedding != null && embedding!.isNotEmpty) 'embedding': embedding,
  };

  factory MemoryItem.fromJson(Map<String, dynamic> json) => MemoryItem(
    id: json['id'] as String? ?? '',
    content: json['content'] as String? ?? '',
    category: json['category'] as String? ?? 'general',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    source: json['source'] as String? ?? 'user',
    projectId: json['projectId'] as String?,
    embedding: (json['embedding'] as List<dynamic>?)
        ?.whereType<num>()
        .map((n) => n.toDouble())
        .toList(),
  );
}
