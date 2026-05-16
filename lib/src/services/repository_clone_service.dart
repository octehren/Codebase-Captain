import 'dart:async';
import 'dart:io';

abstract class RepositoryCloneService {
  Future<RepositoryCloneResult> cloneRepository({
    required String repositoryUri,
    required String parentDirectoryPath,
  });
}

class RepositoryCloneResult {
  const RepositoryCloneResult({
    required this.repositoryPath,
    required this.reusedExistingClone,
  });

  final String repositoryPath;
  final bool reusedExistingClone;
}

class RepositoryCloneException implements Exception {
  const RepositoryCloneException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GitRepositoryCloneService implements RepositoryCloneService {
  const GitRepositoryCloneService({this.gitExecutable = 'git'});

  final String gitExecutable;

  static const String defaultParentDirectory =
      '~/Documents/codebase_captain_cloned_repos/';

  static String expandHomePath(String path) {
    final trimmed = path.trim();
    if (trimmed == '~' || trimmed.startsWith('~/')) {
      final home = Platform.environment['HOME'];
      if (home != null && home.trim().isNotEmpty) {
        return trimmed == '~' ? home : '$home/${trimmed.substring(2)}';
      }
    }
    return trimmed;
  }

  static String cloneDirectoryNameForUri(String repositoryUri) {
    final withoutQuery = repositoryUri
        .trim()
        .split(RegExp(r'[?#]'))
        .first
        .replaceAll(RegExp(r'[/\\]+$'), '');
    final segments = withoutQuery
        .split(RegExp(r'[/\\:]'))
        .where((segment) => segment.trim().isNotEmpty)
        .toList(growable: false);
    var candidate = segments.isEmpty ? 'repository' : segments.last.trim();
    if (candidate.endsWith('.git')) {
      candidate = candidate.substring(0, candidate.length - 4);
    }
    candidate = candidate
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-')
        .replaceAll(RegExp(r'^\.+'), '')
        .replaceAll(RegExp(r'-+'), '-');
    return candidate.isEmpty ? 'repository' : candidate;
  }

  @override
  Future<RepositoryCloneResult> cloneRepository({
    required String repositoryUri,
    required String parentDirectoryPath,
  }) async {
    final uri = repositoryUri.trim();
    if (uri.isEmpty) {
      throw const RepositoryCloneException('Enter an external repository URI.');
    }
    final parentPath = expandHomePath(parentDirectoryPath);
    if (parentPath.isEmpty) {
      throw const RepositoryCloneException(
        'Choose a clone destination folder.',
      );
    }

    final parentDirectory = Directory(parentPath);
    await parentDirectory.create(recursive: true);
    final targetDirectory = await _resolveTargetDirectory(
      parentDirectory.path,
      cloneDirectoryNameForUri(uri),
      uri,
    );

    if (await _isGitCloneOf(targetDirectory.path, uri)) {
      return RepositoryCloneResult(
        repositoryPath: targetDirectory.path,
        reusedExistingClone: true,
      );
    }

    final result = await _runGit(['clone', uri, targetDirectory.path]);
    if (result.exitCode != 0) {
      final details = _processDetails(result);
      throw RepositoryCloneException('Git clone failed.$details');
    }
    return RepositoryCloneResult(
      repositoryPath: targetDirectory.path,
      reusedExistingClone: false,
    );
  }

  Future<Directory> _resolveTargetDirectory(
    String parentPath,
    String baseName,
    String repositoryUri,
  ) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      final name = attempt == 0 ? baseName : '$baseName-$attempt';
      final directory = Directory(_childPath(parentPath, name));
      final type = await FileSystemEntity.type(directory.path);
      if (type == FileSystemEntityType.notFound) {
        return directory;
      }
      if (type == FileSystemEntityType.directory &&
          await _isGitCloneOf(directory.path, repositoryUri)) {
        return directory;
      }
    }
    throw RepositoryCloneException(
      'Could not find an available folder name under $parentPath.',
    );
  }

  Future<bool> _isGitCloneOf(String directoryPath, String repositoryUri) async {
    if (!await Directory(_childPath(directoryPath, '.git')).exists()) {
      return false;
    }
    try {
      final result = await _runGit([
        '-C',
        directoryPath,
        'remote',
        'get-url',
        'origin',
      ], timeout: const Duration(seconds: 20));
      if (result.exitCode != 0) {
        return false;
      }
      return _normalizeRemoteUrl(result.stdout.toString()) ==
          _normalizeRemoteUrl(repositoryUri);
    } on RepositoryCloneException {
      return false;
    }
  }

  Future<ProcessResult> _runGit(
    List<String> args, {
    Duration timeout = const Duration(minutes: 10),
  }) async {
    try {
      return await Process.run(gitExecutable, args).timeout(timeout);
    } on TimeoutException {
      throw RepositoryCloneException(
        'Git command timed out while cloning the repository.',
      );
    } on ProcessException catch (error) {
      throw RepositoryCloneException(
        'Git command failed to start: ${error.message}',
      );
    }
  }

  String _processDetails(ProcessResult result) {
    final stderr = result.stderr.toString().trim();
    final stdout = result.stdout.toString().trim();
    final output = stderr.isNotEmpty ? stderr : stdout;
    return output.isEmpty ? '' : ' $output';
  }

  String _normalizeRemoteUrl(String value) {
    var normalized = expandHomePath(value).trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.endsWith('.git')) {
      normalized = normalized.substring(0, normalized.length - 4);
    }
    return normalized;
  }

  String _childPath(String parentPath, String childName) {
    if (parentPath.endsWith(Platform.pathSeparator)) {
      return '$parentPath$childName';
    }
    return '$parentPath${Platform.pathSeparator}$childName';
  }
}
