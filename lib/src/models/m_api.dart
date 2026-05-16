import 'report_metadata.dart';

enum ApiExposureClassification {
  fullyPublic('fully_public', 'Fully public'),
  requiresAuth('requires_auth', 'Requires auth'),
  requiresAuthAndRoleOrHierarchy(
    'requires_auth_and_role_or_hierarchy',
    'Requires auth and role',
  ),
  privateInternal('private_internal', 'Private/internal'),
  unknown('unknown', 'Unknown');

  const ApiExposureClassification(this.key, this.label);

  final String key;
  final String label;

  static ApiExposureClassification fromKey(String? key) {
    return ApiExposureClassification.values.firstWhere(
      (classification) => classification.key == key,
      orElse: () => ApiExposureClassification.unknown,
    );
  }
}

class MApiRoute {
  const MApiRoute({
    required this.id,
    required this.method,
    required this.path,
    required this.sourceFile,
    required this.line,
    this.exposure = ApiExposureClassification.unknown,
    this.authNotes = '',
    this.handler = '',
    this.middleware = const [],
    this.confidence = 0.6,
    this.reviewStatus = 'generated',
    this.evidence = const [],
    this.uncertaintyNotes = const [],
    this.needsStrongerAuthorization = false,
    this.userEdited = false,
  });

  final String id;
  final String method;
  final String path;
  final String sourceFile;
  final int line;
  final ApiExposureClassification exposure;
  final String authNotes;
  final String handler;
  final List<String> middleware;
  final double confidence;
  final String reviewStatus;
  final List<String> evidence;
  final List<String> uncertaintyNotes;
  final bool needsStrongerAuthorization;
  final bool userEdited;

  MApiRoute copyWith({
    ApiExposureClassification? exposure,
    String? authNotes,
    String? handler,
    List<String>? middleware,
    double? confidence,
    String? reviewStatus,
    List<String>? evidence,
    List<String>? uncertaintyNotes,
    bool? needsStrongerAuthorization,
    bool? userEdited,
  }) {
    return MApiRoute(
      id: id,
      method: method,
      path: path,
      sourceFile: sourceFile,
      line: line,
      exposure: exposure ?? this.exposure,
      authNotes: authNotes ?? this.authNotes,
      handler: handler ?? this.handler,
      middleware: middleware ?? this.middleware,
      confidence: confidence ?? this.confidence,
      reviewStatus: reviewStatus ?? this.reviewStatus,
      evidence: evidence ?? this.evidence,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
      needsStrongerAuthorization:
          needsStrongerAuthorization ?? this.needsStrongerAuthorization,
      userEdited: userEdited ?? this.userEdited,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'method': method,
      'path': path,
      'sourceFile': sourceFile,
      'line': line,
      'exposure': exposure.key,
      'authNotes': authNotes,
      'handler': handler,
      'middleware': middleware,
      'confidence': confidence,
      'reviewStatus': reviewStatus,
      'evidence': evidence,
      'uncertaintyNotes': uncertaintyNotes,
      'needsStrongerAuthorization': needsStrongerAuthorization,
      'userEdited': userEdited,
    };
  }

  factory MApiRoute.fromJson(Map<String, Object?> json) {
    return MApiRoute(
      id: json['id'] as String? ?? '',
      method: json['method'] as String? ?? '',
      path: json['path'] as String? ?? '',
      sourceFile: json['sourceFile'] as String? ?? '',
      line: _int(json['line']),
      exposure: ApiExposureClassification.fromKey(json['exposure'] as String?),
      authNotes: json['authNotes'] as String? ?? '',
      handler: json['handler'] as String? ?? '',
      middleware: _stringList(json['middleware']),
      confidence: _double(json['confidence'], fallback: 0.6),
      reviewStatus: json['reviewStatus'] as String? ?? 'generated',
      evidence: _stringList(json['evidence']),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
      needsStrongerAuthorization: json['needsStrongerAuthorization'] == true,
      userEdited: json['userEdited'] == true,
    );
  }
}

class MApiOutboundRequest {
  const MApiOutboundRequest({
    required this.id,
    required this.destination,
    required this.sourceFile,
    required this.line,
    this.method = '',
    this.purpose = '',
    this.confidence = 0.55,
    this.evidence = const [],
  });

  final String id;
  final String destination;
  final String sourceFile;
  final int line;
  final String method;
  final String purpose;
  final double confidence;
  final List<String> evidence;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'destination': destination,
      'sourceFile': sourceFile,
      'line': line,
      'method': method,
      'purpose': purpose,
      'confidence': confidence,
      'evidence': evidence,
    };
  }

  factory MApiOutboundRequest.fromJson(Map<String, Object?> json) {
    return MApiOutboundRequest(
      id: json['id'] as String? ?? '',
      destination: json['destination'] as String? ?? '',
      sourceFile: json['sourceFile'] as String? ?? '',
      line: _int(json['line']),
      method: json['method'] as String? ?? '',
      purpose: json['purpose'] as String? ?? '',
      confidence: _double(json['confidence'], fallback: 0.55),
      evidence: _stringList(json['evidence']),
    );
  }
}

class MApiReport {
  const MApiReport({
    required this.metadata,
    required this.routes,
    required this.outboundRequests,
    this.existingOpenApiFiles = const [],
    this.generatedOpenApiPath,
    this.openApiDraft = const {},
    this.uncertaintyNotes = const [],
  });

  final ReportMetadata metadata;
  final List<MApiRoute> routes;
  final List<MApiOutboundRequest> outboundRequests;
  final List<String> existingOpenApiFiles;
  final String? generatedOpenApiPath;
  final Map<String, Object?> openApiDraft;
  final List<String> uncertaintyNotes;

  MApiReport copyWith({
    ReportMetadata? metadata,
    List<MApiRoute>? routes,
    List<MApiOutboundRequest>? outboundRequests,
    List<String>? existingOpenApiFiles,
    String? generatedOpenApiPath,
    Map<String, Object?>? openApiDraft,
    List<String>? uncertaintyNotes,
  }) {
    return MApiReport(
      metadata: metadata ?? this.metadata,
      routes: routes ?? this.routes,
      outboundRequests: outboundRequests ?? this.outboundRequests,
      existingOpenApiFiles: existingOpenApiFiles ?? this.existingOpenApiFiles,
      generatedOpenApiPath: generatedOpenApiPath ?? this.generatedOpenApiPath,
      openApiDraft: openApiDraft ?? this.openApiDraft,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'routes': routes.map((route) => route.toJson()).toList(),
      'outboundRequests': outboundRequests
          .map((request) => request.toJson())
          .toList(),
      'existingOpenApiFiles': existingOpenApiFiles,
      'generatedOpenApiPath': generatedOpenApiPath,
      'openApiDraft': openApiDraft,
      'uncertaintyNotes': uncertaintyNotes,
    };
  }

  factory MApiReport.fromJson(Map<String, Object?> json) {
    return MApiReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      routes: _list(json['routes'], MApiRoute.fromJson),
      outboundRequests: _list(
        json['outboundRequests'],
        MApiOutboundRequest.fromJson,
      ),
      existingOpenApiFiles: _stringList(json['existingOpenApiFiles']),
      generatedOpenApiPath: json['generatedOpenApiPath'] as String?,
      openApiDraft: _objectMap(json['openApiDraft']),
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
  }
}

int _int(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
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

Map<String, Object?> _objectMap(Object? value) {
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
