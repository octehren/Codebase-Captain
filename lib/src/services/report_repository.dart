import 'dart:convert';
import 'dart:io';

import '../models/app_map.dart';
import '../models/bob_models.dart';
import '../models/codebase_debrief.dart';
import '../models/final_report.dart';
import '../models/frequency_analysis.dart';
import '../models/git_story.dart';
import '../models/m_api.dart';
import '../models/naval_band.dart';
import '../models/project_metadata.dart';
import '../models/repo_overview.dart';
import '../models/tab_state.dart';
import '../models/test_tester.dart';
import 'json_file_store.dart';

abstract class ReportRepository {
  Future<ProjectMetadata> prepareRepository(String repositoryPath);
  Future<ProjectMetadata?> loadProject(String repositoryPath);
  Future<void> saveBobSetupStatus(String repositoryPath, BobSetupReport report);
  Future<BobSetupReport?> loadBobSetupStatus(String repositoryPath);
  Future<void> saveRepoOverview(
    String repositoryPath,
    RepoOverviewReport report,
  );
  Future<RepoOverviewReport?> loadRepoOverview(String repositoryPath);
  Future<void> saveAppMap(String repositoryPath, AppMapReport report);
  Future<AppMapReport?> loadAppMap(String repositoryPath);
  Future<void> saveFrequencyAnalysis(
    String repositoryPath,
    FrequencyAnalysisReport report,
  );
  Future<FrequencyAnalysisReport?> loadFrequencyAnalysis(String repositoryPath);
  Future<void> saveGitStory(String repositoryPath, GitStoryReport report);
  Future<GitStoryReport?> loadGitStory(String repositoryPath);
  Future<void> saveNavalBandReport(
    String repositoryPath,
    NavalBandReport report,
  );
  Future<NavalBandReport?> loadNavalBandReport(String repositoryPath);
  Future<void> saveMApiReport(String repositoryPath, MApiReport report);
  Future<MApiReport?> loadMApiReport(String repositoryPath);
  Future<void> saveTestTesterReport(
    String repositoryPath,
    TestTesterReport report,
  );
  Future<TestTesterReport?> loadTestTesterReport(String repositoryPath);
  Future<void> saveCodebaseDebriefReport(
    String repositoryPath,
    CodebaseDebriefReport report,
  );
  Future<CodebaseDebriefReport?> loadCodebaseDebriefReport(
    String repositoryPath,
  );
  Future<String> saveMApiOpenApiDraft(
    String repositoryPath,
    Map<String, Object?> draft,
  );
  Future<void> saveFinalReport(String repositoryPath, FinalReport report);
  Future<FinalReport?> loadFinalReport(String repositoryPath);
  Future<String> writeFinalReportMarkdown(
    String repositoryPath,
    FinalReport report, {
    bool includeHiddenContent = false,
  });
  Future<String> writeFinalReportJson(
    String repositoryPath,
    FinalReport report, {
    bool includeHiddenContent = false,
  });
  Future<void> saveTabStates(
    String repositoryPath,
    List<TabConfirmationState> states,
  );
  Future<List<TabConfirmationState>> loadTabStates(String repositoryPath);
  Future<Map<String, Object?>> loadSummaryCache(String repositoryPath);
  Future<void> saveSummaryCache(
    String repositoryPath,
    Map<String, Object?> cache,
  );
  Future<void> deleteGeneratedReports(String repositoryPath);
}

class FileReportRepository implements ReportRepository {
  FileReportRepository({JsonFileStore store = const JsonFileStore()})
    : _store = store;

  final JsonFileStore _store;
  static const List<String> _generatedFilenames = [
    'project_metadata.json',
    'bob_setup_status.json',
    'repo_overview.json',
    'app_map.json',
    'frequency_analysis.json',
    'git_story.json',
    'naval_band.json',
    'm_api.json',
    'test_tester.json',
    'codebase_debrief.json',
    'final_report.json',
    'tab_confirmation_states.json',
    'app_map_summary_cache.json',
    // Legacy names from earlier report-storage drafts.
    'tab_states.json',
    'summary_cache.json',
  ];

  Directory reportDirectory(String repositoryPath) {
    return Directory('$repositoryPath/.codebase_captain');
  }

  Directory exportDirectory(String repositoryPath) {
    return Directory('${reportDirectory(repositoryPath).path}/exports');
  }

