import 'dart:async';
import 'dart:convert';
import 'dart:io';

abstract class FolderPickerService {
  Future<String?> pickFolder({String? title});
}

class ZenityFolderPickerService implements FolderPickerService {
  @override
  Future<String?> pickFolder({String? title}) async {
    try {
      final process = await Process.start('zenity', [
        '--file-selection',
        '--directory',
        '--title',
        title ?? 'Select repository folder',
      ]);
      final stdoutFuture = process.stdout.transform(utf8.decoder).join();
      final stderrFuture = process.stderr.drain<void>();
      final exitCode = await process.exitCode.timeout(
        const Duration(minutes: 2),
      );
      await stderrFuture;
      if (exitCode != 0) {
        return null;
      }
      final selected = (await stdoutFuture).trim();
      return selected.isEmpty ? null : selected;
    } on TimeoutException {
      return null;
    } on ProcessException {
      return null;
    }
  }
}
