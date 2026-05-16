import 'dart:convert';
import 'dart:io';

class JsonFileStore {
  const JsonFileStore();

  Future<Map<String, Object?>> readMap(File file) async {
    if (!await file.exists()) {
      return const {};
    }
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return const {};
    }
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, Object?>) {
      return decoded;
    }
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry(key.toString(), value));
    }
    return const {};
  }

  Future<void> writeMap(File file, Map<String, Object?> json) async {
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString('${encoder.convert(json)}\n');
  }
}
