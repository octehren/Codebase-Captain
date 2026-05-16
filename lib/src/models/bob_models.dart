import 'report_metadata.dart';

class BobPromptRequest {
  const BobPromptRequest({
    required this.prompt,
    this.repositoryPath,
    this.label,
    this.mode,
    this.expectJson = false,
    this.timeout = const Duration(seconds: 45),
    this.notify = true,
  });

  final String prompt;
  final String? repositoryPath;
  final String? label;
  final String? mode;
  final bool expectJson;
  final Duration timeout;
  final bool notify;
}

class BobResult {
  const BobResult({
    required this.success,
    this.output = '',
    this.json,
    this.errorMessage,
    this.uncertaintyNotes = const [],
  });

  final bool success;
  final String output;
  final Map<String, Object?>? json;
  final String? errorMessage;
  final List<String> uncertaintyNotes;
}

class BobHealthStatus {
  const BobHealthStatus({
    required this.isInstalled,
    required this.isConfigured,
    this.version,
    this.versionOutput = '',
    this.smokeTestPassed = false,
    this.message = '',
  });

  final bool isInstalled;
  final bool isConfigured;
  final String? version;
  final String versionOutput;
  final bool smokeTestPassed;
  final String message;

  bool get ready => isInstalled && isConfigured && smokeTestPassed;

  Map<String, Object?> toJson() {
    return {
      'isInstalled': isInstalled,
      'isConfigured': isConfigured,
      'version': version,
      'versionOutput': versionOutput,
      'smokeTestPassed': smokeTestPassed,
      'message': message,
    };
  }

  factory BobHealthStatus.fromJson(Map<String, Object?> json) {
    return BobHealthStatus(
      isInstalled: json['isInstalled'] == true,
      isConfigured: json['isConfigured'] == true,
      version: json['version'] as String?,
      versionOutput: json['versionOutput'] as String? ?? '',
      smokeTestPassed: json['smokeTestPassed'] == true,
      message: json['message'] as String? ?? '',
    );
  }
}

class BobSetupReport {
  const BobSetupReport({required this.metadata, required this.healthStatus});

  final ReportMetadata metadata;
  final BobHealthStatus healthStatus;

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'healthStatus': healthStatus.toJson(),
    };
  }

  factory BobSetupReport.fromJson(Map<String, Object?> json) {
    return BobSetupReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      healthStatus: BobHealthStatus.fromJson(
        json['healthStatus'] as Map<String, Object?>? ?? const {},
      ),
    );
  }
}
