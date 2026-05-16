import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/app_language.dart';
import '../models/app_map.dart';
import '../models/app_strings.dart';
import '../models/app_theme.dart';
import '../models/bob_message.dart';
import '../models/bob_models.dart';
import '../models/codebase_debrief.dart';
import '../models/final_report.dart';
import '../models/frequency_analysis.dart';
import '../models/git_story.dart';
import '../models/m_api.dart';
import '../models/naval_band.dart';
import '../models/project_metadata.dart';
import '../models/repo_overview.dart';
import '../models/report_metadata.dart';
import '../models/tab_state.dart';
import '../models/test_tester.dart';
import 'app_settings_store.dart';
import 'bob_client.dart';
import 'bob_setup_store.dart';
import 'folder_picker_service.dart';
import 'local_analysis_service.dart';
import 'naval_band_runtime_service.dart';
import 'repository_clone_service.dart';
import 'report_repository.dart';

enum AppSection {
  repository('repository', 'Repository'),
  repoOverview('repo_overview', 'Repo Overview'),
  appMap('app_map', 'App Map'),
  frequencyAnalysis('frequency_analysis', 'Frequency Analysis'),
  gitStory('git_story', 'Git Story'),
  navalBand('naval_band', 'Naval Band'),
  mApi('m_api', 'M-API'),
  testTester('test_tester', 'Test Tester'),
  codebaseDebrief('codebase_debrief', 'Codebase Debrief'),
  finalReport('final_report', 'Final Review'),
  bobMessages('bob_messages', 'Bob Messages'),
  commodoreMode('commodore_mode', 'Commodore Mode'),
  settings('settings', 'Settings');

  const AppSection(this.id, this.label);

  final String id;
  final String label;

  bool get isFuturePlaceholder {
    return switch (this) {
      AppSection.commodoreMode => true,
      _ => false,
    };
  }
}

enum RepositoryOpenMode { local, external }

enum NavalBandRuntimeStatus { offline, bootingUp, online, error }

class AppController extends ChangeNotifier {
  AppController({
    required AppSettingsStore settingsStore,
    required BobSetupStore setupStore,
    required BobClient bobClient,
    required ReportRepository reports,
    required LocalAnalysisService localAnalysis,
    required FolderPickerService folderPicker,
    RepositoryCloneService repositoryCloner = const GitRepositoryCloneService(),
    NavalBandRuntimeService navalBandRuntime =
        const ProcessNavalBandRuntimeService(),
  }) : _settingsStore = settingsStore,
       _setupStore = setupStore,
       _bobClient = bobClient,
       _reports = reports,
       _localAnalysis = localAnalysis,
       _folderPicker = folderPicker,
       _repositoryCloner = repositoryCloner,
       _navalBandRuntime = navalBandRuntime {
    _bobMessageSubscription = _bobClient.messages.listen(_recordBobMessage);
  }

  final AppSettingsStore _settingsStore;
  final BobSetupStore _setupStore;
  final BobClient _bobClient;
  final ReportRepository _reports;
  final LocalAnalysisService _localAnalysis;
  final FolderPickerService _folderPicker;
  final RepositoryCloneService _repositoryCloner;
  final NavalBandRuntimeService _navalBandRuntime;
  late final StreamSubscription<BobMessage> _bobMessageSubscription;
  NavalBandRuntimeSession? _navalBandSession;
  int _bobActivityDepth = 0;
  int _navalBandLaunchToken = 0;

  AppTheme selectedTheme = AppTheme.ibmLight;
  AppLanguage selectedLanguage = AppLanguage.english;
  AppSection selectedSection = AppSection.repository;
  BobHealthStatus? bobHealthStatus;
  ProjectMetadata? project;
  RepoOverviewReport? repoOverview;
  AppMapReport? appMap;
  FrequencyAnalysisReport? frequencyAnalysis;
  GitStoryReport? gitStory;
  NavalBandReport? navalBandReport;
  MApiReport? mApiReport;
  TestTesterReport? testTesterReport;
  CodebaseDebriefReport? codebaseDebriefReport;
  FinalReport? finalReport;
  List<TabConfirmationState> tabStates = const [];
  List<RecentProject> recentProjects = const [];
  List<BobMessage> bobMessages = const [];

  bool initialized = false;
  bool hasSavedApiKey = false;
  bool inspectionMode = false;
  bool isBusy = false;
  bool generatedGitignoreOfferPending = false;
  bool bobMessageSessionPersisted = false;
  bool isBobBusy = false;
  bool hasAgentsMd = false;
  int unreadBobMessageCount = 0;
  String? busyMessage;
  String? errorMessage;
  String? latestExportPath;
  String? generatedGitignoreOfferPath;
  NavalBandRuntimeStatus navalBandRuntimeStatus =
      NavalBandRuntimeStatus.offline;
  String? selectedNavalBandEntrypointId;
  String? navalBandRuntimeMessage;
  String? navalBandRuntimeOutput;
  RepositoryOpenMode repositoryOpenMode = RepositoryOpenMode.local;
  String repositoryPathDraft = '';
  String externalRepositoryUriDraft = '';
  String cloneDestinationDraft =
      GitRepositoryCloneService.defaultParentDirectory;
  Map<AppSection, bool> selectedAnalysisTabs = {
    AppSection.repoOverview: true,
    AppSection.appMap: true,
    AppSection.frequencyAnalysis: true,
    AppSection.gitStory: true,
    AppSection.mApi: true,
    AppSection.testTester: true,
    AppSection.codebaseDebrief: true,
  };

  bool get setupComplete =>
      inspectionMode ||
      (hasSavedApiKey && (bobHealthStatus?.isInstalled ?? false));

  bool get canRunBob => !inspectionMode && (bobHealthStatus?.ready ?? false);

  String? get repositoryPath => project?.repositoryPath;

  AppStrings get strings => AppStrings(selectedLanguage);

  BobMessage? get latestUnreadBobMessage =>
      unreadBobMessageCount > 0 && bobMessages.isNotEmpty
      ? bobMessages.first
      : null;

  List<AppSection> get selectableReportTabs {
    return const [
      AppSection.appMap,
      AppSection.frequencyAnalysis,
      AppSection.gitStory,
      AppSection.mApi,
      AppSection.testTester,
      AppSection.codebaseDebrief,
    ];
  }

  List<TabConfirmationState> get selectedTabStates {
    return tabStates
        .where((state) => state.selected && _sectionFromId(state.tabId) != null)
        .toList(growable: false);
  }

  TabConfirmationState? tabStateFor(AppSection section) {
    return _tabState(section);
  }

  bool get canConfirmFinalReport {
    final overviewConfirmed =
        repoOverview?.metadata.confirmedByUser == true ||
        repoOverview?.confirmed != null;
    if (!overviewConfirmed) {
      return false;
    }
    final selected = selectedTabStates
        .where((state) => state.tabId != AppSection.repoOverview.id)
        .toList(growable: false);
    return selected.isNotEmpty && selected.every((state) => state.canFinalize);
  }

