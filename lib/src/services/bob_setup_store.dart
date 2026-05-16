import 'dart:io';

import 'json_file_store.dart';

abstract class BobSetupStore {
  Future<String?> readApiKey();
  Future<void> writeApiKey(String apiKey);
  Future<void> clearApiKey();
}

class FileBobSetupStore implements BobSetupStore {
  FileBobSetupStore({Directory? baseDirectory})
    : _baseDirectory = baseDirectory ?? _defaultBaseDirectory();

  final Directory _baseDirectory;
  final JsonFileStore _store = const JsonFileStore();

  File get _file => File('${_baseDirectory.path}/bob_setup.json');

  @override
  Future<String?> readApiKey() async {
    final json = await _store.readMap(_file);
    final key = json['apiKey'];
    return key is String && key.trim().isNotEmpty ? key : null;
  }

  @override
  Future<void> writeApiKey(String apiKey) async {
    await _store.writeMap(_file, {'apiKey': apiKey.trim()});
  }

  @override
  Future<void> clearApiKey() async {
    if (await _file.exists()) {
      await _file.delete();
    }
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
