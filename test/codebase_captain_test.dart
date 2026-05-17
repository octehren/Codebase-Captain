import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codebasecaptain/src/models/app_language.dart';
import 'package:codebasecaptain/src/models/app_theme.dart';
import 'package:codebasecaptain/src/models/bob_message.dart';
import 'package:codebasecaptain/src/models/bob_models.dart';
import 'package:codebasecaptain/src/models/frequency_analysis.dart';
import 'package:codebasecaptain/src/models/m_api.dart';
import 'package:codebasecaptain/src/models/naval_band.dart';
import 'package:codebasecaptain/src/models/repo_overview.dart';
import 'package:codebasecaptain/src/models/report_metadata.dart';
import 'package:codebasecaptain/src/models/tab_state.dart';
import 'package:codebasecaptain/src/services/app_controller.dart';
import 'package:codebasecaptain/src/services/app_settings_store.dart';
import 'package:codebasecaptain/src/services/bob_client.dart';
import 'package:codebasecaptain/src/services/bob_setup_store.dart';
import 'package:codebasecaptain/src/services/folder_picker_service.dart';
import 'package:codebasecaptain/src/services/local_analysis_service.dart';
import 'package:codebasecaptain/src/services/naval_band_runtime_service.dart';
import 'package:codebasecaptain/src/services/report_repository.dart';
import 'package:codebasecaptain/src/services/repository_clone_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('theme selection persists selected theme', () async {
    final temp = await Directory.systemTemp.createTemp('captain_theme_test_');
    addTearDown(() => temp.delete(recursive: true));
    final controller = await _controller(temp, saveApiKey: false);

    await controller.setTheme(AppTheme.ubuntuDark);

    expect(controller.selectedTheme, AppTheme.ubuntuDark);
    final persisted = await FileAppSettingsStore(
      baseDirectory: Directory('${temp.path}/settings'),
    ).loadTheme();
    expect(persisted, AppTheme.ubuntuDark);
  });

  test('language selection persists selected language', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_language_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final controller = await _controller(temp, saveApiKey: false);

    await controller.setLanguage(AppLanguage.spanish);

    expect(controller.selectedLanguage, AppLanguage.spanish);
    final persisted = await FileAppSettingsStore(
      baseDirectory: Directory('${temp.path}/settings'),
    ).loadLanguage();
    expect(persisted, AppLanguage.spanish);
  });

  test('FakeBobClient returns deterministic strict JSON responses', () async {
    final bob = FakeBobClient();
    final result = await bob.runPrompt(
      const BobPromptRequest(prompt: 'overview', expectJson: true),
    );

    expect(result.success, isTrue);
    expect(result.json?['classificationLabel'], 'Flutter desktop app');
    expect(bob.requests.single.expectJson, isTrue);
  });

  test(
    'RealBobClient declares repository scope and prompt with Bob options',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_bob_args_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final workspace = Directory('${temp.path}/captain_workspace')
        ..createSync();
      final repo = Directory('${temp.path}/repo')..createSync();
      final setupStore = FileBobSetupStore(
        baseDirectory: Directory('${temp.path}/setup'),
      );
      await setupStore.writeApiKey('test-api-key');
      final logFile = File('${temp.path}/bob_include.log');
      const promptText = 'Return strict JSON only: {"ok":true}';
      final bobExecutable = await _fakeBobExecutable(temp, '''
#!/bin/sh
include=""
chat_mode=""
prompt=""
unknown_option=""
while [ "\$#" -gt 0 ]; do
  case "\$1" in
    --auth-method)
      shift
      ;;
    --hide-intermediary-output)
      ;;
    --include-directories)
      shift
      include="\$1"
      ;;
    --chat-mode)
      shift
      chat_mode="\$1"
      ;;
    --prompt)
      shift
      prompt="\$1"
      ;;
    --*)
      unknown_option="\$1"
      ;;
  esac
  shift
done
{
  printf 'include=%s\\n' "\$include"
  printf 'chat_mode=%s\\n' "\$chat_mode"
  printf 'prompt=%s\\n' "\$prompt"
  printf 'unknown_option=%s\\n' "\$unknown_option"
} > ${_shQuote(logFile.path)}
if [ -z "\$include" ] || [ ! -d "\$include" ] || [ -L "\$include" ]; then
  printf '{"error":"include directory was not a direct directory"}\\n'
  exit 0
fi
if [ "\$chat_mode" != "ask" ] || [ -z "\$prompt" ] || [ -n "\$unknown_option" ]; then
  printf '{"error":"bob arguments were not shaped correctly"}\\n'
  exit 0
fi
printf '{"ok":true}\\n'
''');
      final bob = RealBobClient(
        setupStore: setupStore,
        bobExecutable: bobExecutable.path,
        workspaceDirectory: workspace,
      );

      final result = await bob.runPrompt(
        BobPromptRequest(
          prompt: promptText,
          repositoryPath: repo.path,
          mode: 'ask',
          expectJson: true,
          notify: false,
        ),
      );

      expect(result.success, isTrue);
      expect(result.json?['ok'], isTrue);
      final loggedArgs = logFile.readAsLinesSync();
      expect(loggedArgs, [
        'include=${repo.absolute.path}',
        'chat_mode=ask',
        'prompt=$promptText',
        'unknown_option=',
      ]);
      expect(
        FileSystemEntity.typeSync(repo.path, followLinks: false),
        isNot(FileSystemEntityType.link),
      );
    },
  );

  test('RealBobClient treats JSON error payloads as failed requests', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_bob_json_error_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final setupStore = FileBobSetupStore(
      baseDirectory: Directory('${temp.path}/setup'),
    );
    await setupStore.writeApiKey('test-api-key');
    final bobExecutable = await _fakeBobExecutable(temp, '''
#!/bin/sh
printf '{"error":"quota exhausted"}\\n'
''');
    final bob = RealBobClient(
      setupStore: setupStore,
      bobExecutable: bobExecutable.path,
      workspaceDirectory: temp,
    );
    final messages = <BobMessage>[];
    final subscription = bob.messages.listen(messages.add);
    addTearDown(subscription.cancel);

    final result = await bob.runPrompt(
      const BobPromptRequest(
        prompt: 'Return strict JSON only.',
        label: 'JSON error test',
        expectJson: true,
      ),
    );

    expect(result.success, isFalse);
    expect(result.errorMessage, contains('quota exhausted'));
    expect(messages, hasLength(1));
    expect(messages.single.severity, BobMessageSeverity.error);
    expect(messages.single.title, contains('failed'));
  });

  test('repository report persistence saves and loads overview JSON', () async {
    final temp = await Directory.systemTemp.createTemp('captain_reports_test_');
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    final reports = FileReportRepository();
    await reports.prepareRepository(repo.path);

    final report = RepoOverviewReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.bob,
      ),
      generated: const RepoOverviewContent(
        classificationLabel: 'Fixture',
        overview: 'A fixture repository.',
      ),
    );
    await reports.saveRepoOverview(repo.path, report);
    final loaded = await reports.loadRepoOverview(repo.path);

    expect(loaded?.generated.classificationLabel, 'Fixture');
    expect(
      File('${repo.path}/.codebase_captain/repo_overview.json').existsSync(),
      isTrue,
    );
  });

  test(
    'opening repository auto-generates local reports and remembers recent path',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_open_repo_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      final bob = FakeBobClient();

      final controller = await _controller(temp, bobClient: bob);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();

      expect(controller.repoOverview, isNull);
      expect(controller.appMap, isNotNull);
      expect(controller.frequencyAnalysis, isNotNull);
      expect(controller.gitStory, isNotNull);
      expect(bob.requests, isEmpty);
      expect(controller.recentProjects.single.repositoryPath, repo.path);
      expect(controller.generatedGitignoreOfferPending, isTrue);

      final persistedRecent = await FileAppSettingsStore(
        baseDirectory: Directory('${temp.path}/settings'),
      ).loadRecentProjects();
      expect(persistedRecent.single.repositoryPath, repo.path);
    },
  );

  test(
    'external repository mode clones into selected folder and reuses clone',
    () async {
      final gitVersion = await Process.run('git', ['--version']);
      if (gitVersion.exitCode != 0) {
        return;
      }

      final temp = await Directory.systemTemp.createTemp(
        'captain_external_repo_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final source = Directory('${temp.path}/source_repo')..createSync();
      Directory('${source.path}/lib').createSync();
      File(
        '${source.path}/lib/main.dart',
      ).writeAsStringSync('void main() {}\n');
      await _git(source, ['init']);
      await _git(source, ['add', '.']);
      await _git(source, [
        '-c',
        'user.name=Test User',
        '-c',
        'user.email=test@example.com',
        'commit',
        '-m',
        'initial commit',
      ]);

      final cloneParent = Directory('${temp.path}/clones');
      final controller = await _controller(temp);
      controller.setRepositoryOpenMode(RepositoryOpenMode.external);
      controller.setExternalRepositoryUriDraft(source.path);
      controller.setCloneDestinationDraft(cloneParent.path);

      await controller.openRepository();

      final clonedPath = controller.repositoryPath!;
      expect(clonedPath, '${cloneParent.path}/source_repo');
      expect(File('$clonedPath/lib/main.dart').existsSync(), isTrue);
      expect(controller.repositoryPathDraft, clonedPath);
      expect(controller.appMap, isNotNull);
      expect(controller.frequencyAnalysis, isNotNull);
      expect(controller.gitStory, isNotNull);
      expect(controller.recentProjects.single.repositoryPath, clonedPath);
      final clonedDirectories =
          cloneParent
              .listSync()
              .whereType<Directory>()
              .map((directory) => directory.path)
              .toList(growable: false)
            ..sort();

      await controller.openRepository();

      expect(controller.repositoryPath, clonedPath);
      expect(
        cloneParent
            .listSync()
            .whereType<Directory>()
            .map((directory) => directory.path)
            .toList(growable: false)
          ..sort(),
        clonedDirectories,
      );
    },
  );

  test(
    'clone destination picker updates external clone folder draft',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_clone_picker_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final pickedFolder = '${temp.path}/picked_clones';
      final folderPicker = _FakeFolderPicker(selectedFolder: pickedFolder);

      final controller = await _controller(temp, folderPicker: folderPicker);
      expect(controller.repositoryOpenMode, RepositoryOpenMode.local);
      expect(
        controller.cloneDestinationDraft,
        GitRepositoryCloneService.defaultParentDirectory,
      );
      await controller.pickCloneDestinationFolder();

      expect(controller.cloneDestinationDraft, pickedFolder);
      expect(folderPicker.lastTitle, controller.strings.cloneDestinationFolder);
    },
  );

  test(
    'generated reports gitignore rule can be appended to target repo',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_gitignore_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      File('${repo.path}/.gitignore').writeAsStringSync('build/\n');

      final controller = await _controller(temp);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.addGeneratedFilesToTargetGitignore();

      final contents = File('${repo.path}/.gitignore').readAsStringSync();
      expect(contents, contains('build/'));
      expect(contents, contains('.codebase_captain/'));
      expect(controller.generatedGitignoreOfferPending, isFalse);
    },
  );

  test(
    'delete gathered information removes only generated report files',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_delete_gathered_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      File('${repo.path}/README.md').writeAsStringSync('# Keep me\n');

      final controller = await _controller(temp);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      final reportDir = Directory('${repo.path}/.codebase_captain');
      final nonGenerated = File('${reportDir.path}/not_from_captain.txt')
        ..writeAsStringSync('user-owned note\n');

      expect(File('${reportDir.path}/app_map.json').existsSync(), isTrue);

      await controller.deleteGatheredInformation();

      expect(File('${reportDir.path}/app_map.json').existsSync(), isFalse);
      expect(
        File('${reportDir.path}/frequency_analysis.json').existsSync(),
        isFalse,
      );
      expect(File('${repo.path}/README.md').existsSync(), isTrue);
      expect(nonGenerated.existsSync(), isTrue);
      expect(controller.appMap, isNull);
      expect(controller.frequencyAnalysis, isNull);
      expect(controller.gitStory, isNull);
      expect(controller.repoOverview, isNull);
    },
  );

  test('repo overview can be edited and confirmed', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_overview_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    File('${repo.path}/main.dart').writeAsStringSync('void main() {}\n');

    final controller = await _controller(temp);
    controller
      ..setRepositoryPathDraft(repo.path)
      ..selectSection(AppSection.repository);
    await controller.openRepository();
    await controller.startAnalysis();
    await controller.confirmOverview(
      const RepoOverviewContent(
        classificationLabel: 'Edited',
        overview: 'Edited user overview.',
        mainFeatures: ['Edited feature'],
        mainRequirements: ['Edited requirement'],
      ),
    );

    expect(
      controller.repoOverview?.confirmed?.overview,
      'Edited user overview.',
    );
    expect(controller.repoOverview?.metadata.confirmedByUser, isTrue);
  });

  test(
    'selected tab reviews gate final confirmation, refinement, and export',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_final_report_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      final bob = FakeBobClient();

      final controller = await _controller(temp, bobClient: bob);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.startAnalysis();
      await controller.confirmOverview(
        const RepoOverviewContent(
          classificationLabel: 'Fixture',
          overview: 'Fixture overview.',
          mainFeatures: ['Feature'],
          mainRequirements: ['Requirement'],
        ),
      );
      await controller.runSelectedTabs();

      expect(
        controller.tabStateFor(AppSection.appMap)?.status,
        ReportReviewStatus.generated,
      );
      expect(controller.canConfirmFinalReport, isFalse);

      await controller.markTabReviewed(AppSection.appMap);
      await controller.confirmTab(AppSection.frequencyAnalysis);
      await controller.skipTab(AppSection.gitStory);
      await controller.confirmTab(AppSection.mApi);
      await controller.confirmTab(AppSection.testTester);
      await controller.confirmTab(AppSection.codebaseDebrief);

      expect(controller.canConfirmFinalReport, isTrue);
      await controller.confirmFinalReport('Keep the confirmed wording.');

      expect(controller.finalReport?.isConfirmed, isTrue);
      expect(controller.finalReport?.metadata.version, 1);
      expect(
        controller.finalReport?.reportSnapshots.keys,
        contains(AppSection.appMap.id),
      );

      await controller.refineFinalReport('Keep the confirmed wording.');

      expect(controller.finalReport?.metadata.version, 2);
      expect(controller.finalReport?.refinements, hasLength(1));
      expect(
        bob.requests.map((request) => request.label),
        contains('Final report refinement'),
      );

      await controller.exportFinalReportMarkdown();
      final markdownPath = controller.finalReport?.exportedMarkdownPath;
      expect(markdownPath, isNotNull);
      expect(File(markdownPath!).existsSync(), isTrue);
      expect(
        File(markdownPath).readAsStringSync(),
        contains('Codebase Captain Final Report'),
      );

      await controller.exportFinalReportJson();
      final jsonPath = controller.finalReport?.exportedJsonPath;
      expect(jsonPath, isNotNull);
      expect(File(jsonPath!).existsSync(), isTrue);
    },
  );

  test('loaded reports are marked stale after source changes', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_stale_report_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    Directory('${repo.path}/lib').createSync();
    final source = File('${repo.path}/lib/main.dart')
      ..writeAsStringSync('void main() {}\n');

    final controller = await _controller(temp, saveApiKey: false);
    controller.continueInInspectionMode();
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();

    expect(controller.appMap?.metadata.isStale, isFalse);

    source
      ..writeAsStringSync('void main() { print("changed"); }\n')
      ..setLastModifiedSync(DateTime.now().add(const Duration(seconds: 3)));
    await controller.openRepository();

    expect(controller.appMap?.metadata.isStale, isTrue);
    expect(
      controller.tabStateFor(AppSection.appMap)?.status,
      ReportReviewStatus.stale,
    );
  });

  test(
    'Bob replies are recorded and can be persisted for the session',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_bob_messages_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      File('${repo.path}/main.dart').writeAsStringSync('void main() {}\n');

      final controller = await _controller(temp);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.startAnalysis();

      expect(controller.bobMessages, hasLength(1));
      expect(controller.bobMessages.single.severity, BobMessageSeverity.info);
      expect(controller.unreadBobMessageCount, 1);

      controller.selectSection(AppSection.bobMessages);
      expect(controller.unreadBobMessageCount, 0);

      await controller.persistBobMessageSession();
      final settings =
          jsonDecode(
                File('${temp.path}/settings/settings.json').readAsStringSync(),
              )
              as Map<String, Object?>;
      expect(settings['persistedBobMessages'], isA<List>());
      expect(controller.bobMessageSessionPersisted, isTrue);
    },
  );

  test(
    'frequency analysis parses Dart imports and suspected unused deps',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_frequency_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/a.dart').writeAsStringSync(
        "import 'b.dart';\nimport 'package:foo/foo.dart';\nvoid use() {}\n",
      );
      File(
        '${repo.path}/lib/b.dart',
      ).writeAsStringSync("import 'c.dart';\nclass B {}\n");
      File('${repo.path}/lib/c.dart').writeAsStringSync('class C {}\n');
      File('${repo.path}/pubspec.yaml').writeAsStringSync('''
name: fixture
dependencies:
  flutter:
    sdk: flutter
  foo: ^1.0.0
  unused_dep: ^1.0.0
''');

      final reports = FileReportRepository();
      await reports.prepareRepository(repo.path);
      final analysis = LocalAnalysisService(
        reports: reports,
        bobClient: FakeBobClient(),
      );
      final report = await analysis.generateFrequencyAnalysis(repo.path);

      final b = report.entries.singleWhere(
        (entry) => entry.identifier == 'lib/b.dart',
      );
      final foo = report.entries.singleWhere(
        (entry) => entry.identifier == 'foo',
      );
      final unused = report.entries.singleWhere(
        (entry) => entry.identifier == 'unused_dep',
      );
      final c = report.entries.singleWhere(
        (entry) => entry.identifier == 'lib/c.dart',
      );

      expect(b.directReuseCount, 1);
      expect(b.directReferencers, ['lib/a.dart']);
      expect(c.directReferencers, ['lib/b.dart']);
      expect(c.indirectReuseCount, 1);
      expect(c.indirectReferencers, ['lib/a.dart']);
      expect(foo.classification, DependencyClassification.thirdParty);
      expect(foo.directReferencers, ['lib/a.dart']);
      expect(unused.suspectedUnusedDeclaredDependency, isTrue);
    },
  );

  test('M-API detects routes, outbound requests, and draft OpenAPI', () async {
    final temp = await Directory.systemTemp.createTemp('captain_m_api_test_');
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    Directory('${repo.path}/src').createSync();
    File('${repo.path}/src/server.ts').writeAsStringSync('''
import express from 'express';
import axios from 'axios';
const app = express();
app.get('/health', authMiddleware, healthHandler);
app.post('/users', createUser);
axios.post('https://api.example.com/audit', {});
''');

    final reports = FileReportRepository();
    await reports.prepareRepository(repo.path);
    final bob = FakeBobClient();
    final analysis = LocalAnalysisService(reports: reports, bobClient: bob);
    final report = await analysis.generateMApiReport(
      repo.path,
      enrichWithBob: true,
    );

    expect(report.routes.map((route) => route.path), contains('/health'));
    expect(report.routes.map((route) => route.method), contains('POST'));
    expect(report.outboundRequests.single.destination, contains('example.com'));
    expect(report.generatedOpenApiPath, isNotNull);
    expect(File(report.generatedOpenApiPath!).existsSync(), isTrue);
    expect(
      bob.requests.map((request) => request.label),
      contains('M-API route enrichment'),
    );
  });

  test('M-API route edits persist classification and notes', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_m_api_edit_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    Directory('${repo.path}/src').createSync();
    File(
      '${repo.path}/src/server.js',
    ).writeAsStringSync("app.get('/admin', requireAdmin, admin);\n");

    final controller = await _controller(temp, saveApiKey: false);
    controller.continueInInspectionMode();
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();
    await controller.generateMApiReport();
    final route = controller.mApiReport!.routes.single;

    await controller.updateMApiRoute(
      routeId: route.id,
      exposure: ApiExposureClassification.requiresAuthAndRoleOrHierarchy,
      authNotes: 'Admin hierarchy required.',
    );

    final loaded = await FileReportRepository().loadMApiReport(repo.path);
    expect(
      loaded?.routes.single.exposure,
      ApiExposureClassification.requiresAuthAndRoleOrHierarchy,
    );
    expect(loaded?.routes.single.authNotes, contains('Admin'));
  });

  test('Test Tester parses measured coverage and hidden findings', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_test_tester_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    Directory('${repo.path}/lib').createSync();
    Directory('${repo.path}/test').createSync();
    Directory('${repo.path}/coverage').createSync();
    File('${repo.path}/lib/main.dart').writeAsStringSync('int add() => 1;\n');
    File('${repo.path}/test/main_test.dart').writeAsStringSync('''
import 'package:flutter_test/flutter_test.dart';
void main() {
  test('uses time', () {
    DateTime.now();
  });
}
''');
    File('${repo.path}/coverage/lcov.info').writeAsStringSync('''
SF:lib/main.dart
LF:10
LH:5
end_of_record
''');

    final controller = await _controller(temp, saveApiKey: false);
    controller.continueInInspectionMode();
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();
    await controller.generateTestTesterReport();

    expect(controller.testTesterReport?.coverageIsMeasured, isTrue);
    expect(controller.testTesterReport?.coveragePercent, 50);
    final finding = controller.testTesterReport!.findings.first;
    await controller.hideTestFinding(finding.id);
    expect(controller.testTesterReport?.hiddenFindingCount, 1);
  });

  test(
    'Codebase Debrief detects implementation findings and excludes tests',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_debrief_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      Directory('${repo.path}/test').createSync();
      File('${repo.path}/lib/bad.py').writeAsStringSync('''
API_KEY = "123456789secret"
def risky(items=[]):
    eval("1 + 1")
    return items
''');
      File('${repo.path}/test/bad_test.py').writeAsStringSync('''
PASSWORD = "test-secret-only"
eval("2 + 2")
''');

      final controller = await _controller(temp);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.generateCodebaseDebriefReport();

      expect(controller.codebaseDebriefReport?.criticalFindings, isNotEmpty);
      expect(controller.codebaseDebriefReport?.importantFindings, isNotEmpty);
      final evidence = [
        ...controller.codebaseDebriefReport!.criticalFindings,
        ...controller.codebaseDebriefReport!.importantFindings,
      ].expand((finding) => finding.evidencePaths);
      expect(evidence.any((path) => path.contains('test/')), isFalse);
    },
  );

  test(
    'perform full analysis includes Bob overview when Bob is ready',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_full_analysis_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      final bob = FakeBobClient();

      final controller = await _controller(temp, bobClient: bob);
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.performFullAnalysis();

      expect(
        controller.repoOverview?.generated.classificationLabel,
        isNotEmpty,
      );
      expect(controller.appMap, isNotNull);
      expect(controller.frequencyAnalysis, isNotNull);
      expect(controller.gitStory, isNotNull);
      expect(controller.mApiReport, isNotNull);
      expect(controller.testTesterReport, isNotNull);
      expect(controller.codebaseDebriefReport, isNotNull);
      expect(
        bob.requests.map((request) => request.label),
        contains('Repo overview'),
      );
      expect(
        bob.requests.map((request) => request.label),
        contains('Test Tester grading'),
      );
      expect(
        bob.requests.map((request) => request.label),
        contains('Codebase Debrief summarization'),
      );
    },
  );

  test(
    'perform full analysis keeps local reports when Bob overview fails',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'captain_full_analysis_failure_test_',
      );
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      Directory('${repo.path}/lib').createSync();
      File('${repo.path}/lib/main.dart').writeAsStringSync('void main() {}\n');

      final controller = await _controller(
        temp,
        bobClient: _FailingPromptBobClient(),
      );
      controller.setRepositoryPathDraft(repo.path);
      await controller.openRepository();
      await controller.performFullAnalysis();

      expect(controller.repoOverview, isNull);
      expect(controller.appMap, isNotNull);
      expect(controller.frequencyAnalysis, isNotNull);
      expect(controller.gitStory, isNotNull);
      expect(
        controller.errorMessage,
        contains('Local analysis completed, but Bob overview failed'),
      );
    },
  );

  test(
    'git story reads local branches and growth commits when git is available',
    () async {
      final gitVersion = await Process.run('git', ['--version']);
      if (gitVersion.exitCode != 0) {
        return;
      }

      final temp = await Directory.systemTemp.createTemp('captain_git_test_');
      addTearDown(() => temp.delete(recursive: true));
      final repo = Directory('${temp.path}/repo')..createSync();
      await _git(repo, ['init']);
      await _git(repo, ['checkout', '-b', 'main']);
      File('${repo.path}/README.md').writeAsStringSync('# Fixture\n');
      await _git(repo, ['add', '.']);
      await _git(repo, [
        '-c',
        'user.name=Test User',
        '-c',
        'user.email=test@example.com',
        'commit',
        '-m',
        'initial commit',
      ]);
      await _git(repo, ['checkout', '-b', 'feature/story']);
      File(
        '${repo.path}/README.md',
      ).writeAsStringSync('# Fixture\n\nMore text.\n');
      await _git(repo, ['add', '.']);
      await _git(repo, [
        '-c',
        'user.name=Test User',
        '-c',
        'user.email=test@example.com',
        'commit',
        '-m',
        'expand readme',
      ]);

      final reports = FileReportRepository();
      await reports.prepareRepository(repo.path);
      final analysis = LocalAnalysisService(
        reports: reports,
        bobClient: FakeBobClient(),
      );
      final story = await analysis.generateGitStory(repo.path);

      expect(
        story.branches.map((branch) => branch.name),
        contains('feature/story'),
      );
      expect(story.growthCommits, isNotEmpty);
    },
  );

  test('Naval Band detects Python uvicorn entrypoint commands', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_naval_band_analysis_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    Directory('${repo.path}/app').createSync();
    const appFactory =
        'Fast'
        'API';
    File('${repo.path}/app/main.py').writeAsStringSync('''
from fastapi import $appFactory

app = $appFactory()
''');
    File('${repo.path}/pyproject.toml').writeAsStringSync('''
[project]
dependencies = ["fastapi", "uvicorn"]
''');

    final reports = FileReportRepository();
    await reports.prepareRepository(repo.path);
    final analysis = LocalAnalysisService(
      reports: reports,
      bobClient: FakeBobClient(),
    );

    final report = await analysis.generateNavalBandReport(repo.path);

    expect(report.entrypoints, hasLength(1));
    final entrypoint = report.entrypoints.single;
    expect(entrypoint.framework, 'Python ASGI');
    expect(
      entrypoint.commandPreview,
      'python -m uvicorn app.main:app --reload',
    );
    expect(
      entrypoint.evidence,
      contains('app/main.py imports an app framework.'),
    );
    final loaded = await reports.loadNavalBandReport(repo.path);
    expect(
      loaded?.entrypoints.single.commandPreview,
      entrypoint.commandPreview,
    );
  });

  test('Naval Band spins analyzed app up and down', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_naval_band_runtime_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    const appFactory =
        'Fast'
        'API';
    File('${repo.path}/main.py').writeAsStringSync('''
from fastapi import $appFactory
app = $appFactory()
''');
    File(
      '${repo.path}/requirements.txt',
    ).writeAsStringSync('fastapi\nuvicorn\n');
    final runtime = _FakeNavalBandRuntimeService();
    final controller = await _controller(temp, navalBandRuntime: runtime);
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();

    expect(controller.navalBandReport?.entrypoints, hasLength(1));
    expect(controller.navalBandRuntimeStatus, NavalBandRuntimeStatus.offline);
    final entrypointId = controller.navalBandReport!.entrypoints.single.id;

    await controller.updateNavalBandEntrypointCommand(
      entrypointId: entrypointId,
      command: 'python -m uvicorn main:app --host "127.0.0.1" --port 8123',
    );

    final editedEntrypoint = controller.navalBandReport!.entrypoints.single;
    expect(editedEntrypoint.commandPreview, contains('--port 8123'));
    expect(editedEntrypoint.effectiveExecutable, 'python');
    expect(editedEntrypoint.effectiveArguments, [
      '-m',
      'uvicorn',
      'main:app',
      '--host',
      '127.0.0.1',
      '--port',
      '8123',
    ]);

    await controller.spinUpNavalBandApp();

    expect(controller.navalBandRuntimeStatus, NavalBandRuntimeStatus.online);
    expect(runtime.startedEntrypoints.single.commandPreview, contains('8123'));

    final persisted = await FileReportRepository().loadNavalBandReport(
      repo.path,
    );
    expect(persisted?.entrypoints.single.commandOverride, contains('8123'));

    await controller.spinDownNavalBandApp();

    expect(controller.navalBandRuntimeStatus, NavalBandRuntimeStatus.offline);
    expect(runtime.session.killed, isTrue);
  });

  test('Naval Band command edits can be reset to detected command', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_naval_band_reset_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    const appFactory =
        'Fast'
        'API';
    File('${repo.path}/main.py').writeAsStringSync('''
from fastapi import $appFactory
app = $appFactory()
''');
    final controller = await _controller(temp);
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();
    final entrypointId = controller.navalBandReport!.entrypoints.single.id;

    await controller.updateNavalBandEntrypointCommand(
      entrypointId: entrypointId,
      command: 'uvicorn main:app --reload --port 9000',
    );
    expect(
      controller.navalBandReport!.entrypoints.single.hasCommandOverride,
      isTrue,
    );

    await controller.resetNavalBandEntrypointCommand(entrypointId);

    final entrypoint = controller.navalBandReport!.entrypoints.single;
    expect(entrypoint.hasCommandOverride, isFalse);
    expect(entrypoint.commandPreview, entrypoint.detectedCommandPreview);
  });

  test('Naval Band shows error state and output for failed command', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_naval_band_error_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    const appFactory =
        'Fast'
        'API';
    File('${repo.path}/main.py').writeAsStringSync('''
from fastapi import $appFactory
app = $appFactory()
''');
    final runtime = _FakeNavalBandRuntimeService();
    final controller = await _controller(temp, navalBandRuntime: runtime);
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();
    await controller.spinUpNavalBandApp();

    runtime.session.complete(
      const NavalBandRuntimeResult(
        exitCode: 2,
        stdout: 'startup log',
        stderr: 'ImportError: missing module',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(controller.navalBandRuntimeStatus, NavalBandRuntimeStatus.error);
    expect(controller.navalBandRuntimeMessage, contains('exit code 2'));
    expect(controller.navalBandRuntimeOutput, contains('ImportError'));
    expect(controller.navalBandRuntimeOutput, contains('startup log'));
  });

  test('Bob activity flag stays on while a prompt is running', () async {
    final temp = await Directory.systemTemp.createTemp(
      'captain_bob_activity_test_',
    );
    addTearDown(() => temp.delete(recursive: true));
    final repo = Directory('${temp.path}/repo')..createSync();
    File('${repo.path}/main.dart').writeAsStringSync('void main() {}\n');
    final bob = _ControlledBobClient();
    final controller = await _controller(temp, bobClient: bob);
    controller.setRepositoryPathDraft(repo.path);
    await controller.openRepository();

    final analysisFuture = controller.startAnalysis();
    await Future<void>.delayed(Duration.zero);

    expect(controller.isBobBusy, isTrue);
    bob.completePrompt();
    await analysisFuture;
    expect(controller.isBobBusy, isFalse);
  });
}

