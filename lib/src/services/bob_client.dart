import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/bob_message.dart';
import '../models/bob_models.dart';
import 'bob_setup_store.dart';

abstract class BobClient {
  Future<BobResult> runPrompt(BobPromptRequest request);
  Future<BobHealthStatus> checkHealth();
  Stream<BobMessage> get messages;
}

class RealBobClient implements BobClient {
  RealBobClient({
    required BobSetupStore setupStore,
    String bobExecutable = 'bob',
    Directory? workspaceDirectory,
  }) : _setupStore = setupStore,
       _bobExecutable = bobExecutable,
       _workspaceDirectory = (workspaceDirectory ?? Directory.current).absolute;

  final BobSetupStore _setupStore;
  final String _bobExecutable;
  final Directory _workspaceDirectory;
  final StreamController<BobMessage> _messages =
      StreamController<BobMessage>.broadcast(sync: true);
  static final RegExp _semverPattern = RegExp(r'\d+\.\d+\.\d+');
  static int _requestCounter = 0;

  @override
  Stream<BobMessage> get messages => _messages.stream;

  @override
  Future<BobHealthStatus> checkHealth() async {
    final apiKey = await _setupStore.readApiKey();
    final installed = await _isCommandAvailable(_bobExecutable);
    if (!installed) {
      return BobHealthStatus(
        isInstalled: false,
        isConfigured: apiKey != null,
        message:
            'Bob Shell was not found on PATH. Install IBM Bob and ensure the bob command is available.',
      );
    }

    final versionOutput = await _readVersionOutput();
    final version = _semverPattern.firstMatch(versionOutput)?.group(0);
    if (apiKey == null) {
      return BobHealthStatus(
        isInstalled: true,
        isConfigured: false,
        version: version,
        versionOutput: versionOutput,
        message:
            'Bob is installed, but no API key is saved for non-interactive use.',
      );
    }

    final smoke = await runPrompt(
      const BobPromptRequest(
        prompt: 'Return only this strict JSON: {"ok":true}',
        label: 'Bob health check',
        expectJson: true,
        timeout: Duration(seconds: 20),
        notify: false,
      ),
    );

    return BobHealthStatus(
      isInstalled: true,
      isConfigured: true,
      version: version,
      versionOutput: versionOutput,
      smokeTestPassed: smoke.success && smoke.json?['ok'] == true,
      message: smoke.success
          ? 'Bob is available for non-interactive analysis.'
          : smoke.errorMessage ??
                'Bob is installed, but the non-interactive smoke test did not return valid JSON.',
    );
  }

  @override
  Future<BobResult> runPrompt(BobPromptRequest request) async {
    final requestId = ++_requestCounter;
    final apiKey = await _setupStore.readApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      _debugBob(requestId, 'Request blocked before sending: missing API key.');
      return _completeRequest(
        requestId,
        request,
        const BobResult(
          success: false,
          errorMessage:
              'An IBM Bob API key is required before running analysis.',
        ),
      );
    }

