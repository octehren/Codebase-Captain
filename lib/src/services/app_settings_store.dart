import 'dart:io';

import '../models/app_language.dart';
import '../models/app_theme.dart';
import '../models/bob_message.dart';
import '../models/project_metadata.dart';
import 'json_file_store.dart';

abstract class AppSettingsStore {
  Future<AppTheme> loadTheme();
  Future<void> saveTheme(AppTheme theme);
  Future<AppLanguage> loadLanguage();
  Future<void> saveLanguage(AppLanguage language);
  Future<List<RecentProject>> loadRecentProjects();
  Future<void> saveRecentProjects(List<RecentProject> projects);
  Future<void> saveBobMessages(List<BobMessage> messages);
}

class FileAppSettingsStore implements AppSettingsStore {
  FileAppSettingsStore({Directory? baseDirectory})
    : _baseDirectory = baseDirectory ?? _defaultBaseDirectory();

  final Directory _baseDirectory;
  final JsonFileStore _store = const JsonFileStore();

  File get _file => File('${_baseDirectory.path}/settings.json');

  @override
  Future<AppTheme> loadTheme() async {
    final json = await _store.readMap(_file);
    return AppTheme.fromKey(json['theme'] as String?);
  }

  @override
  Future<void> saveTheme(AppTheme theme) async {
    final json = Map<String, Object?>.from(await _store.readMap(_file));
    json['theme'] = theme.key;
    await _store.writeMap(_file, json);
  }

  @override
  Future<AppLanguage> loadLanguage() async {
    final json = await _store.readMap(_file);
    return AppLanguage.fromKey(json['language'] as String?);
  }

  @override
  Future<void> saveLanguage(AppLanguage language) async {
    final json = Map<String, Object?>.from(await _store.readMap(_file));
    json['language'] = language.key;
    await _store.writeMap(_file, json);
  }

  @override
  Future<List<RecentProject>> loadRecentProjects() async {
    final json = await _store.readMap(_file);
    final rawProjects = json['recentProjects'];
    if (rawProjects is! List) {
      return const [];
    }
    final projects = rawProjects
        .whereType<Map<String, Object?>>()
        .map(RecentProject.fromJson)
        .where((project) => project.repositoryPath.trim().isNotEmpty)
        .toList(growable: false);
    return projects;
  }

  @override
  Future<void> saveRecentProjects(List<RecentProject> projects) async {
    final json = Map<String, Object?>.from(await _store.readMap(_file));
    json['recentProjects'] = projects
        .map((project) => project.toJson())
        .toList(growable: false);
    await _store.writeMap(_file, json);
  }

  @override
  Future<void> saveBobMessages(List<BobMessage> messages) async {
    final json = Map<String, Object?>.from(await _store.readMap(_file));
    json['persistedBobMessages'] = messages
        .map((message) => message.toJson())
        .toList(growable: false);
    json['persistedBobMessagesAt'] = DateTime.now().toIso8601String();
    await _store.writeMap(_file, json);
  }

  static Directory _defaultBaseDirectory() {
    final xdgConfig = Platform.environment['XDG_CONFIG_HOME'];
    if (xdgConfig != null && xdgConfig.isNotEmpty) {
      return Directory('$xdgConfig/codebase_captain');
    }
    final home = Platform.environment['HOME'] ?? '.';
    return Directory('$home/.config/codebase_captain');
  }
}