Future<AppController> _controller(
  Directory temp, {
  bool saveApiKey = true,
  BobClient? bobClient,
  FolderPickerService? folderPicker,
  RepositoryCloneService repositoryCloner = const GitRepositoryCloneService(),
  NavalBandRuntimeService navalBandRuntime =
      const ProcessNavalBandRuntimeService(),
}) async {
  final settingsStore = FileAppSettingsStore(
    baseDirectory: Directory('${temp.path}/settings'),
  );
  final setupStore = FileBobSetupStore(
    baseDirectory: Directory('${temp.path}/setup'),
  );
  if (saveApiKey) {
    await setupStore.writeApiKey('test-api-key');
  }
  final reports = FileReportRepository();
  final bob = bobClient ?? FakeBobClient();
  final analysis = LocalAnalysisService(reports: reports, bobClient: bob);
  final controller = AppController(
    settingsStore: settingsStore,
    setupStore: setupStore,
    bobClient: bob,
    reports: reports,
    localAnalysis: analysis,
    folderPicker: folderPicker ?? _FakeFolderPicker(),
    repositoryCloner: repositoryCloner,
    navalBandRuntime: navalBandRuntime,
  );
  await controller.initialize();
  return controller;
}

Future<void> _git(Directory repo, List<String> args) async {
  final result = await Process.run('git', args, workingDirectory: repo.path);
  if (result.exitCode != 0) {
    throw StateError('git ${args.join(' ')} failed: ${result.stderr}');
  }
}