    try {
      final includedDirectory = await _includedRepositoryDirectory(request);
      final args = <String>[
        '--auth-method',
        'api-key',
        '--hide-intermediary-output',
        if (request.mode != null) ...['--chat-mode', request.mode!],
        if (includedDirectory != null) ...[
          '--include-directories',
          includedDirectory,
        ],
        '--prompt',
        request.prompt,
      ];

      _debugBob(requestId, 'Sending Bob request.');
      _debugBob(
        requestId,
        'Repository path: ${request.repositoryPath ?? '(none)'}',
      );
      _debugBob(
        requestId,
        'Included directory: ${includedDirectory ?? '(none)'}',
      );
      _debugBob(requestId, 'Expect JSON: ${request.expectJson}');
      _debugBob(requestId, 'Timeout: ${request.timeout.inSeconds}s');
      _debugBob(requestId, 'Prompt characters: ${request.prompt.length}');
      _debugBobText(requestId, 'Prompt', request.prompt);
      _debugBob(
        requestId,
        'Command: $_bobExecutable ${_sanitizedArgsForLog(args).join(' ')}',
      );

      final result = await _runProcess(
        _bobExecutable,
        args,
        timeout: request.timeout,
        environment: {'BOBSHELL_API_KEY': apiKey},
        workingDirectory: includedDirectory ?? _workspaceDirectory.path,
      );

      _debugBob(requestId, 'Received Bob process result.');
      _debugBob(requestId, 'Exit code: ${result.exitCode}');
      _debugBob(requestId, 'Timed out: ${result.timedOut}');
      _debugBob(requestId, 'Stdout characters: ${result.stdout.length}');
      _debugBob(requestId, 'Stderr characters: ${result.stderr.length}');
      _debugBobText(requestId, 'Stdout', result.stdout);
      _debugBobText(requestId, 'Stderr', result.stderr);

      if (result.timedOut) {
        _debugBob(requestId, 'Returning timeout failure.');
        return _completeRequest(
          requestId,
          request,
          const BobResult(
            success: false,
            errorMessage:
                'Bob analysis timed out. Try a narrower prompt or inspect cached reports.',
          ),
        );
      }

      final combinedOutput = result.combinedOutput.trim();
      _debugBob(
        requestId,
        'Combined output characters: ${combinedOutput.length}',
      );
      _debugBobText(requestId, 'Combined output', combinedOutput);
      if (result.exitCode != 0) {
        _debugBob(requestId, 'Returning non-zero exit failure.');
        return _completeRequest(
          requestId,
          request,
          BobResult(
            success: false,
            output: combinedOutput,
            errorMessage:
                'Bob could not complete the request. Check the API key, local Bob setup, and repository access.',
          ),
        );
      }

      if (!request.expectJson) {
        _debugBob(requestId, 'Returning non-JSON success.');
        return _completeRequest(
          requestId,
          request,
          BobResult(success: true, output: combinedOutput),
        );
      }

      try {
        final jsonText = _extractJsonObject(combinedOutput);
        _debugBob(requestId, 'Extracted JSON characters: ${jsonText.length}');
        _debugBobText(requestId, 'Extracted JSON', jsonText);
        final decoded = jsonDecode(jsonText);
        if (decoded is Map<String, Object?>) {
          final errorMessage = _jsonErrorMessage(decoded);
          if (errorMessage != null) {
            _debugBob(requestId, 'Returning JSON error response failure.');
            return _completeRequest(
              requestId,
              request,
              BobResult(
                success: false,
                output: combinedOutput,
                errorMessage: errorMessage,
              ),
            );
          }
          _debugBob(requestId, 'Returning JSON object success.');
          return _completeRequest(
            requestId,
            request,
            BobResult(success: true, output: combinedOutput, json: decoded),
          );
        }
        if (decoded is Map) {
          final coerced = <String, Object?>{
            for (final entry in decoded.entries)
              entry.key.toString(): entry.value,
          };
          final errorMessage = _jsonErrorMessage(coerced);
          if (errorMessage != null) {
            _debugBob(requestId, 'Returning JSON error response failure.');
            return _completeRequest(
              requestId,
              request,
              BobResult(
                success: false,
                output: combinedOutput,
                errorMessage: errorMessage,
              ),
            );
          }
          _debugBob(
            requestId,
            'Returning JSON map success after key coercion.',
          );
          return _completeRequest(
            requestId,
            request,
            BobResult(success: true, output: combinedOutput, json: coerced),
          );
        }
        _debugBob(
          requestId,
          'Returning failure: decoded JSON was not an object.',
        );
        return _completeRequest(
          requestId,
          request,
          const BobResult(
            success: false,
            errorMessage: 'Bob returned JSON, but it was not an object.',
          ),
        );
      } on FormatException {
        _debugBob(
          requestId,
          'Returning failure: no valid strict JSON object found.',
        );
        return _completeRequest(
          requestId,
          request,
          BobResult(
            success: false,
            output: combinedOutput,
            errorMessage:
                'Bob returned a response that was not valid strict JSON. Re-run the analysis or inspect the raw report state.',
          ),
        );
      }
    } on FileSystemException catch (error) {
      _debugBob(
        requestId,
        'Returning failure: could not access repository directory.',
      );
      return _completeRequest(
        requestId,
        request,
        BobResult(
          success: false,
          output: error.toString(),
          errorMessage:
              'Bob could not access the selected repository directory.',
        ),
      );
    }
  }

  BobResult _completeRequest(
    int requestId,
    BobPromptRequest request,
    BobResult result,
  ) {
    if (!request.notify) {
      return result;
    }
    _messages.add(
      BobMessage(
        id: requestId.toString(),
        title:
            '${request.label ?? 'Bob request'} ${result.success ? 'completed' : 'failed'}',
        body: result.success
            ? _successMessage(request, result)
            : result.errorMessage ?? 'Bob returned an error.',
        severity: result.success
            ? BobMessageSeverity.info
            : BobMessageSeverity.error,
        receivedAt: DateTime.now(),
        repositoryPath: request.repositoryPath,
        outputExcerpt: _excerpt(result.output),
      ),
    );
    return result;
  }

  String _successMessage(BobPromptRequest request, BobResult result) {
    if (result.json != null) {
      return 'Bob returned JSON for ${request.label ?? 'the request'}.';
    }
    if (result.output.trim().isNotEmpty) {
      return 'Bob returned text for ${request.label ?? 'the request'}.';
    }
    return 'Bob replied successfully with an empty response.';
  }

  String _excerpt(String value, {int maxCharacters = 2000}) {
    final trimmed = value.trim();
    if (trimmed.length <= maxCharacters) {
      return trimmed;
    }
    return '${trimmed.substring(0, maxCharacters)}\n... truncated ${trimmed.length - maxCharacters} chars ...';
  }

  Future<bool> _isCommandAvailable(String command) async {
    if (command.contains('/') || command.contains(r'\')) {
      final type = await FileSystemEntity.type(command, followLinks: true);
      return type == FileSystemEntityType.file;
    }
    final result = await _runProcess('which', [
      command,
    ], timeout: const Duration(seconds: 5));
    return result.exitCode == 0;
  }

  Future<String> _readVersionOutput() async {
    final version = await _runProcess(_bobExecutable, [
      '--version',
    ], timeout: const Duration(seconds: 8));
    final versionOutput = version.combinedOutput.trim();
    if (_semverPattern.hasMatch(versionOutput)) {
      return versionOutput;
    }
    final shortVersion = await _runProcess(_bobExecutable, [
      '-v',
    ], timeout: const Duration(seconds: 8));
    final shortOutput = shortVersion.combinedOutput.trim();
    return shortOutput.isNotEmpty ? shortOutput : versionOutput;
  }

  Future<String?> _includedRepositoryDirectory(BobPromptRequest request) async {
    final repositoryPath = request.repositoryPath;
    if (repositoryPath == null) {
      return null;
    }
    final target = Directory(repositoryPath).absolute;
    if (!await target.exists()) {
      throw FileSystemException(
        'Repository folder does not exist.',
        target.path,
      );
    }
    return target.path;
  }

  static String _extractJsonObject(String output) {
    final trimmed = output.trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      return trimmed;
    }
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return trimmed.substring(start, end + 1);
    }
    throw const FormatException('No JSON object found');
  }

  static String? _jsonErrorMessage(Map<String, Object?> json) {
    if (!json.containsKey('error')) {
      return null;
    }
    final error = json['error'];
    if (error is String && error.trim().isNotEmpty) {
      return 'Bob returned an error response: ${error.trim()}';
    }
    return 'Bob returned an error response.';
  }

  static List<String> _sanitizedArgsForLog(List<String> args) {
    return [
      for (var index = 0; index < args.length; index++)
        if (index == args.length - 1)
          '<prompt:${args[index].length} chars>'
        else
          args[index],
    ];
  }

  static void _debugBob(int requestId, String message) {
    if (!kDebugMode) {
      return;
    }
    debugPrint('[Bob][$requestId] $message');
  }

  static void _debugBobText(
    int requestId,
    String label,
    String text, {
    int maxCharacters = 12000,
  }) {
    if (!kDebugMode) {
      return;
    }
    if (text.isEmpty) {
      debugPrint('[Bob][$requestId] $label: (empty)');
      return;
    }
    final truncated = text.length > maxCharacters
        ? '${text.substring(0, maxCharacters)}\n... truncated ${text.length - maxCharacters} chars ...'
        : text;
    debugPrint('[Bob][$requestId] $label start');
    debugPrint(truncated);
    debugPrint('[Bob][$requestId] $label end');
  }

  static Future<_ProcessResult> _runProcess(
    String executable,
    List<String> args, {
    required Duration timeout,
    Map<String, String>? environment,
    String? workingDirectory,
  }) async {
    Process? process;
    try {
      process = await Process.start(
        executable,
        args,
        environment: environment,
        includeParentEnvironment: true,
        workingDirectory: workingDirectory,
        runInShell: false,
      );
      final stdoutFuture = process.stdout.transform(utf8.decoder).join();
      final stderrFuture = process.stderr.transform(utf8.decoder).join();
      final exitFuture = process.exitCode;
      final exitCode = await exitFuture.timeout(timeout);
      final stdout = await stdoutFuture;
      final stderr = await stderrFuture;
      return _ProcessResult(exitCode: exitCode, stdout: stdout, stderr: stderr);
    } on TimeoutException {
      process?.kill(ProcessSignal.sigterm);
      return const _ProcessResult(exitCode: -1, timedOut: true);
    } on ProcessException catch (error) {
      return _ProcessResult(exitCode: -1, stderr: error.message);
    }
  }
}

