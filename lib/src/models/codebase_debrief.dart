import 'report_metadata.dart';

class DebriefFinding {
  const DebriefFinding({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    this.evidencePaths = const [],
    this.confidence = 0.6,
    this.hidden = false,
  });

  final String id;
  final String category;
  final String title;
  final String message;
  final List<String> evidencePaths;
  final double confidence;
  final bool hidden;

  DebriefFinding copyWith({bool? hidden}) {
    return DebriefFinding(
      id: id,
      category: category,
      title: title,
      message: message,
      evidencePaths: evidencePaths,
      confidence: confidence,
      hidden: hidden ?? this.hidden,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'category': category,
      'title': title,
      'message': message,
      'evidencePaths': evidencePaths,
      'confidence': confidence,
      'hidden': hidden,
    };
  }

  factory DebriefFinding.fromJson(Map<String, Object?> json) {
    return DebriefFinding(
      id: json['id'] as String? ?? '',
      category: json['category'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      evidencePaths: _stringList(json['evidencePaths']),
      confidence: _double(json['confidence'], fallback: 0.6),
      hidden: json['hidden'] == true,
    );
  }
}

class CodebaseDebriefReport {
  const CodebaseDebriefReport({
    required this.metadata,
    required this.grade,
    required this.summary,
    required this.criticalFindings,
    required this.importantFindings,
    required this.minorFindings,
    required this.refactorOpportunities,
    required this.redundancyFindings,
    required this.twelveFactorFindings,
    this.uncertaintyNotes = const [],
    this.userNotes = '',
  });

  final ReportMetadata metadata;
  final String grade;
  final String summary;
  final List<DebriefFinding> criticalFindings;
  final List<DebriefFinding> importantFindings;
  final List<DebriefFinding> minorFindings;
  final List<DebriefFinding> refactorOpportunities;
  final List<DebriefFinding> redundancyFindings;
  final List<DebriefFinding> twelveFactorFindings;
  final List<String> uncertaintyNotes;
  final String userNotes;

  int get hiddenFindingCount {
    return [
      ...criticalFindings,
      ...importantFindings,
      ...minorFindings,
      ...refactorOpportunities,
      ...redundancyFindings,
      ...twelveFactorFindings,
    ].where((finding) => finding.hidden).length;
  }

  CodebaseDebriefReport copyWith({
    ReportMetadata? metadata,
    String? grade,
    String? summary,
    List<DebriefFinding>? criticalFindings,
    List<DebriefFinding>? importantFindings,
    List<DebriefFinding>? minorFindings,
    List<DebriefFinding>? refactorOpportunities,
    List<DebriefFinding>? redundancyFindings,
    List<DebriefFinding>? twelveFactorFindings,
    List<String>? uncertaintyNotes,
    String? userNotes,
  }) {
    return CodebaseDebriefReport(
      metadata: metadata ?? this.metadata,
      grade: grade ?? this.grade,
      summary: summary ?? this.summary,
      criticalFindings: criticalFindings ?? this.criticalFindings,
      importantFindings: importantFindings ?? this.importantFindings,
      minorFindings: minorFindings ?? this.minorFindings,
      refactorOpportunities:
          refactorOpportunities ?? this.refactorOpportunities,
      redundancyFindings: redundancyFindings ?? this.redundancyFindings,
      twelveFactorFindings: twelveFactorFindings ?? this.twelveFactorFindings,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      userNotes: userNotes ?? this.userNotes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'grade': grade,
      'summary': summary,
      'criticalFindings': criticalFindings
          .map((finding) => finding.toJson())
          .toList(),
      'importantFindings': importantFindings
          .map((finding) => finding.toJson())
          .toList(),
      'minorFindings': minorFindings
          .map((finding) => finding.toJson())
          .toList(),
      'refactorOpportunities': refactorOpportunities
          .map((finding) => finding.toJson())
          .toList(),
      'redundancyFindings': redundancyFindings
          .map((finding) => finding.toJson())
          .toList(),
      'twelveFactorFindings': twelveFactorFindings
          .map((finding) => finding.toJson())
          .toList(),
      'uncertaintyNotes': uncertaintyNotes,
      'userNotes': userNotes,
    };
  }

  factory CodebaseDebriefReport.fromJson(Map<String, Object?> json) {
    return CodebaseDebriefReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      grade: json['grade'] as String? ?? 'C',
      summary: json['summary'] as String? ?? '',
      criticalFindings: _list(
        json['criticalFindings'],
        DebriefFinding.fromJson,
      ),
      importantFindings: _list(
        json['importantFindings'],
        DebriefFinding.fromJson,
      ),
      minorFindings: _list(json['minorFindings'], DebriefFinding.fromJson),
      refactorOpportunities: _list(
        json['refactorOpportunities'],
        DebriefFinding.fromJson,
      ),
      redundancyFindings: _list(
        json['redundancyFindings'],
        DebriefFinding.fromJson,
      ),
      twelveFactorFindings: _list(
        json['twelveFactorFindings'],
        DebriefFinding.fromJson,
      ),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
      userNotes: json['userNotes'] as String? ?? '',
    );
  }
}

double _double(Object? value, {required double fallback}) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? fallback;
  }
  return fallback;
}

List<T> _list<T>(Object? raw, T Function(Map<String, Object?> json) fromJson) {
  if (raw is! List) {
    return const [];
  }
  return raw
      .whereType<Map<String, Object?>>()
      .map(fromJson)
      .toList(growable: false);
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.whereType<String>().toList(growable: false);
}