  static const String generatedReportsIgnorePattern = '.codebase_captain/';
  static const int _maxRecentProjects = 8;

  Future<void> initialize() async {
    await _runWithBobActivity(strings.loadingAppSettings, () async {
      selectedTheme = await _settingsStore.loadTheme();
      selectedLanguage = await _settingsStore.loadLanguage();
      recentProjects = await _settingsStore.loadRecentProjects();
      hasSavedApiKey = (await _setupStore.readApiKey()) != null;
      bobHealthStatus = await _bobClient.checkHealth();
      initialized = true;
    });
  }

  Future<void> setTheme(AppTheme theme) async {
    selectedTheme = theme;
    notifyListeners();
    await _settingsStore.saveTheme(theme);
  }

  Future<void> setLanguage(AppLanguage language) async {
    selectedLanguage = language;
    notifyListeners();
    await _settingsStore.saveLanguage(language);
  }

  Future<void> saveApiKeyAndCheck(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      errorMessage = strings.enterApiKeyOrInspection;
      notifyListeners();
      return;
    }
    await _runWithBobActivity(strings.checkingIbmBob, () async {
      await _setupStore.writeApiKey(trimmed);
      hasSavedApiKey = true;
      inspectionMode = false;
      bobHealthStatus = await _bobClient.checkHealth();
    });
  }

  Future<void> clearApiKey() async {
    await _runWithBobActivity(strings.clearingApiKey, () async {
      await _setupStore.clearApiKey();
      hasSavedApiKey = false;
      bobHealthStatus = await _bobClient.checkHealth();
    });
  }

  Future<void> checkBob() async {
    await _runWithBobActivity(strings.checkingIbmBob, () async {
      bobHealthStatus = await _bobClient.checkHealth();
      if (repositoryPath != null) {
        await _reports.saveBobSetupStatus(
          repositoryPath!,
          BobSetupReport(
            metadata: ReportMetadata(
              generatedAt: DateTime.now(),
              source: ReportSource.localAnalysis,
            ),
            healthStatus: bobHealthStatus!,
          ),
        );
      }
    });
  }

  void continueInInspectionMode() {
    inspectionMode = true;
    errorMessage = null;
    selectedSection = AppSection.repository;
    notifyListeners();
  }

  void selectSection(AppSection section) {
    selectedSection = section;
    errorMessage = null;
    if (section == AppSection.bobMessages) {
      unreadBobMessageCount = 0;
    }
    notifyListeners();
  }

  void setRepositoryPathDraft(String path) {
    repositoryPathDraft = path;
    notifyListeners();
  }

  void setRepositoryOpenMode(RepositoryOpenMode mode) {
    repositoryOpenMode = mode;
    errorMessage = null;
    notifyListeners();
  }

  void setExternalRepositoryUriDraft(String uri) {
    externalRepositoryUriDraft = uri;
    notifyListeners();
  }

  void setCloneDestinationDraft(String path) {
    cloneDestinationDraft = path;
    notifyListeners();
  }

  Future<void> pickRepositoryFolder() async {
    final selected = await _folderPicker.pickFolder(
      title: strings.localRepositoryFolder,
    );
    if (selected != null) {
      repositoryPathDraft = selected;
      notifyListeners();
    }
  }

  Future<void> pickCloneDestinationFolder() async {
    final selected = await _folderPicker.pickFolder(
      title: strings.cloneDestinationFolder,
    );
    if (selected != null) {
      cloneDestinationDraft = selected;
      notifyListeners();
    }
  }

  void newRepository() {
    project = null;
    repoOverview = null;
    appMap = null;
    frequencyAnalysis = null;
    gitStory = null;
    navalBandReport = null;
    mApiReport = null;
    testTesterReport = null;
    codebaseDebriefReport = null;
    finalReport = null;
    tabStates = const [];
    repositoryOpenMode = RepositoryOpenMode.local;
    repositoryPathDraft = '';
    externalRepositoryUriDraft = '';
    cloneDestinationDraft = GitRepositoryCloneService.defaultParentDirectory;
    _killNavalBandSession();
    navalBandRuntimeStatus = NavalBandRuntimeStatus.offline;
    selectedNavalBandEntrypointId = null;
    navalBandRuntimeMessage = null;
    navalBandRuntimeOutput = null;
    generatedGitignoreOfferPending = false;
    generatedGitignoreOfferPath = null;
    selectedSection = AppSection.repository;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> openRecentProject(String path) async {
    repositoryOpenMode = RepositoryOpenMode.local;
    repositoryPathDraft = path;
    notifyListeners();
    await openRepository();
  }

  Future<void> openRepository() async {
    switch (repositoryOpenMode) {
      case RepositoryOpenMode.local:
        final path = repositoryPathDraft.trim();
        if (path.isEmpty) {
          errorMessage = strings.enterOrSelectRepository;
          notifyListeners();
          return;
        }
        await _run(strings.openingRepositoryAndRunningLocalAnalysis, () async {
          await _openRepositoryPath(path);
        });
        break;
      case RepositoryOpenMode.external:
        final uri = externalRepositoryUriDraft.trim();
        if (uri.isEmpty) {
          errorMessage = strings.enterExternalRepositoryUri;
          notifyListeners();
          return;
        }
        final cloneDestination = cloneDestinationDraft.trim();
        if (cloneDestination.isEmpty) {
          errorMessage = strings.enterCloneDestinationFolder;
          notifyListeners();
          return;
        }
        await _run(strings.cloningRepository, () async {
          final clone = await _repositoryCloner.cloneRepository(
            repositoryUri: uri,
            parentDirectoryPath: cloneDestination,
          );
          repositoryPathDraft = clone.repositoryPath;
          await _openRepositoryPath(clone.repositoryPath);
        });
        break;
    }
  }

  Future<void> startAnalysis() async {
    final path = repositoryPath;
    if (path == null) {
      errorMessage = strings.openRepositoryBeforeAnalysis;
      notifyListeners();
      return;
    }
    if (!canRunBob) {
      errorMessage = strings.bobNotReady;
      notifyListeners();
      return;
    }
    await _runWithBobActivity(strings.generatingRepoOverview, () async {
      repoOverview = await _localAnalysis.generateRepoOverview(path);
      _setTabState(
        AppSection.repoOverview,
        metadata: repoOverview!.metadata,
        status: ReportReviewStatus.generated,
        selected: true,
      );
      await _reports.saveTabStates(path, tabStates);
      selectedSection = AppSection.repoOverview;
    });
  }

  Future<void> confirmOverview(RepoOverviewContent confirmedContent) async {
    final path = repositoryPath;
    final overview = repoOverview;
    if (path == null || overview == null) {
      return;
    }
    await _run(strings.savingConfirmedOverview, () async {
      repoOverview = await _localAnalysis.confirmRepoOverview(
        repositoryPath: path,
        current: overview,
        confirmedContent: confirmedContent,
      );
      selectedAnalysisTabs = {
        AppSection.repoOverview: true,
        AppSection.appMap: true,
        AppSection.frequencyAnalysis: true,
        AppSection.gitStory: true,
        AppSection.mApi: true,
        AppSection.testTester: true,
        AppSection.codebaseDebrief: true,
      };
      tabStates = [
        TabConfirmationState(
          tabId: AppSection.repoOverview.id,
          metadata: repoOverview!.metadata,
          status: ReportReviewStatus.confirmed,
          selected: true,
        ),
      ];
      await _reports.saveTabStates(path, tabStates);
    });
  }

  void setAnalysisTabSelected(AppSection section, bool selected) {
    selectedAnalysisTabs = {...selectedAnalysisTabs, section: selected};
    notifyListeners();
  }

  Future<void> runSelectedTabs() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _runWithBobActivityIf(
      canRunBob &&
          ((selectedAnalysisTabs[AppSection.mApi] ?? false) ||
              (selectedAnalysisTabs[AppSection.testTester] ?? false) ||
              (selectedAnalysisTabs[AppSection.codebaseDebrief] ?? false)),
      strings.runningSelectedAnalyses,
      () async {
        var hasFailure = false;
        if (selectedAnalysisTabs[AppSection.appMap] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(
                path,
                AppSection.appMap,
                () async {
                  appMap = await _localAnalysis.generateAppMap(path);
                  return appMap!.metadata;
                },
              ) ||
              hasFailure;
        }
        if (selectedAnalysisTabs[AppSection.frequencyAnalysis] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(
                path,
                AppSection.frequencyAnalysis,
                () async {
                  frequencyAnalysis = await _localAnalysis
                      .generateFrequencyAnalysis(path);
                  return frequencyAnalysis!.metadata;
                },
              ) ||
              hasFailure;
        }
        if (selectedAnalysisTabs[AppSection.gitStory] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(
                path,
                AppSection.gitStory,
                () async {
                  gitStory = await _localAnalysis.generateGitStory(path);
                  return gitStory!.metadata;
                },
              ) ||
              hasFailure;
        }
        if (selectedAnalysisTabs[AppSection.mApi] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(path, AppSection.mApi, () async {
                mApiReport = await _localAnalysis.generateMApiReport(
                  path,
                  enrichWithBob: canRunBob,
                );
                return mApiReport!.metadata;
              }) ||
              hasFailure;
        }
        if (selectedAnalysisTabs[AppSection.testTester] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(
                path,
                AppSection.testTester,
                () async {
                  testTesterReport = await _localAnalysis
                      .generateTestTesterReport(
                        path,
                        confirmedRequirements:
                            repoOverview?.confirmed?.mainRequirements ??
                            repoOverview?.generated.mainRequirements ??
                            const [],
                        enrichWithBob: canRunBob,
                      );
                  return testTesterReport!.metadata;
                },
              ) ||
              hasFailure;
        }
        if (selectedAnalysisTabs[AppSection.codebaseDebrief] ?? false) {
          hasFailure =
              !await _runSelectedTabGeneration(
                path,
                AppSection.codebaseDebrief,
                () async {
                  codebaseDebriefReport = await _localAnalysis
                      .generateCodebaseDebriefReport(
                        path,
                        enrichWithBob: canRunBob,
                      );
                  return codebaseDebriefReport!.metadata;
                },
              ) ||
              hasFailure;
        }
        await _reports.saveTabStates(path, tabStates);
        if (hasFailure) {
          errorMessage = strings.selectedAnalysesFailed;
        }
        selectedSection = AppSection.appMap;
      },
    );
  }

  Future<bool> _runSelectedTabGeneration(
    String path,
    AppSection section,
    Future<ReportMetadata> Function() generate,
  ) async {
    try {
      final metadata = await generate();
      _setTabState(
        section,
        metadata: metadata,
        status: ReportReviewStatus.generated,
        selected: true,
        skipped: false,
      );
      return true;
    } on Object catch (error) {
      _setTabState(
        section,
        metadata: ReportMetadata(
          generatedAt: DateTime.now(),
          source: ReportSource.localAnalysis,
        ),
        status: ReportReviewStatus.failed,
        selected: true,
        skipped: false,
        failureMessage: error is AnalysisException
            ? error.message
            : error.toString(),
      );
      return false;
    }
  }

  Future<void> performFullAnalysis() async {
    final path = repositoryPath;
    if (path == null) {
      errorMessage = strings.openRepositoryBeforeAnalysis;
      notifyListeners();
      return;
    }
    await _runWithBobActivityIf(
      canRunBob,
      strings.performingFullAnalysis,
      () async {
        final generatedSections = <AppSection>{};
        String? overviewError;
        if (canRunBob) {
          try {
            repoOverview = await _localAnalysis.generateRepoOverview(path);
            generatedSections.add(AppSection.repoOverview);
          } on AnalysisException catch (error) {
            overviewError = error.message;
          }
        }
        appMap = await _localAnalysis.generateAppMap(path);
        generatedSections.add(AppSection.appMap);
        frequencyAnalysis = await _localAnalysis.generateFrequencyAnalysis(
          path,
        );
        generatedSections.add(AppSection.frequencyAnalysis);
        gitStory = await _localAnalysis.generateGitStory(path);
        generatedSections.add(AppSection.gitStory);
        navalBandReport = await _localAnalysis.generateNavalBandReport(path);
        selectedNavalBandEntrypointId =
            navalBandReport!.entrypoints.firstOrNull?.id;
        mApiReport = await _localAnalysis.generateMApiReport(
          path,
          enrichWithBob: canRunBob,
        );
        generatedSections.add(AppSection.mApi);
        testTesterReport = await _localAnalysis.generateTestTesterReport(
          path,
          confirmedRequirements:
              repoOverview?.confirmed?.mainRequirements ??
              repoOverview?.generated.mainRequirements ??
              const [],
          enrichWithBob: canRunBob,
        );
        generatedSections.add(AppSection.testTester);
        codebaseDebriefReport = await _localAnalysis
            .generateCodebaseDebriefReport(path, enrichWithBob: canRunBob);
        generatedSections.add(AppSection.codebaseDebrief);
        await _saveGeneratedTabStates(path, generatedSections);
        selectedSection = canRunBob && overviewError == null
            ? AppSection.repoOverview
            : AppSection.appMap;
        if (overviewError != null) {
          throw AnalysisException(
            strings.localAnalysisCompletedBobFailed(overviewError),
          );
        }
      },
    );
  }

  Future<void> generateAppMap() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.generatingAppMap, () async {
      appMap = await _localAnalysis.generateAppMap(path);
      await _saveGeneratedTabStates(path, {
        AppSection.appMap,
      }, selected: _tabState(AppSection.appMap)?.selected ?? false);
    });
  }

  Future<void> enrichAppMapItem(AppMapItem item) async {
    final path = repositoryPath;
    final report = appMap;
    if (path == null || report == null) {
      return;
    }
    if (!canRunBob) {
      errorMessage = strings.bobMustBeReadyForSummary;
      notifyListeners();
      return;
    }
    await _runWithBobActivity(strings.enrichingFileSummary, () async {
      appMap = await _localAnalysis.enrichAppMapItem(
        repositoryPath: path,
        report: report,
        item: item,
        confirmedOverview: repoOverview?.confirmed,
      );
      _setTabState(
        AppSection.appMap,
        metadata: appMap!.metadata,
        status: ReportReviewStatus.generated,
        selected: _tabState(AppSection.appMap)?.selected ?? false,
      );
      await _reports.saveTabStates(path, tabStates);
    });
  }

  Future<void> generateFrequencyAnalysis() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.generatingFrequencyAnalysis, () async {
      frequencyAnalysis = await _localAnalysis.generateFrequencyAnalysis(path);
      await _saveGeneratedTabStates(path, {
        AppSection.frequencyAnalysis,
      }, selected: _tabState(AppSection.frequencyAnalysis)?.selected ?? false);
    });
  }

  Future<void> generateGitStory() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.generatingGitStory, () async {
      gitStory = await _localAnalysis.generateGitStory(path);
      await _saveGeneratedTabStates(path, {
        AppSection.gitStory,
      }, selected: _tabState(AppSection.gitStory)?.selected ?? false);
    });
  }

  Future<void> generateNavalBandReport() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.analyzingNavalBand, () async {
      navalBandReport = await _localAnalysis.generateNavalBandReport(path);
      selectedNavalBandEntrypointId =
          navalBandReport!.entrypoints.firstOrNull?.id;
    });
  }

  void selectNavalBandEntrypoint(String entrypointId) {
    selectedNavalBandEntrypointId = entrypointId;
    notifyListeners();
  }

  Future<void> updateNavalBandEntrypointCommand({
    required String entrypointId,
    required String command,
  }) async {
    final path = repositoryPath;
    final report = navalBandReport;
    final trimmed = command.trim();
    if (path == null || report == null) {
      return;
    }
    if (trimmed.isEmpty) {
      errorMessage = strings.commandCannotBeEmpty;
      notifyListeners();
      return;
    }
    final updated = report.copyWith(
      metadata: report.metadata.copyWith(
        reviewedAt: DateTime.now(),
        source: ReportSource.userEdited,
      ),
      entrypoints: report.entrypoints
          .map(
            (entrypoint) => entrypoint.id == entrypointId
                ? entrypoint.copyWith(commandOverride: trimmed)
                : entrypoint,
          )
          .toList(growable: false),
    );
    navalBandReport = updated;
    selectedNavalBandEntrypointId = entrypointId;
    errorMessage = null;
    await _reports.saveNavalBandReport(path, updated);
    notifyListeners();
  }

  Future<void> resetNavalBandEntrypointCommand(String entrypointId) async {
    final path = repositoryPath;
    final report = navalBandReport;
    if (path == null || report == null) {
      return;
    }
    final updated = report.copyWith(
      metadata: report.metadata.copyWith(
        reviewedAt: DateTime.now(),
        source: ReportSource.userEdited,
      ),
      entrypoints: report.entrypoints
          .map(
            (entrypoint) => entrypoint.id == entrypointId
                ? entrypoint.copyWith(clearCommandOverride: true)
                : entrypoint,
          )
          .toList(growable: false),
    );
    navalBandReport = updated;
    selectedNavalBandEntrypointId = entrypointId;
    errorMessage = null;
    await _reports.saveNavalBandReport(path, updated);
    notifyListeners();
  }

  Future<void> spinUpNavalBandApp() async {
    final path = repositoryPath;
    if (path == null) {
      errorMessage = strings.openRepositoryBeforeAnalysis;
      notifyListeners();
      return;
    }
    var report = navalBandReport;
    if (report == null) {
      await generateNavalBandReport();
      report = navalBandReport;
    }
    final entrypoint =
        report?.entrypointById(selectedNavalBandEntrypointId) ??
        report?.entrypoints.firstOrNull;
    if (entrypoint == null) {
      errorMessage = strings.noNavalBandEntrypoints;
      notifyListeners();
      return;
    }
    _killNavalBandSession();
    final launchToken = ++_navalBandLaunchToken;
    navalBandRuntimeStatus = NavalBandRuntimeStatus.bootingUp;
    navalBandRuntimeMessage = strings.navalBandBooting(
      entrypoint.commandPreview,
    );
    navalBandRuntimeOutput = null;
    errorMessage = null;
    notifyListeners();
    try {
      final session = await _navalBandRuntime.start(
        repositoryPath: path,
        entrypoint: entrypoint,
      );
      if (launchToken != _navalBandLaunchToken) {
        session.kill();
        return;
      }
      _navalBandSession = session;
      navalBandRuntimeStatus = NavalBandRuntimeStatus.online;
      navalBandRuntimeMessage = strings.navalBandOnline(
        entrypoint.commandPreview,
      );
      notifyListeners();
      unawaited(_watchNavalBandSession(session));
    } on Object catch (error) {
      if (launchToken != _navalBandLaunchToken) {
        return;
      }
      _navalBandSession = null;
      navalBandRuntimeStatus = NavalBandRuntimeStatus.error;
      navalBandRuntimeMessage = strings.navalBandStartFailed;
      navalBandRuntimeOutput = error.toString();
      errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> spinDownNavalBandApp() async {
    _killNavalBandSession();
    navalBandRuntimeStatus = NavalBandRuntimeStatus.offline;
    navalBandRuntimeMessage = strings.navalBandOffline;
    navalBandRuntimeOutput = null;
    notifyListeners();
  }

  Future<void> generateMApiReport() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _runWithBobActivityIf(canRunBob, strings.generatingMApi, () async {
      mApiReport = await _localAnalysis.generateMApiReport(
        path,
        enrichWithBob: canRunBob,
      );
      await _saveGeneratedTabStates(path, {
        AppSection.mApi,
      }, selected: _tabState(AppSection.mApi)?.selected ?? false);
    });
  }

  Future<void> generateTestTesterReport() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _runWithBobActivityIf(
      canRunBob,
      strings.generatingTestTester,
      () async {
        testTesterReport = await _localAnalysis.generateTestTesterReport(
          path,
          confirmedRequirements:
              repoOverview?.confirmed?.mainRequirements ??
              repoOverview?.generated.mainRequirements ??
              const [],
          enrichWithBob: canRunBob,
        );
        await _saveGeneratedTabStates(path, {
          AppSection.testTester,
        }, selected: _tabState(AppSection.testTester)?.selected ?? false);
      },
    );
  }

  Future<void> generateCodebaseDebriefReport() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _runWithBobActivityIf(
      canRunBob,
      strings.generatingCodebaseDebrief,
      () async {
        codebaseDebriefReport = await _localAnalysis
            .generateCodebaseDebriefReport(path, enrichWithBob: canRunBob);
        await _saveGeneratedTabStates(path, {
          AppSection.codebaseDebrief,
        }, selected: _tabState(AppSection.codebaseDebrief)?.selected ?? false);
      },
    );
  }

  Future<void> updateMApiRoute({
    required String routeId,
    required ApiExposureClassification exposure,
    required String authNotes,
  }) async {
    final path = repositoryPath;
    final report = mApiReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      mApiReport = report.copyWith(
        metadata: report.metadata.copyWith(
          reviewedAt: DateTime.now(),
          source: ReportSource.userEdited,
        ),
        routes: report.routes
            .map(
              (route) => route.id == routeId
                  ? route.copyWith(
                      exposure: exposure,
                      authNotes: authNotes,
                      reviewStatus: 'reviewed',
                      userEdited: true,
                    )
                  : route,
            )
            .toList(growable: false),
      );
      await _reports.saveMApiReport(path, mApiReport!);
      _setTabState(
        AppSection.mApi,
        metadata: mApiReport!.metadata,
        status: ReportReviewStatus.reviewed,
        selected: _tabState(AppSection.mApi)?.selected ?? true,
      );
      await _reports.saveTabStates(path, tabStates);
    });
  }

  Future<void> hideTestFinding(String findingId) async {
    final path = repositoryPath;
    final report = testTesterReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      testTesterReport = report.copyWith(
        metadata: report.metadata.copyWith(reviewedAt: DateTime.now()),
        findings: report.findings
            .map(
              (finding) => finding.id == findingId
                  ? finding.copyWith(hidden: true)
                  : finding,
            )
            .toList(growable: false),
      );
      await _reports.saveTestTesterReport(path, testTesterReport!);
    });
  }

  Future<void> updateTestTesterNotes(String notes) async {
    final path = repositoryPath;
    final report = testTesterReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      testTesterReport = report.copyWith(
        metadata: report.metadata.copyWith(
          reviewedAt: DateTime.now(),
          source: ReportSource.userEdited,
        ),
        userNotes: notes.trim(),
      );
      await _reports.saveTestTesterReport(path, testTesterReport!);
    });
  }

  Future<void> hideDebriefFinding(String findingId) async {
    final path = repositoryPath;
    final report = codebaseDebriefReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      List<DebriefFinding> hideIn(List<DebriefFinding> findings) {
        return findings
            .map(
              (finding) => finding.id == findingId
                  ? finding.copyWith(hidden: true)
                  : finding,
            )
            .toList(growable: false);
      }

      codebaseDebriefReport = report.copyWith(
        metadata: report.metadata.copyWith(reviewedAt: DateTime.now()),
        criticalFindings: hideIn(report.criticalFindings),
        importantFindings: hideIn(report.importantFindings),
        minorFindings: hideIn(report.minorFindings),
        refactorOpportunities: hideIn(report.refactorOpportunities),
        redundancyFindings: hideIn(report.redundancyFindings),
        twelveFactorFindings: hideIn(report.twelveFactorFindings),
      );
      await _reports.saveCodebaseDebriefReport(path, codebaseDebriefReport!);
    });
  }

  Future<void> updateCodebaseDebriefNotes(String notes) async {
    final path = repositoryPath;
    final report = codebaseDebriefReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      codebaseDebriefReport = report.copyWith(
        metadata: report.metadata.copyWith(
          reviewedAt: DateTime.now(),
          source: ReportSource.userEdited,
        ),
        userNotes: notes.trim(),
      );
      await _reports.saveCodebaseDebriefReport(path, codebaseDebriefReport!);
    });
  }

  Future<void> markTabReviewed(AppSection section) async {
    await _updateReviewState(section, ReportReviewStatus.reviewed);
  }

  Future<void> confirmTab(AppSection section) async {
    await _updateReviewState(section, ReportReviewStatus.confirmed);
  }

  Future<void> skipTab(AppSection section) async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      final state = _tabState(section);
      _setTabState(
        section,
        metadata:
            state?.metadata.copyWith(reviewedAt: DateTime.now()) ??
            ReportMetadata(reviewedAt: DateTime.now()),
        status: state?.status ?? ReportReviewStatus.notGenerated,
        selected: true,
        skipped: true,
      );
      await _reports.saveTabStates(path, tabStates);
    });
  }

  Future<void> confirmFinalReport(String userEdits) async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    if (!canConfirmFinalReport) {
      errorMessage = strings.finalReportBlocked;
      notifyListeners();
      return;
    }
    await _run(strings.confirmingFinalReport, () async {
      final now = DateTime.now();
      final uncertaintyNotes = _collectUncertaintyNotes();
      final report = FinalReport(
        metadata: ReportMetadata(
          version: (finalReport?.metadata.version ?? 0) + 1,
          generatedAt: finalReport?.metadata.generatedAt ?? now,
          reviewedAt: now,
          confirmedAt: now,
          confirmedByUser: true,
          source: ReportSource.mixed,
          uncertaintyNotes: uncertaintyNotes,
          sourceFingerprint: await _localAnalysis.sourceFingerprint(path),
        ),
        selectedTabIds: selectedTabStates
            .map((state) => state.tabId)
            .toList(growable: false),
        tabStates: selectedTabStates,
        reportSnapshots: _reportSnapshots(),
        userEdits: userEdits.trim(),
        uncertaintyNotes: uncertaintyNotes,
        hiddenItemCounts: {
          if ((testTesterReport?.hiddenFindingCount ?? 0) > 0)
            AppSection.testTester.id: testTesterReport!.hiddenFindingCount,
          if ((codebaseDebriefReport?.hiddenFindingCount ?? 0) > 0)
            AppSection.codebaseDebrief.id:
                codebaseDebriefReport!.hiddenFindingCount,
        },
        refinements: finalReport?.refinements ?? const [],
      );
      finalReport = report;
      await _reports.saveFinalReport(path, report);
      selectedSection = AppSection.finalReport;
    });
  }

  Future<void> refineFinalReport(String userEdits) async {
    final path = repositoryPath;
    final report = finalReport;
    if (path == null || report == null) {
      return;
    }
    if (!canRunBob) {
      errorMessage = strings.bobNotReady;
      notifyListeners();
      return;
    }
    await _runWithBobActivity(strings.refiningFinalReport, () async {
      var current = report.copyWith(userEdits: userEdits.trim());
      await _reports.saveFinalReport(path, current);
      current = await _localAnalysis.refineFinalReport(
        repositoryPath: path,
        current: current,
        repoOverview: repoOverview,
        appMap: appMap,
        frequencyAnalysis: frequencyAnalysis,
        gitStory: gitStory,
        tabStates: tabStates,
      );
      finalReport = current;
    });
  }

  Future<void> exportFinalReportMarkdown({
    bool includeHiddenContent = false,
  }) async {
    await _exportFinalReport(
      markdown: true,
      includeHiddenContent: includeHiddenContent,
    );
  }

  Future<void> exportFinalReportJson({
    bool includeHiddenContent = false,
  }) async {
    await _exportFinalReport(
      markdown: false,
      includeHiddenContent: includeHiddenContent,
    );
  }

  void dismissGeneratedGitignoreOffer() {
    generatedGitignoreOfferPending = false;
    generatedGitignoreOfferPath = null;
    notifyListeners();
  }

  Future<void> addGeneratedFilesToTargetGitignore() async {
    final path = generatedGitignoreOfferPath ?? repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.updatingRepositoryGitignore, () async {
      await _appendGeneratedFilesIgnoreRule(path);
      generatedGitignoreOfferPending = false;
      generatedGitignoreOfferPath = null;
    });
  }

  Future<void> deleteGatheredInformation() async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.deletingGatheredInformation, () async {
      await _reports.deleteGeneratedReports(path);
      repoOverview = null;
      appMap = null;
      frequencyAnalysis = null;
      gitStory = null;
      navalBandReport = null;
      mApiReport = null;
      testTesterReport = null;
      codebaseDebriefReport = null;
      finalReport = null;
      tabStates = const [];
      selectedAnalysisTabs = {
        AppSection.repoOverview: true,
        AppSection.appMap: true,
        AppSection.frequencyAnalysis: true,
        AppSection.gitStory: true,
        AppSection.mApi: true,
        AppSection.testTester: true,
        AppSection.codebaseDebrief: true,
      };
      selectedNavalBandEntrypointId = null;
      generatedGitignoreOfferPending = false;
      generatedGitignoreOfferPath = null;
    });
  }

  Future<void> persistBobMessageSession() async {
    await _settingsStore.saveBobMessages(bobMessages);
    bobMessageSessionPersisted = true;
    notifyListeners();
  }

  String sectionLabel(AppSection section) {
    return switch (section) {
      AppSection.repository => strings.repository,
      AppSection.repoOverview => strings.repoOverview,
      AppSection.appMap => strings.appMap,
      AppSection.frequencyAnalysis => strings.frequencyAnalysis,
      AppSection.gitStory => strings.gitStory,
      AppSection.navalBand => strings.navalBand,
      AppSection.mApi => strings.mApi,
      AppSection.testTester => strings.testTester,
      AppSection.codebaseDebrief => strings.codebaseDebrief,
      AppSection.finalReport => strings.finalReport,
      AppSection.bobMessages => strings.bobMessages,
      AppSection.commodoreMode => strings.commodoreMode,
      AppSection.settings => strings.settings,
    };
  }

  void _recordBobMessage(BobMessage message) {
    bobMessages = [message, ...bobMessages].take(100).toList(growable: false);
    bobMessageSessionPersisted = false;
    if (selectedSection != AppSection.bobMessages) {
      unreadBobMessageCount += 1;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _killNavalBandSession();
    _bobMessageSubscription.cancel();
    super.dispose();
  }

  void _killNavalBandSession() {
    _navalBandLaunchToken += 1;
    _navalBandSession?.kill();
    _navalBandSession = null;
  }

  Future<void> _watchNavalBandSession(NavalBandRuntimeSession session) async {
    final result = await session.result;
    if (_navalBandSession != session) {
      return;
    }
    _navalBandSession = null;
    if (result.success) {
      navalBandRuntimeStatus = NavalBandRuntimeStatus.offline;
      navalBandRuntimeMessage = strings.navalBandExited(result.exitCode);
      navalBandRuntimeOutput = null;
    } else {
      navalBandRuntimeStatus = NavalBandRuntimeStatus.error;
      navalBandRuntimeMessage = strings.navalBandFailed(result.exitCode);
      navalBandRuntimeOutput = result.output.trim().isEmpty
          ? strings.noErrorOutputCaptured
          : result.output;
    }
    notifyListeners();
  }

  Future<void> _loadReports(String path) async {
    repoOverview = await _reports.loadRepoOverview(path);
    appMap = await _reports.loadAppMap(path);
    frequencyAnalysis = await _reports.loadFrequencyAnalysis(path);
    gitStory = await _reports.loadGitStory(path);
    navalBandReport = await _reports.loadNavalBandReport(path);
    selectedNavalBandEntrypointId =
        navalBandReport?.entrypoints.firstOrNull?.id;
    mApiReport = await _reports.loadMApiReport(path);
    testTesterReport = await _reports.loadTestTesterReport(path);
    codebaseDebriefReport = await _reports.loadCodebaseDebriefReport(path);
    finalReport = await _reports.loadFinalReport(path);
    tabStates = await _reports.loadTabStates(path);
  }

  Future<void> _openRepositoryPath(String path) async {
    project = await _reports.prepareRepository(path);
    hasAgentsMd = await File('$path/AGENTS.md').exists();
    await _loadReports(path);
    await _markLoadedReportsStaleIfNeeded(path);
    await _rememberRecentProject(path);
    await _autoGenerateMissingLocalReports(path);
    await _refreshGeneratedGitignoreOffer(path);
    selectedSection = AppSection.repository;
  }

  Future<void> _autoGenerateMissingLocalReports(String path) async {
    final generatedSections = <AppSection>{};
    if (appMap == null) {
      appMap = await _localAnalysis.generateAppMap(path);
      generatedSections.add(AppSection.appMap);
    }
    if (frequencyAnalysis == null) {
      frequencyAnalysis = await _localAnalysis.generateFrequencyAnalysis(path);
      generatedSections.add(AppSection.frequencyAnalysis);
    }
    if (gitStory == null) {
      gitStory = await _localAnalysis.generateGitStory(path);
      generatedSections.add(AppSection.gitStory);
    }
    if (navalBandReport == null) {
      navalBandReport = await _localAnalysis.generateNavalBandReport(path);
      selectedNavalBandEntrypointId =
          navalBandReport!.entrypoints.firstOrNull?.id;
    }
    if (generatedSections.isNotEmpty) {
      await _saveGeneratedTabStates(path, generatedSections, selected: false);
    }
  }

  Future<void> _rememberRecentProject(String path) async {
    final normalizedPath = path.trim();
    final updated = <RecentProject>[
      RecentProject(repositoryPath: normalizedPath, openedAt: DateTime.now()),
      ...recentProjects.where(
        (project) => project.repositoryPath != normalizedPath,
      ),
    ].take(_maxRecentProjects).toList(growable: false);
    recentProjects = updated;
    await _settingsStore.saveRecentProjects(recentProjects);
  }

  Future<void> _saveGeneratedTabStates(
    String path,
    Set<AppSection> generatedSections, {
    bool selected = false,
  }) async {
    for (final section in generatedSections) {
      _setTabState(
        section,
        metadata: _metadataForSection(section),
        status: ReportReviewStatus.generated,
        selected: selected || (_tabState(section)?.selected ?? false),
      );
    }
    await _reports.saveTabStates(path, tabStates);
  }

  Future<void> _updateReviewState(
    AppSection section,
    ReportReviewStatus status,
  ) async {
    final path = repositoryPath;
    if (path == null) {
      return;
    }
    await _run(strings.savingTabReviewState, () async {
      final now = DateTime.now();
      final existing = _tabState(section);
      final metadata = (existing?.metadata ?? _metadataForSection(section))
          .copyWith(
            reviewedAt: now,
            confirmedAt: status == ReportReviewStatus.confirmed ? now : null,
            confirmedByUser: status == ReportReviewStatus.confirmed
                ? true
                : existing?.metadata.confirmedByUser,
            clearStaleReason: true,
          );
      _setTabState(
        section,
        metadata: metadata,
        status: status,
        selected: existing?.selected ?? true,
        skipped: false,
      );
      await _reports.saveTabStates(path, tabStates);
    });
  }

  Future<void> _exportFinalReport({
    required bool markdown,
    required bool includeHiddenContent,
  }) async {
    final path = repositoryPath;
    final report = finalReport;
    if (path == null || report == null) {
      return;
    }
    await _run(strings.exportingFinalReport, () async {
      final exportPath = markdown
          ? await _reports.writeFinalReportMarkdown(
              path,
              report,
              includeHiddenContent: includeHiddenContent,
            )
          : await _reports.writeFinalReportJson(
              path,
              report,
              includeHiddenContent: includeHiddenContent,
            );
      latestExportPath = exportPath;
      finalReport = markdown
          ? report.copyWith(exportedMarkdownPath: exportPath)
          : report.copyWith(exportedJsonPath: exportPath);
      await _reports.saveFinalReport(path, finalReport!);
    });
  }

  Future<void> _markLoadedReportsStaleIfNeeded(String path) async {
    final currentFingerprint = await _localAnalysis.sourceFingerprint(path);
    var changed = false;

    final staleOverview = _staleMetadata(
      repoOverview?.metadata,
      currentFingerprint,
    );
    if (staleOverview != null && repoOverview != null) {
      repoOverview = repoOverview!.copyWith(metadata: staleOverview);
      await _reports.saveRepoOverview(path, repoOverview!);
      _setTabState(
        AppSection.repoOverview,
        metadata: staleOverview,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.repoOverview)?.selected ?? true,
      );
      changed = true;
    }

    final staleAppMap = _staleMetadata(appMap?.metadata, currentFingerprint);
    if (staleAppMap != null && appMap != null) {
      appMap = AppMapReport(metadata: staleAppMap, items: appMap!.items);
      await _reports.saveAppMap(path, appMap!);
      _setTabState(
        AppSection.appMap,
        metadata: staleAppMap,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.appMap)?.selected ?? false,
      );
      changed = true;
    }

    final staleFrequency = _staleMetadata(
      frequencyAnalysis?.metadata,
      currentFingerprint,
    );
    if (staleFrequency != null && frequencyAnalysis != null) {
      frequencyAnalysis = FrequencyAnalysisReport(
        metadata: staleFrequency,
        entries: frequencyAnalysis!.entries,
      );
      await _reports.saveFrequencyAnalysis(path, frequencyAnalysis!);
      _setTabState(
        AppSection.frequencyAnalysis,
        metadata: staleFrequency,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.frequencyAnalysis)?.selected ?? false,
      );
      changed = true;
    }

    final staleGitStory = _staleMetadata(
      gitStory?.metadata,
      currentFingerprint,
    );
    if (staleGitStory != null && gitStory != null) {
      gitStory = GitStoryReport(
        metadata: staleGitStory,
        defaultBranch: gitStory!.defaultBranch,
        branches: gitStory!.branches,
        growthCommits: gitStory!.growthCommits,
      );
      await _reports.saveGitStory(path, gitStory!);
      _setTabState(
        AppSection.gitStory,
        metadata: staleGitStory,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.gitStory)?.selected ?? false,
      );
      changed = true;
    }

    final staleNavalBand = _staleMetadata(
      navalBandReport?.metadata,
      currentFingerprint,
    );
    if (staleNavalBand != null && navalBandReport != null) {
      navalBandReport = NavalBandReport(
        metadata: staleNavalBand,
        entrypoints: navalBandReport!.entrypoints,
        uncertaintyNotes: navalBandReport!.uncertaintyNotes,
      );
      await _reports.saveNavalBandReport(path, navalBandReport!);
      changed = true;
    }

    final staleMApi = _staleMetadata(mApiReport?.metadata, currentFingerprint);
    if (staleMApi != null && mApiReport != null) {
      mApiReport = mApiReport!.copyWith(metadata: staleMApi);
      await _reports.saveMApiReport(path, mApiReport!);
      _setTabState(
        AppSection.mApi,
        metadata: staleMApi,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.mApi)?.selected ?? false,
      );
      changed = true;
    }

    final staleTestTester = _staleMetadata(
      testTesterReport?.metadata,
      currentFingerprint,
    );
    if (staleTestTester != null && testTesterReport != null) {
      testTesterReport = testTesterReport!.copyWith(metadata: staleTestTester);
      await _reports.saveTestTesterReport(path, testTesterReport!);
      _setTabState(
        AppSection.testTester,
        metadata: staleTestTester,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.testTester)?.selected ?? false,
      );
      changed = true;
    }

    final staleDebrief = _staleMetadata(
      codebaseDebriefReport?.metadata,
      currentFingerprint,
    );
    if (staleDebrief != null && codebaseDebriefReport != null) {
      codebaseDebriefReport = codebaseDebriefReport!.copyWith(
        metadata: staleDebrief,
      );
      await _reports.saveCodebaseDebriefReport(path, codebaseDebriefReport!);
      _setTabState(
        AppSection.codebaseDebrief,
        metadata: staleDebrief,
        status: ReportReviewStatus.stale,
        selected: _tabState(AppSection.codebaseDebrief)?.selected ?? false,
      );
      changed = true;
    }

    final staleFinal = _staleMetadata(
      finalReport?.metadata,
      currentFingerprint,
    );
    if (staleFinal != null && finalReport != null) {
      finalReport = finalReport!.copyWith(metadata: staleFinal);
      await _reports.saveFinalReport(path, finalReport!);
    }

    if (changed) {
      await _reports.saveTabStates(path, tabStates);
    }
  }

  ReportMetadata? _staleMetadata(
    ReportMetadata? metadata,
    String currentFingerprint,
  ) {
    final previousFingerprint = metadata?.sourceFingerprint;
    if (metadata == null ||
        previousFingerprint == null ||
        previousFingerprint.isEmpty ||
        previousFingerprint == currentFingerprint ||
        metadata.isStale) {
      return null;
    }
    return metadata.copyWith(staleReason: strings.reportStaleReason);
  }

  Map<String, Object?> _reportSnapshots() {
    final snapshots = <String, Object?>{
      if (repoOverview != null) 'repoOverview': repoOverview!.toJson(),
    };
    for (final state in selectedTabStates) {
      if (state.skipped) {
        continue;
      }
      final section = _sectionFromId(state.tabId);
      switch (section) {
        case AppSection.appMap:
          if (appMap != null) {
            snapshots[state.tabId] = appMap!.toJson();
          }
          break;
        case AppSection.frequencyAnalysis:
          if (frequencyAnalysis != null) {
            snapshots[state.tabId] = frequencyAnalysis!.toJson();
          }
          break;
        case AppSection.gitStory:
          if (gitStory != null) {
            snapshots[state.tabId] = gitStory!.toJson();
          }
          break;
        case AppSection.navalBand:
          break;
        case AppSection.mApi:
          if (mApiReport != null) {
            snapshots[state.tabId] = mApiReport!.toJson();
          }
          break;
        case AppSection.testTester:
          if (testTesterReport != null) {
            snapshots[state.tabId] = testTesterReport!.toJson();
          }
          break;
        case AppSection.codebaseDebrief:
          if (codebaseDebriefReport != null) {
            snapshots[state.tabId] = codebaseDebriefReport!.toJson();
          }
          break;
        case AppSection.repoOverview:
        case AppSection.repository:
        case AppSection.finalReport:
        case AppSection.bobMessages:
        case AppSection.commodoreMode:
        case AppSection.settings:
        case null:
          break;
      }
    }
    return snapshots;
  }

  List<String> _collectUncertaintyNotes() {
    return {
      ...?repoOverview?.metadata.uncertaintyNotes,
      ...?repoOverview?.effectiveContent.uncertaintyNotes,
      ...?appMap?.metadata.uncertaintyNotes,
      ...?frequencyAnalysis?.metadata.uncertaintyNotes,
      ...?gitStory?.metadata.uncertaintyNotes,
      ...?navalBandReport?.metadata.uncertaintyNotes,
      ...?navalBandReport?.uncertaintyNotes,
      ...?mApiReport?.metadata.uncertaintyNotes,
      ...?mApiReport?.uncertaintyNotes,
      ...?testTesterReport?.metadata.uncertaintyNotes,
      ...?testTesterReport?.uncertaintyNotes,
      ...?codebaseDebriefReport?.metadata.uncertaintyNotes,
      ...?codebaseDebriefReport?.uncertaintyNotes,
      for (final state in tabStates)
        if (state.metadata.staleReason != null) state.metadata.staleReason!,
    }.toList(growable: false);
  }

  ReportMetadata _metadataForSection(AppSection section) {
    return switch (section) {
      AppSection.repoOverview =>
        repoOverview?.metadata ?? ReportMetadata(generatedAt: DateTime.now()),
      AppSection.appMap =>
        appMap?.metadata ?? ReportMetadata(generatedAt: DateTime.now()),
      AppSection.frequencyAnalysis =>
        frequencyAnalysis?.metadata ??
            ReportMetadata(generatedAt: DateTime.now()),
      AppSection.gitStory =>
        gitStory?.metadata ?? ReportMetadata(generatedAt: DateTime.now()),
      AppSection.navalBand =>
        navalBandReport?.metadata ??
            ReportMetadata(generatedAt: DateTime.now()),
      AppSection.mApi =>
        mApiReport?.metadata ?? ReportMetadata(generatedAt: DateTime.now()),
      AppSection.testTester =>
        testTesterReport?.metadata ??
            ReportMetadata(generatedAt: DateTime.now()),
      AppSection.codebaseDebrief =>
        codebaseDebriefReport?.metadata ??
            ReportMetadata(generatedAt: DateTime.now()),
      _ => ReportMetadata(generatedAt: DateTime.now()),
    };
  }

  void _setTabState(
    AppSection section, {
    required ReportMetadata metadata,
    required ReportReviewStatus status,
    required bool selected,
    bool? skipped,
    String? failureMessage,
  }) {
    final current = _tabState(section);
    final updated = TabConfirmationState(
      tabId: section.id,
      metadata: metadata,
      status: status,
      selected: selected,
      skipped: skipped ?? current?.skipped ?? false,
      failureMessage: failureMessage ?? current?.failureMessage,
    );
    final next = [
      for (final state in tabStates)
        if (state.tabId != section.id) state,
      updated,
    ];
    next.sort((a, b) {
      final aIndex = AppSection.values.indexWhere(
        (section) => section.id == a.tabId,
      );
      final bIndex = AppSection.values.indexWhere(
        (section) => section.id == b.tabId,
      );
      return aIndex.compareTo(bIndex);
    });
    tabStates = next;
  }

  TabConfirmationState? _tabState(AppSection section) {
    return tabStates.where((state) => state.tabId == section.id).firstOrNull;
  }

  AppSection? _sectionFromId(String id) {
    return AppSection.values.where((section) => section.id == id).firstOrNull;
  }

  Future<void> _refreshGeneratedGitignoreOffer(String path) async {
    if (await _hasGeneratedFilesIgnoreRule(path)) {
      generatedGitignoreOfferPending = false;
      generatedGitignoreOfferPath = null;
      return;
    }
    generatedGitignoreOfferPending = true;
    generatedGitignoreOfferPath = path;
  }

  Future<bool> _hasGeneratedFilesIgnoreRule(String path) async {
    final file = File('$path/.gitignore');
    if (!await file.exists()) {
      return false;
    }
    final lines = await file.readAsLines();
    return lines.any((line) {
      final trimmed = line.trim();
      return trimmed == generatedReportsIgnorePattern ||
          trimmed ==
              generatedReportsIgnorePattern.substring(
                0,
                generatedReportsIgnorePattern.length - 1,
              ) ||
          trimmed == '/$generatedReportsIgnorePattern' ||
          trimmed ==
              '/${generatedReportsIgnorePattern.substring(0, generatedReportsIgnorePattern.length - 1)}';
    });
  }

  Future<void> _appendGeneratedFilesIgnoreRule(String path) async {
    if (await _hasGeneratedFilesIgnoreRule(path)) {
      return;
    }
    final file = File('$path/.gitignore');
    final exists = await file.exists();
    final current = exists ? await file.readAsString() : '';
    final buffer = StringBuffer(current);
    if (current.isNotEmpty && !current.endsWith('\n')) {
      buffer.writeln();
    }
    if (current.trim().isNotEmpty) {
      buffer.writeln();
    }
    buffer
      ..writeln('# Codebase Captain generated reports')
      ..writeln(generatedReportsIgnorePattern);
    await file.writeAsString(buffer.toString());
  }

  Future<void> _runWithBobActivityIf(
    bool active,
    String message,
    AsyncCallback action,
  ) async {
    if (!active) {
      await _run(message, action);
      return;
    }
    await _runWithBobActivity(message, action);
  }

  Future<void> _runWithBobActivity(String message, AsyncCallback action) async {
    await _withBobActivity(() => _run(message, action));
  }

  Future<T> _withBobActivity<T>(Future<T> Function() action) async {
    _bobActivityDepth += 1;
    if (_bobActivityDepth == 1) {
      isBobBusy = true;
      notifyListeners();
    }
    try {
      return await action();
    } finally {
      _bobActivityDepth = max(0, _bobActivityDepth - 1);
      if (_bobActivityDepth == 0) {
        isBobBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _run(String message, AsyncCallback action) async {
    isBusy = true;
    busyMessage = message;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
    } on AnalysisException catch (error) {
      errorMessage = error.message;
    } on Object catch (error) {
      errorMessage = error.toString();
    } finally {
      isBusy = false;
      busyMessage = null;
      notifyListeners();
    }
  }
}
