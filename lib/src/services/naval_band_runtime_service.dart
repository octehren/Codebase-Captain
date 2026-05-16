import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/naval_band.dart';

abstract class NavalBandRuntimeService {
  Future<NavalBandRuntimeSession> start({
    required String repositoryPath,
    required NavalBandEntrypoint entrypoint,
  });
}

abstract class NavalBandRuntimeSession {
  Future<NavalBandRuntimeResult> get result;
  Future<int> get exitCode async => (await result).exitCode;
  bool kill();
}

class NavalBandRuntimeResult {
  const NavalBandRuntimeResult({
    required this.exitCode,
    this.stdout = '',
    this.stderr = '',
  });

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get success => exitCode == 0;

  String get output {
    final chunks = [
      if (stderr.trim().isNotEmpty) stderr.trim(),
      if (stdout.trim().isNotEmpty) stdout.trim(),
    ];
    return chunks.join('\n');
  }
}

class ProcessNavalBandRuntimeService implements NavalBandRuntimeService {
  const ProcessNavalBandRuntimeService();

  @override
  Future<NavalBandRuntimeSession> start({
    required String repositoryPath,
    required NavalBandEntrypoint entrypoint,
  }) async {
    final process = await Process.start(
      entrypoint.effectiveExecutable,
      entrypoint.effectiveArguments,
      workingDirectory: entrypoint.workingDirectory.isEmpty
          ? repositoryPath
          : entrypoint.workingDirectory,
      runInShell: false,
    );
    return _ProcessNavalBandRuntimeSession(process);
  }
}

class _ProcessNavalBandRuntimeSession implements NavalBandRuntimeSession {
  _ProcessNavalBandRuntimeSession(this._process)
    : _stdout = _readOutput(_process.stdout),
      _stderr = _readOutput(_process.stderr);

  final Process _process;
  final Future<String> _stdout;
  final Future<String> _stderr;

  @override
  Future<NavalBandRuntimeResult> get result async {
    final exitCode = await _process.exitCode;
    final stdout = await _stdout;
    final stderr = await _stderr;
    return NavalBandRuntimeResult(
      exitCode: exitCode,
      stdout: stdout,
      stderr: stderr,
    );
  }

  @override
  Future<int> get exitCode async => (await result).exitCode;

  @override
  bool kill() => _process.kill(ProcessSignal.sigterm);

  static Future<String> _readOutput(Stream<List<int>> stream) async {
    const maxCharacters = 12000;
    final buffer = StringBuffer();
    await for (final chunk in stream.transform(utf8.decoder)) {
      if (buffer.length < maxCharacters) {
        final remaining = maxCharacters - buffer.length;
        buffer.write(
          chunk.length <= remaining ? chunk : chunk.substring(0, remaining),
        );
      }
    }
    return buffer.toString();
  }
}
