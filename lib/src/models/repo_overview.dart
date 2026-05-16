import 'report_metadata.dart';

class RepoOverviewContent {
  const RepoOverviewContent({
    this.classificationLabel = '',
    this.overview = '',
    this.mainFeatures = const [],
    this.mainRequirements = const [],
    this.uncertaintyNotes = const [],
  });

  final String classificationLabel;
  final String overview;
  final List<String> mainFeatures;
  final List<String> mainRequirements;
  final List<String> uncertaintyNotes;

  bool get isEmpty =>
      classificationLabel.isEmpty &&
      overview.isEmpty &&
      mainFeatures.isEmpty &&
      mainRequirements.isEmpty;

  RepoOverviewContent copyWith({
    String? classificationLabel,
    String? overview,
    List<String>? mainFeatures,
    List<String>? mainRequirements,
    List<String>? uncertaintyNotes,
  }) {
    return RepoOverviewContent(
      classificationLabel: classificationLabel ?? this.classificationLabel,
      overview: overview ?? this.overview,
      mainFeatures: mainFeatures ?? this.mainFeatures,
      mainRequirements: mainRequirements ?? this.mainRequirements,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'classificationLabel': classificationLabel,
      'overview': overview,
      'mainFeatures': mainFeatures,
      'mainRequirements': mainRequirements,
      'uncertaintyNotes': uncertaintyNotes,
    };
  }

  factory RepoOverviewContent.fromJson(Map<String, Object?> json) {
    return RepoOverviewContent(
      classificationLabel: json['classificationLabel'] as String? ?? '',
      overview: json['overview'] as String? ?? '',
      mainFeatures: _stringList(json['mainFeatures']),
      mainRequirements: _stringList(json['mainRequirements']),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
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

class RepoOverviewReport {
  const RepoOverviewReport({
    required this.metadata,
    required this.generated,
    this.confirmed,
  });

  final ReportMetadata metadata;
  final RepoOverviewContent generated;
  final RepoOverviewContent? confirmed;

  RepoOverviewContent get effectiveContent => confirmed ?? generated;

  RepoOverviewReport copyWith({
    ReportMetadata? metadata,
    RepoOverviewContent? generated,
    RepoOverviewContent? confirmed,
  }) {
    return RepoOverviewReport(
      metadata: metadata ?? this.metadata,
      generated: generated ?? this.generated,
      confirmed: confirmed ?? this.confirmed,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'generated': generated.toJson(),
      'confirmed': confirmed?.toJson(),
    };
  }

  factory RepoOverviewReport.fromJson(Map<String, Object?> json) {
    final confirmedJson = json['confirmed'];
    return RepoOverviewReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      generated: RepoOverviewContent.fromJson(
        json['generated'] as Map<String, Object?>? ?? const {},
      ),
      confirmed: confirmedJson is Map<String, Object?>
          ? RepoOverviewContent.fromJson(confirmedJson)
          : null,
    );
  }
}
