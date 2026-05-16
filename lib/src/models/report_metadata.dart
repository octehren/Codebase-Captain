enum ReportSource {
  localAnalysis('local_analysis'),
  bob('bob'),
  userEdited('user_edited'),
  mixed('mixed');

  const ReportSource(this.key);

  final String key;

  static ReportSource fromKey(String? key) {
    return ReportSource.values.firstWhere(
      (source) => source.key == key,
      orElse: () => ReportSource.localAnalysis,
    );
  }
}

class ReportMetadata {
  const ReportMetadata({
    this.version = 1,
    this.generatedAt,
    DateTime? reviewedAt,
    DateTime? lastReviewedAt,
    this.confirmedAt,
    this.refinedAt,
    this.confirmedByUser = false,
    this.source = ReportSource.localAnalysis,
    this.uncertaintyNotes = const [],
    this.staleReason,
    this.sourceFingerprint,
  }) : reviewedAt = reviewedAt ?? lastReviewedAt;

  final int version;
  final DateTime? generatedAt;
  final DateTime? reviewedAt;
  final DateTime? confirmedAt;
  final DateTime? refinedAt;
  final bool confirmedByUser;
  final ReportSource source;
  final List<String> uncertaintyNotes;
  final String? staleReason;
  final String? sourceFingerprint;

  DateTime? get lastReviewedAt => reviewedAt;
  bool get isStale => staleReason != null && staleReason!.trim().isNotEmpty;

  ReportMetadata copyWith({
    int? version,
    DateTime? generatedAt,
    DateTime? reviewedAt,
    DateTime? lastReviewedAt,
    DateTime? confirmedAt,
    DateTime? refinedAt,
    bool? confirmedByUser,
    ReportSource? source,
    List<String>? uncertaintyNotes,
    String? staleReason,
    String? sourceFingerprint,
    bool clearStaleReason = false,
    bool clearSourceFingerprint = false,
  }) {
    return ReportMetadata(
      version: version ?? this.version,
      generatedAt: generatedAt ?? this.generatedAt,
      reviewedAt: reviewedAt ?? lastReviewedAt ?? this.reviewedAt,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      refinedAt: refinedAt ?? this.refinedAt,
      confirmedByUser: confirmedByUser ?? this.confirmedByUser,
      source: source ?? this.source,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      staleReason: clearStaleReason ? null : staleReason ?? this.staleReason,
      sourceFingerprint: clearSourceFingerprint
          ? null
          : sourceFingerprint ?? this.sourceFingerprint,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'version': version,
      'generatedAt': generatedAt?.toIso8601String(),
      'reviewedAt': reviewedAt?.toIso8601String(),
      'lastReviewedAt': reviewedAt?.toIso8601String(),
      'confirmedAt': confirmedAt?.toIso8601String(),
      'refinedAt': refinedAt?.toIso8601String(),
      'confirmedByUser': confirmedByUser,
      'source': source.key,
      'uncertaintyNotes': uncertaintyNotes,
      'staleReason': staleReason,
      'sourceFingerprint': sourceFingerprint,
    };
  }

  factory ReportMetadata.fromJson(Map<String, Object?> json) {
    return ReportMetadata(
      version: _int(json['version']) ?? 1,
      generatedAt: _date(json['generatedAt']),
      reviewedAt: _date(json['reviewedAt']),
      lastReviewedAt: _date(json['lastReviewedAt']),
      confirmedAt: _date(json['confirmedAt']),
      refinedAt: _date(json['refinedAt']),
      confirmedByUser: json['confirmedByUser'] == true,
      source: ReportSource.fromKey(json['source'] as String?),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
      staleReason: json['staleReason'] as String?,
      sourceFingerprint: json['sourceFingerprint'] as String?,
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

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value.whereType<String>().toList(growable: false);
  }
}