Future<File> _fakeBobExecutable(Directory temp, String script) async {
  final file = File('${temp.path}/bob');
  await file.writeAsString(script);
  final chmod = await Process.run('chmod', ['755', file.path]);
  if (chmod.exitCode != 0) {
    throw StateError('chmod failed: ${chmod.stderr}');
  }
  return file;
}

String _shQuote(String value) {
  return "'${value.replaceAll("'", "'\"'\"'")}'";
}

class _FakeFolderPicker implements FolderPickerService {
  _FakeFolderPicker({this.selectedFolder});

  final String? selectedFolder;
  String? lastTitle;

  @override
  Future<String?> pickFolder({String? title}) async {
    lastTitle = title;
    return selectedFolder;
  }
}

class _FakeNavalBandRuntimeService implements NavalBandRuntimeService {
  final _FakeNavalBandRuntimeSession session = _FakeNavalBandRuntimeSession();
  final List<NavalBandEntrypoint> startedEntrypoints = [];

  @override
  Future<NavalBandRuntimeSession> start({
    required String repositoryPath,
    required NavalBandEntrypoint entrypoint,
  }) async {
    startedEntrypoints.add(entrypoint);
    return session;
  }
}

class _FakeNavalBandRuntimeSession implements NavalBandRuntimeSession {
  final Completer<NavalBandRuntimeResult> _result =
      Completer<NavalBandRuntimeResult>();
  bool killed = false;

