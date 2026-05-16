import 'report_metadata.dart';

class NavalBandReport {
  const NavalBandReport({
    required this.metadata,
    required this.entrypoints,
    this.uncertaintyNotes = const [],
  });

  final ReportMetadata metadata;
  final List<NavalBandEntrypoint> entrypoints;
  final List<String> uncertaintyNotes;

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'entrypoints': entrypoints
          .map((entrypoint) => entrypoint.toJson())
          .toList(growable: false),
      'uncertaintyNotes': uncertaintyNotes,
    };
  }

  factory NavalBandReport.fromJson(Map<String, Object?> json) {
    final rawEntrypoints = json['entrypoints'];
    return NavalBandReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      entrypoints: rawEntrypoints is List
          ? rawEntrypoints
                .whereType<Map<String, Object?>>()
                .map(NavalBandEntrypoint.fromJson)
                .toList(growable: false)
          : const [],
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
  }

  NavalBandEntrypoint? entrypointById(String? id) {
    if (id == null) {
      return null;
    }
    for (final entrypoint in entrypoints) {
      if (entrypoint.id == id) {
        return entrypoint;
      }
    }
    return null;
  }
}

class NavalBandEntrypoint {
  const NavalBandEntrypoint({
    required this.id,
    required this.label,
    required this.framework,
    required this.executable,
    required this.arguments,
    required this.workingDirectory,
    required this.evidence,
    required this.confidence,
  });

  final String id;
  final String label;
  final String framework;
  final String executable;
  final List<String> arguments;
  final String workingDirectory;
  final List<String> evidence;
  final double confidence;

  String get commandPreview {
    return [executable, ...arguments.map(_quoteIfNeeded)].join(' ');
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'label': label,
      'framework': framework,
      'executable': executable,
      'arguments': arguments,
      'workingDirectory': workingDirectory,
      'evidence': evidence,
      'confidence': confidence,
      'commandPreview': commandPreview,
    };
  }

  factory NavalBandEntrypoint.fromJson(Map<String, Object?> json) {
    return NavalBandEntrypoint(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? 'Entrypoint',
      framework: json['framework'] as String? ?? 'unknown',
      executable: json['executable'] as String? ?? '',
      arguments: _stringList(json['arguments']),
      workingDirectory: json['workingDirectory'] as String? ?? '.',
      evidence: _stringList(json['evidence']),
      confidence: _double(json['confidence']) ?? 0,
    );
  }

  static String _quoteIfNeeded(String value) {
    if (value.contains(RegExp(r'\s'))) {
      return '"${value.replaceAll('"', r'\"')}"';
    }
    return value;
  }
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.whereType<String>().toList(growable: false);
}

double? _double(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}
