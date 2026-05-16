import 'report_metadata.dart';

enum AppMapItemType {
  folder('folder', 'Folder'),
  logicFile('logic_file', 'Logic file'),
  structureFile('structure_file', 'Structure file'),
  declarationFile('declaration_file', 'Declaration file'),
  testFile('test_file', 'Test file'),
  genericFile('generic_file', 'Generic file');

  const AppMapItemType(this.key, this.label);

  final String key;
  final String label;

  static AppMapItemType fromKey(String? key) {
    return AppMapItemType.values.firstWhere(
      (type) => type.key == key,
      orElse: () => AppMapItemType.genericFile,
    );
  }
}

class AppMapItem {
  const AppMapItem({
    required this.path,
    required this.type,
    required this.briefSummary,
    required this.broadSummary,
    this.uncertaintyNotes = const [],
  });

  final String path;
  final AppMapItemType type;
  final String briefSummary;
  final String broadSummary;
  final List<String> uncertaintyNotes;

  bool get isFolder => type == AppMapItemType.folder;

  AppMapItem copyWith({
    AppMapItemType? type,
    String? briefSummary,
    String? broadSummary,
    List<String>? uncertaintyNotes,
  }) {
    return AppMapItem(
      path: path,
      type: type ?? this.type,
      briefSummary: briefSummary ?? this.briefSummary,
      broadSummary: broadSummary ?? this.broadSummary,
      uncertaintyNotes: uncertaintyNotes ?? this.uncertaintyNotes,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'path': path,
      'type': type.key,
      'briefSummary': briefSummary,
      'broadSummary': broadSummary,
      'uncertaintyNotes': uncertaintyNotes,
    };
  }

  factory AppMapItem.fromJson(Map<String, Object?> json) {
    return AppMapItem(
      path: json['path'] as String? ?? '',
      type: AppMapItemType.fromKey(json['type'] as String?),
      briefSummary: json['briefSummary'] as String? ?? '',
      broadSummary: json['broadSummary'] as String? ?? '',
      uncertaintyNotes: _stringList(json['uncertaintyNotes']),
    );
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value.whereType<String>().toList(growable: false);
  }
}

class AppMapReport {
  const AppMapReport({required this.metadata, required this.items});

  final ReportMetadata metadata;
  final List<AppMapItem> items;

  Map<String, Object?> toJson() {
    return {
      'metadata': metadata.toJson(),
      'items': items.map((item) => item.toJson()).toList(),
    };
  }

  factory AppMapReport.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    return AppMapReport(
      metadata: ReportMetadata.fromJson(
        json['metadata'] as Map<String, Object?>? ?? const {},
      ),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, Object?>>()
                .map(AppMapItem.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}
