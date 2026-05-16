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

  NavalBandReport copyWith({
    ReportMetadata? metadata,
    List<NavalBandEntrypoint>? entrypoints,
    List<String>? uncertaintyNotes,
  }) {
    return NavalBandReport(
      metadata: metadata ?? this.metadata,
      entrypoints: entrypoints ?? this.entrypoints,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
    );
  }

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
    this.commandOverride,
  });

  final String id;
  final String label;
  final String framework;
  final String executable;
  final List<String> arguments;
  final String workingDirectory;
  final List<String> evidence;
  final double confidence;
  final String? commandOverride;

  String get detectedCommandPreview {
    return [executable, ...arguments.map(_quoteIfNeeded)].join(' ');
  }

  String get commandPreview {
    final override = commandOverride?.trim();
    return override == null || override.isEmpty
        ? detectedCommandPreview
        : override;
  }

  String get effectiveExecutable {
    final parts = _splitCommand(commandPreview);
    return parts.isEmpty ? executable : parts.first;
  }

  List<String> get effectiveArguments {
    final parts = _splitCommand(commandPreview);
    return parts.length <= 1 ? arguments : parts.sublist(1);
  }

  bool get hasCommandOverride {
    return commandOverride != null && commandOverride!.trim().isNotEmpty;
  }

  NavalBandEntrypoint copyWith({
    String? commandOverride,
    bool clearCommandOverride = false,
  }) {
    return NavalBandEntrypoint(
      id: id,
      label: label,
      framework: framework,
      executable: executable,
      arguments: arguments,
      workingDirectory: workingDirectory,
      evidence: evidence,
      confidence: confidence,
      commandOverride: clearCommandOverride
          ? null
          : commandOverride ?? this.commandOverride,
    );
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
      'detectedCommandPreview': detectedCommandPreview,
      'commandOverride': commandOverride,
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
      commandOverride: json['commandOverride'] as String?,
    );
  }

  static String _quoteIfNeeded(String value) {
    if (value.contains(RegExp(r'\s'))) {
      return '"${value.replaceAll('"', r'\"')}"';
    }
    return value;
  }

  static List<String> _splitCommand(String command) {
    final parts = <String>[];
    final buffer = StringBuffer();
    String? quote;
    var escaped = false;
    for (final codeUnit in command.runes) {
      final char = String.fromCharCode(codeUnit);
      if (escaped) {
        buffer.write(char);
        escaped = false;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        continue;
      }
      if (quote != null) {
        if (char == quote) {
          quote = null;
        } else {
          buffer.write(char);
        }
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        continue;
      }
      if (char.trim().isEmpty) {
        if (buffer.isNotEmpty) {
          parts.add(buffer.toString());
          buffer.clear();
        }
        continue;
      }
      buffer.write(char);
    }
    if (escaped) {
      buffer.write(r'\');
    }
    if (buffer.isNotEmpty) {
      parts.add(buffer.toString());
    }
    return parts;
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
