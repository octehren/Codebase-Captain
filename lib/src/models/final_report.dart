import 'report_metadata.dart';
import 'tab_state.dart';

class ReportRefinementPass {
  const ReportRefinementPass({
    required this.version,
    required this.refinedAt,
    required this.inputFingerprint,
    this.improvedInsights = const [],
    this.preservedConfirmedContent = const [],
    this.uncertaintyNotes = const [],
  });

  final int version;
  final DateTime refinedAt;
  final String inputFingerprint;
  final List<String> improvedInsights;
  final List<String> preservedConfirmedContent;
  final List<String> uncertaintyNotes;

  Map<String, Object?> toJson() {
    return {
      'version': version,
      'refinedAt': refinedAt.toIso8601String(),
      'inputFingerprint': inputFingerprint,
      'improvedInsights': improvedInsights,
      'preservedConfirmedContent': preservedConfirmedContent,
      'uncertaintyNotes': uncertaintyNotes,
    };
  }

  factory ReportRefinementPass.fromJson(Map<String, Object?> json) {
    return ReportRefinementPass(
      version: _int(json['version']) ?? 1,
      refinedAt:
          DateTime.tryParse(json['refinedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      inputFingerprint: json['inputFingerprint'] as String? ?? '',
      improvedInsights: _stringList(json['improvedInsights']),
      preservedConfirmedContent: _stringList(json['preservedConfirmedContent']),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
  }

  static ReportRefinementPass fromBobJson({
    required int version,
    required DateTime refinedAt,
    required String inputFingerprint,
    required Map<String, Object?> json,
  }) {
    return ReportRefinementPass(
      version: version,
      refinedAt: refinedAt,
      inputFingerprint: inputFingerprint,
      improvedInsights: _stringList(json['improvedInsights']),
      preservedConfirmedContent: _stringList(json['preservedConfirmedContent']),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
  }

  static int? _int(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
}

class FinalReport {
  const FinalReport({
    required this.metadata,
    required this.selectedTabIds,
    required this.tabStates,
    required this.reportSnapshots,
    this.userEdits = '',
    this.uncertaintyNotes = const [],
    this.hiddenItemCounts = const {},
    this.refinements = const [],
    this.exportedMarkdownPath,
    this.exportedJsonPath,
  });

  final ReportMetadata metadata;
  final List<String> selectedTabIds;
  final List<TabConfirmationState> tabStates;
  final Map<String, Object?> reportSnapshots;
  final String userEdits;
  final List<String> uncertaintyNotes;
  final Map<String, int> hiddenItemCounts;
  final List<ReportRefinementPass> refinements;
  final String? exportedMarkdownPath;
  final String? exportedJsonPath;

  bool get isConfirmed => metadata.confirmedAt != null;

  FinalReport copyWith({
    ReportMetadata? metadata,
    List<String>? selectedTabIds,
    List<TabConfirmationState>? tabStates,
    Map<String, Object?>? reportSnapshots,
    String? userEdits,
    List<String>? uncertaintyNotes,
    Map<String, int>? hiddenItemCounts,
    List<ReportRefinementPass>? refinements,
    String? exportedMarkdownPath,
    String? exportedJsonPath,
  }) {
    return FinalReport(
      metadata: metadata ?? this.metadata,
      selectedTabIds: selectedTabIds ?? this.selectedTabIds,
      tabStates: tabStates ?? this.tabStates,
      reportSnapshots: reportSnapshots ?? this.reportSnapshots,
      userEdits: userEdits ?? this.userEdits,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      hiddenItemCounts: hiddenItemCounts ?? this.hiddenItemCounts,
      refinements: refinements ?? this.refinements,
      exportedMarkdownPath: exportedMarkdownPath ?? this.exportedMarkdownPath,
      exportedJsonPath: exportedJsonPath ?? this.exportedJsonPath,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'selectedTabIds': selectedTabIds,
      'tabStates': tabStates.map((state) => state.toJson()).toList(),
      'reportSnapshots': reportSnapshots,
      'userEdits': userEdits,
      'uncertaintyNotes': uncertaintyNotes,
      'hiddenItemCounts': hiddenItemCounts,
      'refinements': refinements.map((pass) => pass.toJson()).toList(),
      'exportedMarkdownPath': exportedMarkdownPath,
      'exportedJsonPath': exportedJsonPath,
    };
  }

  factory FinalReport.fromJson(Map<String, Object?> json) {
    return FinalReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      selectedTabIds: _stringList(json['selectedTabIds']),
      tabStates: _tabStates(json['tabStates']),
      reportSnapshots: _objectMap(json['reportSnapshots']),
      userEdits: json['userEdits'] as String? ?? '',
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
      hiddenItemCounts: _intMap(json['hiddenItemCounts']),
      refinements: _refinements(json['refinements']),
      exportedMarkdownPath: json['exportedMarkdownPath'] as String?,
      exportedJsonPath: json['exportedJsonPath'] as String?,
    );
  }

  static Map<String, Object?> _objectMap(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map) {
      return {
        for (final entry in value.entries) entry.key.toString(): entry.value,
      };
    }
    return const {};
  }

  static Map<String, int> _intMap(Object? value) {
    if (value is! Map) {
      return const {};
    }
    return {
      for (final entry in value.entries)
        entry.key.toString(): entry.value is int
            ? entry.value as int
            : int.tryParse(entry.value.toString()) ?? 0,
    };
  }

  static List<ReportRefinementPass> _refinements(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<Map<String, Object?>>()
        .map(ReportRefinementPass.fromJson)
        .toList(growable: false);
  }

  static List<TabConfirmationState> _tabStates(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<Map<String, Object?>>()
        .map(TabConfirmationState.fromJson)
        .toList(growable: false);
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
}
