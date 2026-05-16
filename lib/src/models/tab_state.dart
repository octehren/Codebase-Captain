import 'report_metadata.dart';

enum ReportReviewStatus {
  notGenerated('not_generated', 'Not generated'),
  generated('generated', 'Generated'),
  reviewed('reviewed', 'Reviewed'),
  confirmed('confirmed', 'Confirmed'),
  stale('stale', 'Stale'),
  failed('failed', 'Failed');

  const ReportReviewStatus(this.key, this.label);

  final String key;
  final String label;

  bool get isReviewComplete {
    return this == ReportReviewStatus.reviewed ||
        this == ReportReviewStatus.confirmed;
  }

  static ReportReviewStatus fromKey(String? key) {
    return ReportReviewStatus.values.firstWhere(
      (status) => status.key == key,
      orElse: () => ReportReviewStatus.notGenerated,
    );
  }
}

class TabConfirmationState {
  const TabConfirmationState({
    required this.tabId,
    required this.metadata,
    this.status = ReportReviewStatus.notGenerated,
    this.selected = false,
    this.skipped = false,
    this.failureMessage,
  });

  final String tabId;
  final ReportMetadata metadata;
  final ReportReviewStatus status;
  final bool selected;
  final bool skipped;
  final String? failureMessage;

  bool get canFinalize => skipped || status.isReviewComplete;
  bool get isConfirmed => status == ReportReviewStatus.confirmed;
  bool get isStale => status == ReportReviewStatus.stale || metadata.isStale;

  TabConfirmationState copyWith({
    ReportMetadata? metadata,
    ReportReviewStatus? status,
    bool? selected,
    bool? skipped,
    String? failureMessage,
    bool clearFailureMessage = false,
  }) {
    return TabConfirmationState(
      tabId: tabId,
      metadata: metadata ?? this.metadata,
      status: status ?? this.status,
      selected: selected ?? this.selected,
      skipped: skipped ?? this.skipped,
      failureMessage: clearFailureMessage
          ? null
          : failureMessage ?? this.failureMessage,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'tabId': tabId,
      'metadata': metadata.toJson(),
      'status': status.key,
      'selected': selected,
      'skipped': skipped,
      'failureMessage': failureMessage,
    };
  }

  factory TabConfirmationState.fromJson(Map<String, Object?> json) {
    final metadata = ReportMetadata.fromJson(
      json['metadata'] as Map<String, Object?>? ?? const {},
    );
    final explicitStatus = json['status'] as String?;
    return TabConfirmationState(
      tabId: json['tabId'] as String? ?? '',
      metadata: metadata,
      status: explicitStatus == null
          ? _statusFromLegacyMetadata(metadata)
          : ReportReviewStatus.fromKey(explicitStatus),
      selected: json['selected'] == true,
      skipped: json['skipped'] == true,
      failureMessage: json['failureMessage'] as String?,
    );
  }

  static ReportReviewStatus _statusFromLegacyMetadata(ReportMetadata metadata) {
    if (metadata.isStale) {
      return ReportReviewStatus.stale;
    }
    if (metadata.confirmedAt != null || metadata.confirmedByUser) {
      return ReportReviewStatus.confirmed;
    }
    if (metadata.reviewedAt != null) {
      return ReportReviewStatus.reviewed;
    }
    if (metadata.generatedAt != null) {
      return ReportReviewStatus.generated;
    }
    return ReportReviewStatus.notGenerated;
  }
}
