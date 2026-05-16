import 'report_metadata.dart';

class BranchStory {
  const BranchStory({
    required this.name,
    required this.latestCommitSummary,
    required this.description,
    this.changedFiles = const [],
  });

  final String name;
  final String latestCommitSummary;
  final String description;
  final List<String> changedFiles;

  Map<String, Object?> toJson() {
    return {
      'name': name,
      'latestCommitSummary': latestCommitSummary,
      'description': description,
      'changedFiles': changedFiles,
    };
  }

  factory BranchStory.fromJson(Map<String, Object?> json) {
    final rawChangedFiles = json['changedFiles'];
    return BranchStory(
      name: json['name'] as String? ?? '',
      latestCommitSummary: json['latestCommitSummary'] as String? ?? '',
      description: json['description'] as String? ?? '',
      changedFiles: rawChangedFiles is List
          ? rawChangedFiles.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}

class GrowthCommit {
  const GrowthCommit({
    required this.hash,
    required this.date,
    required this.summary,
    required this.filesChanged,
    required this.insertions,
    required this.deletions,
  });

  final String hash;
  final String date;
  final String summary;
  final int filesChanged;
  final int insertions;
  final int deletions;

  int get totalChanges => insertions + deletions;

  Map<String, Object?> toJson() {
    return {
      'hash': hash,
      'date': date,
      'summary': summary,
      'filesChanged': filesChanged,
      'insertions': insertions,
      'deletions': deletions,
      'totalChanges': totalChanges,
    };
  }

  factory GrowthCommit.fromJson(Map<String, Object?> json) {
    return GrowthCommit(
      hash: json['hash'] as String? ?? '',
      date: json['date'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      filesChanged: json['filesChanged'] as int? ?? 0,
      insertions: json['insertions'] as int? ?? 0,
      deletions: json['deletions'] as int? ?? 0,
    );
  }
}

class GitStoryReport {
  const GitStoryReport({
    required this.metadata,
    required this.defaultBranch,
    required this.branches,
    required this.growthCommits,
  });

  final ReportMetadata metadata;
  final String defaultBranch;
  final List<BranchStory> branches;
  final List<GrowthCommit> growthCommits;

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'defaultBranch': defaultBranch,
      'branches': branches.map((branch) => branch.toJson()).toList(),
      'growthCommits': growthCommits.map((commit) => commit.toJson()).toList(),
    };
  }

  factory GitStoryReport.fromJson(Map<String, Object?> json) {
    return GitStoryReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      defaultBranch: json['defaultBranch'] as String? ?? '',
      branches: _list(json['branches'], BranchStory.fromJson),
      growthCommits: _list(json['growthCommits'], GrowthCommit.fromJson),
    );
  }

  static List<T> _list<T>(
    Object? raw,
    T Function(Map<String, Object?> json) fromJson,
  ) {
    if (raw is! List) {
      return const [];
    }
    return raw
        .whereType<Map<String, Object?>>()
        .map(fromJson)
        .toList(growable: false);
  }
}