class FakeBobClient implements BobClient {
  FakeBobClient({
    this.healthStatus = const BobHealthStatus(
      isInstalled: true,
      isConfigured: true,
      version: '1.0.0',
      smokeTestPassed: true,
      message: 'Fake Bob is ready.',
    ),
    Map<String, Object?>? overviewJson,
  }) : _overviewJson = overviewJson;

  final BobHealthStatus healthStatus;
  final Map<String, Object?>? _overviewJson;
  final StreamController<BobMessage> _messages =
      StreamController<BobMessage>.broadcast(sync: true);
  final List<BobPromptRequest> requests = [];

  @override
  Stream<BobMessage> get messages => _messages.stream;

  @override
  Future<BobHealthStatus> checkHealth() async => healthStatus;

  @override
  Future<BobResult> runPrompt(BobPromptRequest request) async {
    requests.add(request);
    late final BobResult result;
    if (request.expectJson) {
      final prompt = request.prompt.toLowerCase();
      if (prompt.contains('refine the confirmed codebase captain report')) {
        result = const BobResult(
          success: true,
          json: {
            'improvedInsights': <String>[
              'The confirmed report can be tightened around the locally verified analysis outputs.',
            ],
            'preservedConfirmedContent': <String>[
              'User-confirmed overview content remains authoritative.',
            ],
            'uncertaintyNotes': <String>[
              'Fake Bob cannot inspect beyond the deterministic fixture input.',
            ],
          },
        );
        _emit(request, result);
        return result;
      }
      if (prompt.contains('classify only the routes')) {
        result = const BobResult(
          success: true,
          json: {
            'routes': <Map<String, Object?>>[],
            'uncertaintyNotes': <String>[
              'Fake Bob leaves local route classifications unchanged.',
            ],
          },
        );
        _emit(request, result);
        return result;
      }
      if (prompt.contains('grade the test codebase only')) {
        result = const BobResult(
          success: true,
          json: {
            'grade': 'B',
            'coveragePercent': 72.0,
            'coverageIsMeasured': false,
            'summary':
                'Fake Bob reviewed the detected test files without judging implementation quality.',
            'strengths': <String>['Test files are detected.'],
            'weaknesses': <String>[
              'Coverage should be verified with a real report.',
            ],
            'flakyTestRisks': <String>[],
            'sideEffectRisks': <String>[],
            'mockQualityFindings': <String>[],
            'missingCoverageAreas': <String>[],
            'uncertaintyNotes': <String>['Fake Bob cannot execute tests.'],
          },
        );
        _emit(request, result);
        return result;
      }
      if (prompt.contains(
        'summarize and prioritize implementation-code risks',
      )) {
        result = const BobResult(
          success: true,
          json: {
            'grade': 'B',
            'summary':
                'Fake Bob prioritized the local implementation findings.',
            'criticalFindings': <String>[],
            'importantFindings': <String>[],
            'minorFindings': <String>[],
            'refactorOpportunities': <String>[],
            'redundancyFindings': <String>[],
            'twelveFactorFindings': <String>[],
            'uncertaintyNotes': <String>[
              'Fake Bob uses deterministic fixture output.',
            ],
          },
        );
        _emit(request, result);
        return result;
      }
      if (prompt.contains('briefsummary') ||
          prompt.contains('filesystem item')) {
        result = const BobResult(
          success: true,
          json: {
            'briefSummary': 'A concise generated summary.',
            'broadSummary':
                'A longer generated summary suitable for inspection.',
            'uncertaintyNotes': <String>[],
          },
        );
        _emit(request, result);
        return result;
      }
      result = BobResult(
        success: true,
        json:
            _overviewJson ??
            const {
              'classificationLabel': 'Flutter desktop app',
              'overview':
                  'This repository contains a local-first Flutter desktop application.',
              'mainFeatures': <String>[
                'It provides a desktop shell for codebase inspection.',
              ],
              'mainRequirements': <String>[
                'It requires Flutter and a local IBM Bob CLI for analysis.',
              ],
              'uncertaintyNotes': <String>[],
            },
      );
      _emit(request, result);
      return result;
    }
    result = const BobResult(success: true, output: 'Fake Bob response.');
    _emit(request, result);
    return result;
  }

  void _emit(BobPromptRequest request, BobResult result) {
    if (!request.notify) {
      return;
    }
    _messages.add(
      BobMessage(
        id: requests.length.toString(),
        title:
            '${request.label ?? 'Bob request'} ${result.success ? 'completed' : 'failed'}',
        body: result.success
            ? 'Bob returned a fake response for ${request.label ?? 'the request'}.'
            : result.errorMessage ?? 'Bob returned an error.',
        severity: result.success
            ? BobMessageSeverity.info
            : BobMessageSeverity.error,
        receivedAt: DateTime.now(),
        repositoryPath: request.repositoryPath,
        outputExcerpt: result.output,
      ),
    );
  }
}

class _ProcessResult {
  const _ProcessResult({
    required this.exitCode,
    this.stdout = '',
    this.stderr = '',
    this.timedOut = false,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
  final bool timedOut;

  String get combinedOutput {
    return [
      if (stdout.trim().isNotEmpty) stdout.trim(),
      if (stderr.trim().isNotEmpty) stderr.trim(),
    ].join('\n');
  }
}