  Directory mApiDirectory(String repositoryPath) {
    return Directory('${reportDirectory(repositoryPath).path}/m_api');
  }

  File _file(String repositoryPath, String name) {
    return File('${reportDirectory(repositoryPath).path}/$name');
  }

  @override
  Future<ProjectMetadata> prepareRepository(String repositoryPath) async {
    final directory = Directory(repositoryPath);
    if (!await directory.exists()) {
      throw FileSystemException(
        'Repository folder does not exist.',
        repositoryPath,
      );
    }
    final reports = reportDirectory(repositoryPath);
    await reports.create(recursive: true);
    final existing = await loadProject(repositoryPath);
    final now = DateTime.now();
    final metadata = ProjectMetadata(
      repositoryPath: repositoryPath,
      reportDirectory: reports.path,
      isGitRepository: await _isGitRepository(repositoryPath),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _store.writeMap(
      _file(repositoryPath, 'project_metadata.json'),
      metadata.toJson(),
    );
    return metadata;
  }

  @override
  Future<ProjectMetadata?> loadProject(String repositoryPath) async {
    final file = _file(repositoryPath, 'project_metadata.json');
    if (!await file.exists()) {
      return null;
    }
    return ProjectMetadata.fromJson(await _store.readMap(file));
  }

  @override
  Future<void> saveBobSetupStatus(
    String repositoryPath,
    BobSetupReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'bob_setup_status.json'),
      report.toJson(),
    );
  }

  @override
  Future<BobSetupReport?> loadBobSetupStatus(String repositoryPath) async {
    return _load(
      repositoryPath,
      'bob_setup_status.json',
      BobSetupReport.fromJson,
    );
  }

  @override
  Future<void> saveRepoOverview(
    String repositoryPath,
    RepoOverviewReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'repo_overview.json'),
      report.toJson(),
    );
  }

  @override
  Future<RepoOverviewReport?> loadRepoOverview(String repositoryPath) async {
    return _load(
      repositoryPath,
      'repo_overview.json',
      RepoOverviewReport.fromJson,
    );
  }

  @override
  Future<void> saveAppMap(String repositoryPath, AppMapReport report) async {
    await _store.writeMap(
      _file(repositoryPath, 'app_map.json'),
      report.toJson(),
    );
  }

  @override
  Future<AppMapReport?> loadAppMap(String repositoryPath) async {
    return _load(repositoryPath, 'app_map.json', AppMapReport.fromJson);
  }

  @override
  Future<void> saveFrequencyAnalysis(
    String repositoryPath,
    FrequencyAnalysisReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'frequency_analysis.json'),
      report.toJson(),
    );
  }

  @override
  Future<FrequencyAnalysisReport?> loadFrequencyAnalysis(
    String repositoryPath,
  ) async {
    return _load(
      repositoryPath,
      'frequency_analysis.json',
      FrequencyAnalysisReport.fromJson,
    );
  }

  @override
  Future<void> saveGitStory(
    String repositoryPath,
    GitStoryReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'git_story.json'),
      report.toJson(),
    );
  }

  @override
  Future<GitStoryReport?> loadGitStory(String repositoryPath) async {
    return _load(repositoryPath, 'git_story.json', GitStoryReport.fromJson);
  }

  @override
  Future<void> saveNavalBandReport(
    String repositoryPath,
    NavalBandReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'naval_band.json'),
      report.toJson(),
    );
  }

  @override
  Future<NavalBandReport?> loadNavalBandReport(String repositoryPath) async {
    return _load(repositoryPath, 'naval_band.json', NavalBandReport.fromJson);
  }

  @override
  Future<void> saveMApiReport(String repositoryPath, MApiReport report) async {
    await _store.writeMap(_file(repositoryPath, 'm_api.json'), report.toJson());
  }

  @override
  Future<MApiReport?> loadMApiReport(String repositoryPath) async {
    return _load(repositoryPath, 'm_api.json', MApiReport.fromJson);
  }

  @override
  Future<void> saveTestTesterReport(
    String repositoryPath,
    TestTesterReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'test_tester.json'),
      report.toJson(),
    );
  }

  @override
  Future<TestTesterReport?> loadTestTesterReport(String repositoryPath) async {
    return _load(repositoryPath, 'test_tester.json', TestTesterReport.fromJson);
  }

  @override
  Future<void> saveCodebaseDebriefReport(
    String repositoryPath,
    CodebaseDebriefReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'codebase_debrief.json'),
      report.toJson(),
    );
  }

  @override
  Future<CodebaseDebriefReport?> loadCodebaseDebriefReport(
    String repositoryPath,
  ) async {
    return _load(
      repositoryPath,
      'codebase_debrief.json',
      CodebaseDebriefReport.fromJson,
    );
  }

  @override
  Future<String> saveMApiOpenApiDraft(
    String repositoryPath,
    Map<String, Object?> draft,
  ) async {
    final directory = mApiDirectory(repositoryPath);
    await directory.create(recursive: true);
    final file = File('${directory.path}/openapi_draft.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(draft));
    return file.path;
  }

  @override
  Future<void> saveFinalReport(
    String repositoryPath,
    FinalReport report,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'final_report.json'),
      report.toJson(),
    );
  }

  @override
  Future<FinalReport?> loadFinalReport(String repositoryPath) async {
    return _load(repositoryPath, 'final_report.json', FinalReport.fromJson);
  }

  @override
  Future<String> writeFinalReportMarkdown(
    String repositoryPath,
    FinalReport report, {
    bool includeHiddenContent = false,
  }) async {
    final directory = exportDirectory(repositoryPath);
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}/final_report_v${report.metadata.version}_${_timestamp()}.md',
    );
    await file.writeAsString(
      _finalReportMarkdown(report, includeHiddenContent: includeHiddenContent),
    );
    return file.path;
  }

  @override
  Future<String> writeFinalReportJson(
    String repositoryPath,
    FinalReport report, {
    bool includeHiddenContent = false,
  }) async {
    final directory = exportDirectory(repositoryPath);
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}/final_report_v${report.metadata.version}_${_timestamp()}.json',
    );
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        ...report.toJson(),
        'exportOptions': {'includeHiddenContent': includeHiddenContent},
      }),
    );
    return file.path;
  }

  @override
  Future<void> saveTabStates(
    String repositoryPath,
    List<TabConfirmationState> states,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'tab_confirmation_states.json'),
      {'states': states.map((state) => state.toJson()).toList()},
    );
  }

  @override
  Future<List<TabConfirmationState>> loadTabStates(
    String repositoryPath,
  ) async {
    final file = _file(repositoryPath, 'tab_confirmation_states.json');
    if (!await file.exists()) {
      return const [];
    }
    final json = await _store.readMap(file);
    final rawStates = json['states'];
    if (rawStates is! List) {
      return const [];
    }
    return rawStates
        .whereType<Map<String, Object?>>()
        .map(TabConfirmationState.fromJson)
        .toList(growable: false);
  }

  @override
  Future<Map<String, Object?>> loadSummaryCache(String repositoryPath) async {
    return _store.readMap(_file(repositoryPath, 'app_map_summary_cache.json'));
  }

  @override
  Future<void> saveSummaryCache(
    String repositoryPath,
    Map<String, Object?> cache,
  ) async {
    await _store.writeMap(
      _file(repositoryPath, 'app_map_summary_cache.json'),
      cache,
    );
  }

  @override
  Future<void> deleteGeneratedReports(String repositoryPath) async {
    if (repositoryPath.trim().isEmpty) {
      throw const FileSystemException('Repository folder does not exist.');
    }
    final reports = reportDirectory(repositoryPath);
    if (!_isGeneratedReportDirectory(reports)) {
      throw FileSystemException(
        'Refusing to delete a non-generated report directory.',
        reports.path,
      );
    }
    if (!await reports.exists()) {
      return;
    }
    for (final filename in _generatedFilenames) {
      final file = File('${reports.path}/$filename');
      if (await file.exists()) {
        await file.delete();
      }
    }
    final mApiReports = Directory('${reports.path}/m_api');
    if (await mApiReports.exists()) {
      await mApiReports.delete(recursive: true);
    }
    final remaining = await reports.list(followLinks: false).isEmpty;
    if (remaining) {
      await reports.delete();
    }
  }

  Future<T?> _load<T>(
    String repositoryPath,
    String filename,
    T Function(Map<String, Object?> json) fromJson,
  ) async {
    final file = _file(repositoryPath, filename);
    if (!await file.exists()) {
      return null;
    }
    return fromJson(await _store.readMap(file));
  }

  Future<bool> _isGitRepository(String repositoryPath) async {
    if (await Directory('$repositoryPath/.git').exists()) {
      return true;
    }
    try {
      final result = await Process.run('git', [
        '-C',
        repositoryPath,
        'rev-parse',
        '--is-inside-work-tree',
      ]).timeout(const Duration(seconds: 5));
      return result.exitCode == 0 && result.stdout.toString().trim() == 'true';
    } on Object {
      return false;
    }
  }

  bool _isGeneratedReportDirectory(Directory directory) {
    final segments = directory.path
        .split(RegExp(r'[/\\]'))
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return segments.isNotEmpty && segments.last == '.codebase_captain';
  }

  String _timestamp() {
    return DateTime.now()
        .toIso8601String()
        .replaceAll(':', '')
        .replaceAll('.', '');
  }

  String _finalReportMarkdown(
    FinalReport report, {
    required bool includeHiddenContent,
  }) {
    final buffer = StringBuffer()
      ..writeln('# Codebase Captain Final Report')
      ..writeln()
      ..writeln('- Version: ${report.metadata.version}')
      ..writeln('- Source: ${report.metadata.source.key}');
    if (report.metadata.generatedAt != null) {
      buffer.writeln(
        '- Generated: ${report.metadata.generatedAt!.toIso8601String()}',
      );
    }
    if (report.metadata.confirmedAt != null) {
      buffer.writeln(
        '- Confirmed: ${report.metadata.confirmedAt!.toIso8601String()}',
      );
    }
    if (report.metadata.refinedAt != null) {
      buffer.writeln(
        '- Last refined: ${report.metadata.refinedAt!.toIso8601String()}',
      );
    }
    buffer
      ..writeln()
      ..writeln('## Selected Tabs')
      ..writeln();
    for (final tabId in report.selectedTabIds) {
      final state = report.tabStates
          .where((candidate) => candidate.tabId == tabId)
          .firstOrNull;
      buffer.writeln(
        '- $tabId: ${state?.status.key ?? 'unknown'}${state?.skipped == true ? ' (skipped)' : ''}',
      );
    }

    final hiddenEntries = report.hiddenItemCounts.entries
        .where((entry) => entry.value > 0)
        .toList(growable: false);
    if (hiddenEntries.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('## Hidden Items')
        ..writeln();
      for (final entry in hiddenEntries) {
        buffer.writeln('- ${entry.key}: ${entry.value} hidden');
      }
      if (!includeHiddenContent) {
        buffer.writeln('- Hidden content was excluded from this export.');
      }
    }

    buffer
      ..writeln()
      ..writeln('## User Edits')
      ..writeln()
      ..writeln(report.userEdits.trim().isEmpty ? '_None._' : report.userEdits)
      ..writeln()
      ..writeln('## Uncertainty Notes')
      ..writeln();
    if (report.uncertaintyNotes.isEmpty) {
      buffer.writeln('- None recorded.');
    } else {
      for (final note in report.uncertaintyNotes) {
        buffer.writeln('- $note');
      }
    }

    buffer
      ..writeln()
      ..writeln('## Refinements')
      ..writeln();
    if (report.refinements.isEmpty) {
      buffer.writeln('_No refinement passes have been stored._');
    } else {
      for (final pass in report.refinements) {
        buffer
          ..writeln('### Version ${pass.version}')
          ..writeln()
          ..writeln('- Refined: ${pass.refinedAt.toIso8601String()}')
          ..writeln('- Input fingerprint: ${pass.inputFingerprint}')
          ..writeln();
        for (final insight in pass.improvedInsights) {
          buffer.writeln('- $insight');
        }
        if (pass.uncertaintyNotes.isNotEmpty) {
          buffer
            ..writeln()
            ..writeln('Uncertainty:');
          for (final note in pass.uncertaintyNotes) {
            buffer.writeln('- $note');
          }
        }
        buffer.writeln();
      }
    }

    buffer
      ..writeln()
      ..writeln('## Report Snapshots')
      ..writeln()
      ..writeln('```json')
      ..writeln(
        const JsonEncoder.withIndent('  ').convert(report.reportSnapshots),
      )
      ..writeln('```');
    return buffer.toString();
  }
}