  @override
  Future<NavalBandRuntimeResult> get result => _result.future;

  @override
  Future<int> get exitCode async => (await result).exitCode;

  @override
  bool kill() {
    killed = true;
    if (!_result.isCompleted) {
      _result.complete(const NavalBandRuntimeResult(exitCode: 0));
    }
    return true;
  }

  void complete(NavalBandRuntimeResult result) {
    if (!_result.isCompleted) {
      _result.complete(result);
    }
  }
}

class _ControlledBobClient implements BobClient {
  final Completer<BobResult> _promptCompleter = Completer<BobResult>();

  @override
  Stream<BobMessage> get messages => const Stream<BobMessage>.empty();

  @override
  Future<BobHealthStatus> checkHealth() async {
    return const BobHealthStatus(
      isInstalled: true,
      isConfigured: true,
      smokeTestPassed: true,
      message: 'Controlled Bob is ready.',
    );
  }

  @override
  Future<BobResult> runPrompt(BobPromptRequest request) {
    return _promptCompleter.future;
  }

  void completePrompt() {
    _promptCompleter.complete(
      const BobResult(
        success: true,
        json: {
          'classificationLabel': 'Controlled app',
          'overview': 'Controlled Bob response.',
          'mainFeatures': <String>['Feature'],
          'mainRequirements': <String>['Requirement'],
          'uncertaintyNotes': <String>[],
        },
      ),
    );
  }
}

class _FailingPromptBobClient implements BobClient {
  @override
  Stream<BobMessage> get messages => const Stream<BobMessage>.empty();

  @override
  Future<BobHealthStatus> checkHealth() async {
    return const BobHealthStatus(
      isInstalled: true,
      isConfigured: true,
      smokeTestPassed: true,
      message: 'Fake Bob is ready.',
    );
  }

  @override
  Future<BobResult> runPrompt(BobPromptRequest request) async {
    return const BobResult(
      success: false,
      errorMessage: 'overview unavailable',
    );
  }
}
