/// A dedicated workspace grouping conversations, instructions, authorized
/// local folders, attached files, optional style, and optional isolated memory.
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.customInstructions = '',
    this.isolatedMemory = true,
    this.attachedFilePaths = const [],
    this.authorizedFolderPaths = const [],
    this.styleId,
    this.archived = false,
  });

  final String id;
  final String name;
  final String customInstructions;

  /// When true, conversations inside this project read and write ONLY this
  /// project's physically isolated memory file.
  final bool isolatedMemory;
  final List<String> attachedFilePaths;
  final List<String> authorizedFolderPaths;
  final String? styleId;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;

  Project copyWith({
    String? name,
    String? customInstructions,
    bool? isolatedMemory,
    List<String>? attachedFilePaths,
    List<String>? authorizedFolderPaths,
    String? styleId,
    bool clearStyleId = false,
    bool? archived,
    DateTime? updatedAt,
  }) {
    return Project(
      id: id,
      name: name ?? this.name,
      customInstructions: customInstructions ?? this.customInstructions,
      isolatedMemory: isolatedMemory ?? this.isolatedMemory,
      attachedFilePaths: attachedFilePaths ?? this.attachedFilePaths,
      authorizedFolderPaths:
          authorizedFolderPaths ?? this.authorizedFolderPaths,
      styleId: clearStyleId ? null : (styleId ?? this.styleId),
      archived: archived ?? this.archived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'customInstructions': customInstructions,
    'isolatedMemory': isolatedMemory,
    'attachedFilePaths': attachedFilePaths,
    'authorizedFolderPaths': authorizedFolderPaths,
    if (styleId != null) 'styleId': styleId,
    if (archived) 'archived': true,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Untitled project',
    customInstructions: json['customInstructions'] as String? ?? '',
    isolatedMemory: json['isolatedMemory'] as bool? ?? true,
    attachedFilePaths: (json['attachedFilePaths'] as List<dynamic>? ?? [])
        .whereType<String>()
        .toList(),
    authorizedFolderPaths:
        (json['authorizedFolderPaths'] as List<dynamic>? ?? [])
            .whereType<String>()
            .toList(),
    styleId: json['styleId'] as String?,
    archived: json['archived'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
  );
}
