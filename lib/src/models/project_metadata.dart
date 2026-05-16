class ProjectMetadata {
  const ProjectMetadata({
    required this.repositoryPath,
    required this.reportDirectory,
    required this.isGitRepository,
    required this.createdAt,
    required this.updatedAt,
  });

  final String repositoryPath;
  final String reportDirectory;
  final bool isGitRepository;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() {
    return {
      'repositoryPath': repositoryPath,
      'reportDirectory': reportDirectory,
      'isGitRepository': isGitRepository,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory ProjectMetadata.fromJson(Map<String, Object?> json) {
    final now = DateTime.now();
    return ProjectMetadata(
      repositoryPath: json['repositoryPath'] as String? ?? '',
      reportDirectory: json['reportDirectory'] as String? ?? '',
      isGitRepository: json['isGitRepository'] == true,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }
}

class RecentProject {
  const RecentProject({required this.repositoryPath, required this.openedAt});

  final String repositoryPath;
  final DateTime openedAt;

  String get displayName {
    final segments = repositoryPath
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return segments.isEmpty ? repositoryPath : segments.last;
  }

  Map<String, Object?> toJson() {
    return {
      'repositoryPath': repositoryPath,
      'openedAt': openedAt.toIso8601String(),
    };
  }

  factory RecentProject.fromJson(Map<String, Object?> json) {
    return RecentProject(
      repositoryPath: json['repositoryPath'] as String? ?? '',
      openedAt:
          DateTime.tryParse(json['openedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
