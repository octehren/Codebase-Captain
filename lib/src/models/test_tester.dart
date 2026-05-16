import 'report_metadata.dart';

class TestFinding {
  const TestFinding({
    required this.id,
    required this.category,
    required this.message,
    this.sourceFile,
    this.confidence = 0.6,
    this.hidden = false,
  });

  final String id;
  final String category;
  final String message;
  final String? sourceFile;
  final double confidence;
  final bool hidden;

  TestFinding copyWith({bool? hidden}) {
    return TestFinding(
      id: id,
      category: category,
      message: message,
      sourceFile: sourceFile,
      confidence: confidence,
      hidden: hidden ?? this.hidden,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'category': category,
      'message': message,
      'sourceFile': sourceFile,
      'confidence': confidence,
      'hidden': hidden,
    };
  }

  factory TestFinding.fromJson(Map<String, Object?> json) {
    return TestFinding(
      id: json['id'] as String? ?? '',
      category: json['category'] as String? ?? '',
      message: json['message'] as String? ?? '',
      sourceFile: json['sourceFile'] as String?,
      confidence: _double(json['confidence'], fallback: 0.6),
      hidden: json['hidden'] == true,
    );
  }
}

class TestTesterReport {
  const TestTesterReport({
    required this.metadata,
    required this.grade,
    required this.coveragePercent,
    required this.coverageIsMeasured,
    required this.summary,
    required this.testFiles,
    required this.frameworks,
    required this.findings,
    this.strengths = const [],
    this.weaknesses = const [],
    this.flakyTestRisks = const [],
    this.sideEffectRisks = const [],
    this.mockQualityFindings = const [],
    this.missingCoverageAreas = const [],
    this.uncertaintyNotes = const [],
    this.userNotes = '',
  });

  final ReportMetadata metadata;
  final String grade;
  final double coveragePercent;
  final bool coverageIsMeasured;
  final String summary;
  final List<String> testFiles;
  final List<String> frameworks;
  final List<TestFinding> findings;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> flakyTestRisks;
  final List<String> sideEffectRisks;
  final List<String> mockQualityFindings;
  final List<String> missingCoverageAreas;
  final List<String> uncertaintyNotes;
  final String userNotes;

  int get hiddenFindingCount =>
      findings.where((finding) => finding.hidden).length;

  TestTesterReport copyWith({
    ReportMetadata? metadata,
    String? grade,
    double? coveragePercent,
    bool? coverageIsMeasured,
    String? summary,
    List<String>? testFiles,
    List<String>? frameworks,
    List<TestFinding>? findings,
    List<String>? strengths,
    List<String>? weaknesses,
    List<String>? flakyTestRisks,
    List<String>? sideEffectRisks,
    List<String>? mockQualityFindings,
    List<String>? missingCoverageAreas,
    List<String>? uncertaintyNotes,
    String? userNotes,
  }) {
    return TestTesterReport(
      metadata: metadata ?? this.metadata,
      grade: grade ?? this.grade,
      coveragePercent: coveragePercent ?? this.coveragePercent,
      coverageIsMeasured: coverageIsMeasured ?? this.coverageIsMeasured,
      summary: summary ?? this.summary,
      testFiles: testFiles ?? this.testFiles,
      frameworks: frameworks ?? this.frameworks,
      findings: findings ?? this.findings,
      strengths: strengths ?? this.strengths,
      weaknesses: weaknesses ?? this.weaknesses,
      flakyTestRisks: flakyTestRisks ?? this.flakyTestRisks,
      sideEffectRisks: sideEffectRisks ?? this.sideEffectRisks,
      mockQualityFindings: mockQualityFindings ?? this.mockQualityFindings,
      missingCoverageAreas: missingCoverageAreas ?? this.missingCoverageAreas,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      userNotes: userNotes ?? this.userNotes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'grade': grade,
      'coveragePercent': coveragePercent,
      'coverageIsMeasured': coverageIsMeasured,
      'summary': summary,
      'testFiles': testFiles,
      'frameworks': frameworks,
      'findings': findings.map((finding) => finding.toJson()).toList(),
      'strengths': strengths,
      'weaknesses': weaknesses,
      'flakyTestRisks': flakyTestRisks,
      'sideEffectRisks': sideEffectRisks,
      'mockQualityFindings': mockQualityFindings,
      'missingCoverageAreas': missingCoverageAreas,
      'uncertaintyNotes': uncertaintyNotes,
      'userNotes': userNotes,
    };
  }

  factory TestTesterReport.fromJson(Map<String, Object?> json) {
    return TestTesterReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      grade: json['grade'] as String? ?? 'C',
      coveragePercent: _double(json['coveragePercent'], fallback: 0),
      coverageIsMeasured: json['coverageIsMeasured'] == true,
      summary: json['summary'] as String? ?? '',
      testFiles: _stringList(json['testFiles']),
      frameworks: _stringList(json['frameworks']),
      findings: _list(json['findings'], TestFinding.fromJson),
      strengths: _stringList(json['strengths']),
      weaknesses: _stringList(json['weaknesses']),
      flakyTestRisks: _stringList(json['flakyTestRisks']),
      sideEffectRisks: _stringList(json['sideEffectRisks']),
      mockQualityFindings: _stringList(json['mockQualityFindings']),
      missingCoverageAreas: _stringList(json['missingCoverageAreas']),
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
