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
  Future<int> get exitCode;
  bool kill();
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
    unawaited(process.stdout.transform(utf8.decoder).drain<void>());
    unawaited(process.stderr.transform(utf8.decoder).drain<void>());
    return _ProcessNavalBandRuntimeSession(process);
  }
}

class _ProcessNavalBandRuntimeSession implements NavalBandRuntimeSession {
  const _ProcessNavalBandRuntimeSession(this._process);

  final Process _process;

  @override
  Future<int> get exitCode => _process.exitCode;

  @override
  bool kill() => _process.kill(ProcessSignal.sigterm);
}
