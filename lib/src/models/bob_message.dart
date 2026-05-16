enum BobMessageSeverity {
  info('info'),
  error('error');

  const BobMessageSeverity(this.key);

  final String key;

  bool get isError => this == BobMessageSeverity.error;

  static BobMessageSeverity fromKey(String? key) {
    return BobMessageSeverity.values.firstWhere(
      (severity) => severity.key == key,
      orElse: () => BobMessageSeverity.info,
    );
  }
}

class BobMessage {
  const BobMessage({
    required this.id,
    required this.title,
    required this.body,
    required this.severity,
    required this.receivedAt,
    this.repositoryPath,
    this.outputExcerpt = '',
  });

  final String id;
  final String title;
  final String body;
  final BobMessageSeverity severity;
  final DateTime receivedAt;
  final String? repositoryPath;
  final String outputExcerpt;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'severity': severity.key,
      'receivedAt': receivedAt.toIso8601String(),
      'repositoryPath': repositoryPath,
      'outputExcerpt': outputExcerpt,
    };
  }

  factory BobMessage.fromJson(Map<String, Object?> json) {
    return BobMessage(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      severity: BobMessageSeverity.fromKey(json['severity'] as String?),
      receivedAt:
          DateTime.tryParse(json['receivedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      repositoryPath: json['repositoryPath'] as String?,
      outputExcerpt: json['outputExcerpt'] as String? ?? '',
    );
  }
}
