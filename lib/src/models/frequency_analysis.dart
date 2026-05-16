import 'report_metadata.dart';

enum DependencyClassification {
  internal('internal', 'Internal'),
  thirdParty('third_party', 'Third party');

  const DependencyClassification(this.key, this.label);

  final String key;
  final String label;

  static DependencyClassification fromKey(String? key) {
    return DependencyClassification.values.firstWhere(
      (classification) => classification.key == key,
      orElse: () => DependencyClassification.internal,
    );
  }
}

class FrequencyEntry {
  const FrequencyEntry({
    required this.identifier,
    required this.directReuseCount,
    required this.indirectReuseCount,
    required this.classification,
    this.directReferencers = const [],
    this.indirectReferencers = const [],
    this.suspectedUnusedDeclaredDependency = false,
  });

  final String identifier;
  final int directReuseCount;
  final int indirectReuseCount;
  final DependencyClassification classification;
  final List<String> directReferencers;
  final List<String> indirectReferencers;
  final bool suspectedUnusedDeclaredDependency;

  int get totalReuseCount => directReuseCount + indirectReuseCount;

  Map<String, Object?> toJson() {
    return {
      'identifier': identifier,
      'directReuseCount': directReuseCount,
      'indirectReuseCount': indirectReuseCount,
      'classification': classification.key,
      'directReferencers': directReferencers,
      'indirectReferencers': indirectReferencers,
      'suspectedUnusedDeclaredDependency': suspectedUnusedDeclaredDependency,
    };
  }

  factory FrequencyEntry.fromJson(Map<String, Object?> json) {
    return FrequencyEntry(
      identifier: json['identifier'] as String? ?? '',
      directReuseCount: json['directReuseCount'] as int? ?? 0,
      indirectReuseCount: json['indirectReuseCount'] as int? ?? 0,
      classification: DependencyClassification.fromKey(
        json['classification'] as String?,
      ),
      directReferencers: _stringList(json['directReferencers']),
      indirectReferencers: _stringList(json['indirectReferencers']),
      suspectedUnusedDeclaredDependency:
          json['suspectedUnusedDeclaredDependency'] == true,
    );
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value.whereType<String>().toList(growable: false);
  }
}

class FrequencyAnalysisReport {
  const FrequencyAnalysisReport({
    required this.metadata,
    required this.entries,
  });

  final ReportMetadata metadata;
  final List<FrequencyEntry> entries;

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'entries': entries.map((entry) => entry.toJson()).toList(),
    };
  }

  factory FrequencyAnalysisReport.fromJson(Map<String, Object?> json) {
    final rawEntries = json['entries'];
    return FrequencyAnalysisReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      entries: rawEntries is List
          ? rawEntries
                .whereType<Map<String, Object?>>()
                .map(FrequencyEntry.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}
