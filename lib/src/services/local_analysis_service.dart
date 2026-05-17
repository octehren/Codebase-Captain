import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/app_map.dart';
import '../models/bob_models.dart';
import '../models/codebase_debrief.dart';
import '../models/final_report.dart';
import '../models/frequency_analysis.dart';
import '../models/git_story.dart';
import '../models/m_api.dart';
import '../models/naval_band.dart';
import '../models/repo_overview.dart';
import '../models/report_metadata.dart';
import '../models/tab_state.dart';
import '../models/test_tester.dart';
import 'bob_client.dart';
import 'report_repository.dart';

class LocalAnalysisService {
  LocalAnalysisService({
    required ReportRepository reports,
    required BobClient bobClient,
  }) : _reports = reports,
       _bobClient = bobClient;

  final ReportRepository _reports;
  final BobClient _bobClient;

  static const Set<String> ignoredFolders = {
    '.git',
    'node_modules',
    'build',
    'dist',
    '.dart_tool',
    'target',
    'vendor',
    '.venv',
    'venv',
    '__pycache__',
    '.codebase_captain',
  };

  Future<String> sourceFingerprint(String repositoryPath) {
    return _sourceFingerprint(repositoryPath);
  }

  Future<RepoOverviewReport> generateRepoOverview(String repositoryPath) async {
    final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
    final agentsGuidance = hasAgentsMd
        ? '\n\nIMPORTANT: AGENTS.md exists in this repository. Use it as authoritative guidance about the project\'s architecture, conventions, and development practices.'
        : '\n\nNote: No AGENTS.md file found in this repository. Analysis will proceed without project-specific guidance.';

    final prompt =
        '''
Analyze this repository and return strict JSON with this schema:
{
  "classificationLabel": "short label",
  "overview": "1 to 8 sentences",
  "mainFeatures": ["each item 1 to 6 sentences"],
  "mainRequirements": ["each item 1 to 6 sentences"],
  "uncertaintyNotes": ["facts you could not determine confidently"]
}$agentsGuidance
''';

    final result = await _bobClient.runPrompt(
      BobPromptRequest(
        prompt: prompt,
        repositoryPath: repositoryPath,
        label: 'Repo overview',
        mode: 'ask',
        expectJson: true,
        timeout: const Duration(seconds: 90),
      ),
    );

    if (!result.success || result.json == null) {
      throw AnalysisException(
        result.errorMessage ??
            'Bob did not return a valid repository overview.',
      );
    }

    final content = RepoOverviewContent.fromJson(result.json!);
    final fingerprint = await _sourceFingerprint(repositoryPath);
    final report = RepoOverviewReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.bob,
        uncertaintyNotes: content.uncertaintyNotes,
        sourceFingerprint: fingerprint,
      ),
      generated: content,
    );
    await _reports.saveRepoOverview(repositoryPath, report);
    return report;
  }

  Future<RepoOverviewReport> confirmRepoOverview({
    required String repositoryPath,
    required RepoOverviewReport current,
    required RepoOverviewContent confirmedContent,
  }) async {
    final report = current.copyWith(
      confirmed: confirmedContent,
      metadata: current.metadata.copyWith(
        lastReviewedAt: DateTime.now(),
        confirmedAt: DateTime.now(),
        confirmedByUser: true,
        source: ReportSource.userEdited,
        uncertaintyNotes: confirmedContent.uncertaintyNotes,
      ),
    );
    await _reports.saveRepoOverview(repositoryPath, report);
    return report;
  }

  Future<AppMapReport> generateAppMap(String repositoryPath) async {
    final root = Directory(repositoryPath);
    final items = <AppMapItem>[];
    if (!await root.exists()) {
      throw AnalysisException('Repository folder does not exist.');
    }

    await for (final entity in root.list(recursive: true, followLinks: false)) {
      final relative = _relativePath(repositoryPath, entity.path);
      if (relative.isEmpty || _isIgnoredPath(relative)) {
        continue;
      }
      final type = await _classifyEntity(entity, relative);
      items.add(
        AppMapItem(
          path: relative,
          type: type,
          briefSummary: _briefSummary(relative, type),
          broadSummary: _broadSummary(relative, type),
          uncertaintyNotes: type == AppMapItemType.genericFile
              ? const [
                  'Local heuristics could not classify this file confidently.',
                ]
              : const [],
        ),
      );
    }

    items.sort((a, b) {
      if (a.isFolder != b.isFolder) {
        return a.isFolder ? -1 : 1;
      }
      return a.path.compareTo(b.path);
    });

    final report = AppMapReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        uncertaintyNotes: const [
          'App map classification uses local heuristics unless a file summary is explicitly Bob-enriched.',
        ],
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
      ),
      items: items,
    );
    await _reports.saveAppMap(repositoryPath, report);
    return report;
  }

  Future<AppMapReport> enrichAppMapItem({
    required String repositoryPath,
    required AppMapReport report,
    required AppMapItem item,
    RepoOverviewContent? confirmedOverview,
  }) async {
    if (item.isFolder) {
      return report;
    }
    final file = File('$repositoryPath/${item.path}');
    if (!await file.exists()) {
      throw AnalysisException('The selected file no longer exists.');
    }

    final cache = Map<String, Object?>.from(
      await _reports.loadSummaryCache(repositoryPath),
    );
    final modifiedMillis = (await file.stat()).modified.millisecondsSinceEpoch;
    final cacheKey = '${item.path}::$modifiedMillis';
    final cached = cache[cacheKey];
    AppMapItem enriched;
    if (cached is Map<String, Object?>) {
      enriched = item.copyWith(
        briefSummary: cached['briefSummary'] as String? ?? item.briefSummary,
        broadSummary: cached['broadSummary'] as String? ?? item.broadSummary,
        uncertaintyNotes: _stringList(cached['uncertaintyNotes']),
      );
    } else {
      final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
      final agentsGuidance = hasAgentsMd
          ? '\n\nIMPORTANT: AGENTS.md exists in this repository. Respect its architectural guidance and naming conventions.'
          : '';
      final contents = await _readLimited(file, maxBytes: 12000);
      final prompt =
          '''
Analyze this file and return strict JSON:
{
  "briefSummary": "max 2 sentences",
  "broadSummary": "longer but concise summary",
  "uncertaintyNotes": ["facts you cannot determine confidently"]
}

Repository context:
${confirmedOverview?.toJson() ?? const {}}

File: ${item.path}
Type: ${item.type.key}
Content:
${contents.replaceAll('```', "'''")}$agentsGuidance
''';
      final result = await _bobClient.runPrompt(
        BobPromptRequest(
          prompt: prompt,
          repositoryPath: repositoryPath,
          label: 'App map item summary',
          mode: 'ask',
          expectJson: true,
          timeout: const Duration(seconds: 60),
        ),
      );
      if (!result.success || result.json == null) {
        throw AnalysisException(
          result.errorMessage ?? 'Bob could not enrich this file summary.',
        );
      }
      enriched = item.copyWith(
        briefSummary:
            result.json!['briefSummary'] as String? ?? item.briefSummary,
        broadSummary:
            result.json!['broadSummary'] as String? ?? item.broadSummary,
        uncertaintyNotes: _stringList(result.json!['uncertaintyNotes']),
      );
      cache[cacheKey] = {
        'briefSummary': enriched.briefSummary,
        'broadSummary': enriched.broadSummary,
        'uncertaintyNotes': enriched.uncertaintyNotes,
      };
      await _reports.saveSummaryCache(repositoryPath, cache);
    }

    final updatedItems = report.items
        .map((candidate) => candidate.path == item.path ? enriched : candidate)
        .toList(growable: false);
    final updatedReport = AppMapReport(
      metadata: report.metadata.copyWith(
        lastReviewedAt: DateTime.now(),
        source: ReportSource.mixed,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
        clearStaleReason: true,
      ),
      items: updatedItems,
    );
    await _reports.saveAppMap(repositoryPath, updatedReport);
    return updatedReport;
  }

  Future<FrequencyAnalysisReport> generateFrequencyAnalysis(
    String repositoryPath,
  ) async {
    final sourceFiles = await _sourceFiles(repositoryPath);
    final directInternal = <String, Set<String>>{};
    final graph = <String, Set<String>>{};
    final thirdPartyReferencers = <String, Set<String>>{};
    final usedThirdParty = <String>{};

    for (final file in sourceFiles) {
      final relative = _relativePath(repositoryPath, file.path);
      final contents = await _readLimited(file, maxBytes: 250000);
      final imports = _parseImports(relative, contents);
      graph.putIfAbsent(relative, () => <String>{});
      for (final import in imports) {
        final resolved = _resolveInternalImport(
          relative,
          import,
          sourceFiles,
          repositoryPath,
        );
        if (resolved != null) {
          directInternal.putIfAbsent(resolved, () => <String>{}).add(relative);
          graph[relative]!.add(resolved);
        } else {
          final packageName = _packageName(import);
          if (packageName != null && packageName.isNotEmpty) {
            thirdPartyReferencers
                .putIfAbsent(packageName, () => <String>{})
                .add(relative);
            usedThirdParty.add(packageName);
          }
        }
      }
    }

    final indirectReferencers = _indirectReferencers(graph);
    final entries = <FrequencyEntry>[];
    for (final file in sourceFiles) {
      final relative = _relativePath(repositoryPath, file.path);
      final direct = _sortedList(directInternal[relative] ?? const <String>{});
      final indirect = _sortedList(
        indirectReferencers[relative] ?? const <String>{},
      );
      entries.add(
        FrequencyEntry(
          identifier: relative,
          directReuseCount: direct.length,
          indirectReuseCount: indirect.length,
          classification: DependencyClassification.internal,
          directReferencers: direct,
          indirectReferencers: indirect,
        ),
      );
    }
    for (final packageName in thirdPartyReferencers.keys) {
      final direct = _sortedList(thirdPartyReferencers[packageName]!);
      entries.add(
        FrequencyEntry(
          identifier: packageName,
          directReuseCount: direct.length,
          indirectReuseCount: 0,
          classification: DependencyClassification.thirdParty,
          directReferencers: direct,
        ),
      );
    }

    final declaredDependencies = await _declaredDependencies(repositoryPath);
    for (final dependency in declaredDependencies.difference(usedThirdParty)) {
      entries.add(
        FrequencyEntry(
          identifier: dependency,
          directReuseCount: 0,
          indirectReuseCount: 0,
          classification: DependencyClassification.thirdParty,
          suspectedUnusedDeclaredDependency: true,
        ),
      );
    }

    entries.sort((a, b) {
      final totalCompare = b.totalReuseCount.compareTo(a.totalReuseCount);
      if (totalCompare != 0) {
        return totalCompare;
      }
      return a.identifier.compareTo(b.identifier);
    });

    final report = FrequencyAnalysisReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        uncertaintyNotes: const [
          'Unused dependency detection is suspected only; dynamic imports and framework conventions can hide real usage.',
        ],
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
      ),
      entries: entries,
    );
    await _reports.saveFrequencyAnalysis(repositoryPath, report);
    return report;
  }

  Future<GitStoryReport> generateGitStory(String repositoryPath) async {
    final isGit =
        await Directory('$repositoryPath/.git').exists() ||
        (await _git(repositoryPath, [
              'rev-parse',
              '--is-inside-work-tree',
            ])).trim() ==
            'true';
    if (!isGit) {
      final report = GitStoryReport(
        metadata: ReportMetadata(
          generatedAt: DateTime.now(),
          source: ReportSource.localAnalysis,
          uncertaintyNotes: const ['This folder is not a Git repository.'],
          sourceFingerprint: await _sourceFingerprint(repositoryPath),
        ),
        defaultBranch: '',
        branches: const [],
        growthCommits: const [],
      );
      await _reports.saveGitStory(repositoryPath, report);
      return report;
    }

    final defaultBranch = await _defaultBranch(repositoryPath);
    final branches = await _branches(repositoryPath, defaultBranch);
    final growthCommits = await _growthCommits(repositoryPath);
    final report = GitStoryReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
      ),
      defaultBranch: defaultBranch,
      branches: branches,
      growthCommits: growthCommits,
    );
    await _reports.saveGitStory(repositoryPath, report);
    return report;
  }

  Future<NavalBandReport> generateNavalBandReport(String repositoryPath) async {
    final root = Directory(repositoryPath);
    if (!await root.exists()) {
      throw AnalysisException('Repository folder does not exist.');
    }

    final hasAppFrameworkDependency = await _declaresPythonDependency(
      repositoryPath,
      'fastapi',
    );
    final hasUvicornDependency = await _declaresPythonDependency(
      repositoryPath,
      'uvicorn',
    );
    final entrypoints = <NavalBandEntrypoint>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = _relativePath(repositoryPath, entity.path);
      if (_isIgnoredPath(relative) || _extension(relative) != '.py') {
        continue;
      }
      final contents = await _readLimited(entity, maxBytes: 200000);
      entrypoints.addAll(
        _pythonAsgiEntrypoints(
          repositoryPath,
          relative,
          contents,
          hasAppFrameworkDependency: hasAppFrameworkDependency,
          hasUvicornDependency: hasUvicornDependency,
        ),
      );
    }

    entrypoints.sort((a, b) {
      final confidenceCompare = b.confidence.compareTo(a.confidence);
      if (confidenceCompare != 0) {
        return confidenceCompare;
      }
      return a.label.compareTo(b.label);
    });

    final uncertaintyNotes = entrypoints.isEmpty
        ? const [
            'No launchable Python app object was detected using local static analysis.',
          ]
        : const [
            'Naval Band uses local static heuristics to find app objects and startup commands.',
          ];
    final report = NavalBandReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        uncertaintyNotes: uncertaintyNotes,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
      ),
      entrypoints: entrypoints,
      uncertaintyNotes: uncertaintyNotes,
    );
    await _reports.saveNavalBandReport(repositoryPath, report);
    return report;
  }

  Future<MApiReport> generateMApiReport(
    String repositoryPath, {
    bool enrichWithBob = false,
  }) async {
    final files = await _analysisFiles(repositoryPath);
    final routes = <MApiRoute>[];
    final outboundRequests = <MApiOutboundRequest>[];
    for (final file in files) {
      final relative = _relativePath(repositoryPath, file.path);
      final contents = await _readLimited(file, maxBytes: 300000);
      routes.addAll(_extractRoutes(relative, contents));
      outboundRequests.addAll(_extractOutboundRequests(relative, contents));
    }

    final existingOpenApiFiles = await _existingOpenApiFiles(repositoryPath);
    final openApiDraft = _openApiDraft(routes);
    final generatedOpenApiPath = existingOpenApiFiles.isEmpty
        ? await _reports.saveMApiOpenApiDraft(repositoryPath, openApiDraft)
        : null;
    var report = MApiReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
        uncertaintyNotes: const [
          'Route and outbound request detection uses static heuristics. Dynamic framework registration may be missed.',
        ],
      ),
      routes: routes,
      outboundRequests: outboundRequests,
      existingOpenApiFiles: existingOpenApiFiles,
      generatedOpenApiPath: generatedOpenApiPath,
      openApiDraft: openApiDraft,
      uncertaintyNotes: const [
        'Bob enrichment may classify only routes found locally; suspected routes are intentionally not invented.',
      ],
    );
    if (enrichWithBob && routes.isNotEmpty) {
      report = await _enrichMApiReport(repositoryPath, report);
    }
    await _reports.saveMApiReport(repositoryPath, report);
    return report;
  }

  Future<TestTesterReport> generateTestTesterReport(
    String repositoryPath, {
    List<String> confirmedRequirements = const [],
    bool enrichWithBob = false,
  }) async {
    final allFiles = await _analysisFiles(repositoryPath);
    final testFiles =
        allFiles
            .map((file) => _relativePath(repositoryPath, file.path))
            .where(_isTestPath)
            .toList(growable: false)
          ..sort();
    final frameworks = <String>{};
    final findings = <TestFinding>[];
    for (final relative in testFiles) {
      final file = File('$repositoryPath/$relative');
      final contents = await _readLimited(file, maxBytes: 120000);
      frameworks.addAll(_detectTestFrameworks(relative, contents));
      for (final finding in _testFileFindings(relative, contents)) {
        findings.add(finding.copyWith(hidden: false));
      }
    }
    if (testFiles.isEmpty) {
      findings.add(
        const TestFinding(
          id: 'tests:none',
          category: 'existence',
          message: 'No local test files were detected.',
          confidence: 0.9,
        ),
      );
    }

    final coverage = await _coverage(repositoryPath, testFiles, allFiles);
    final missingCoverage = confirmedRequirements
        .where(
          (requirement) => !_requirementAppearsTested(requirement, testFiles),
        )
        .take(8)
        .map(
          (requirement) =>
              'No obvious test references requirement: $requirement',
        )
        .toList(growable: false);
    final localGrade = _testGrade(
      coverage.percent,
      coverage.isMeasured,
      testFiles.length,
      findings.length,
    );
    var report = TestTesterReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
        uncertaintyNotes: [
          if (!coverage.isMeasured)
            'Coverage is estimated because no supported coverage report was found.',
          'Local test quality analysis focuses on test files and avoids grading implementation code.',
        ],
      ),
      grade: localGrade,
      coveragePercent: coverage.percent,
      coverageIsMeasured: coverage.isMeasured,
      summary: testFiles.isEmpty
          ? 'No test codebase was detected.'
          : 'Detected ${testFiles.length} test file${testFiles.length == 1 ? '' : 's'} across ${frameworks.length} framework signal${frameworks.length == 1 ? '' : 's'}.',
      testFiles: testFiles,
      frameworks: frameworks.toList(growable: false)..sort(),
      findings: findings,
      strengths: [
        if (testFiles.isNotEmpty) 'Local test files are present.',
        if (coverage.isMeasured) 'Measured coverage data was found.',
      ],
      weaknesses: [
        if (testFiles.isEmpty) 'No tests were detected.',
        if (!coverage.isMeasured) 'Coverage is estimated rather than measured.',
      ],
      flakyTestRisks: findings
          .where((finding) => finding.category == 'flakiness')
          .map((finding) => finding.message)
          .toList(growable: false),
      sideEffectRisks: findings
          .where((finding) => finding.category == 'side_effects')
          .map((finding) => finding.message)
          .toList(growable: false),
      mockQualityFindings: findings
          .where((finding) => finding.category == 'mocks')
          .map((finding) => finding.message)
          .toList(growable: false),
      missingCoverageAreas: missingCoverage,
      uncertaintyNotes: [
        if (!coverage.isMeasured)
          'Estimated coverage is based on test/source file ratios, not execution.',
      ],
    );
    if (enrichWithBob) {
      report = await _enrichTestTesterReport(
        repositoryPath,
        report,
        confirmedRequirements,
      );
    }
    await _reports.saveTestTesterReport(repositoryPath, report);
    return report;
  }

  Future<CodebaseDebriefReport> generateCodebaseDebriefReport(
    String repositoryPath, {
    bool enrichWithBob = false,
  }) async {
    final files = (await _analysisFiles(repositoryPath))
        .where((file) => !_isTestPath(_relativePath(repositoryPath, file.path)))
        .toList(growable: false);
    final critical = <DebriefFinding>[];
    final important = <DebriefFinding>[];
    final minor = <DebriefFinding>[];
    final refactors = <DebriefFinding>[];
    final redundancies = <DebriefFinding>[];
    final twelveFactor = <DebriefFinding>[];

    for (final file in files) {
      final relative = _relativePath(repositoryPath, file.path);
      final contents = await _readLimited(file, maxBytes: 300000);
      final lines = contents.split('\n');
      if (_containsSecret(contents)) {
        critical.add(
          _debriefFinding(
            'secret',
            relative,
            'Hardcoded secret-like value',
            'A credential-like key or password assignment was detected.',
            0.72,
          ),
        );
      }
      if (RegExp(r'\b(eval|exec)\s*\(').hasMatch(contents)) {
        critical.add(
          _debriefFinding(
            'unsafe_eval',
            relative,
            'Unsafe dynamic execution',
            'eval/exec-style dynamic execution appears in implementation code.',
            0.78,
          ),
        );
      }
      if (RegExp(
        r'https?://(localhost|127\.0\.0\.1|0\.0\.0\.0|dev\.|staging\.)',
      ).hasMatch(contents)) {
        important.add(
          _debriefFinding(
            'hardcoded_url',
            relative,
            'Hardcoded environment URL',
            'Environment-specific URL literals should usually come from configuration.',
            0.7,
          ),
        );
      }
      if (_hasBroadExceptionSwallow(contents)) {
        important.add(
          _debriefFinding(
            'broad_exception',
            relative,
            'Broad exception swallowing',
            'A broad catch/except block appears to swallow errors or handle them weakly.',
            0.66,
          ),
        );
      }
      if (_extension(relative) == '.py' &&
          RegExp(r'def\s+\w+\([^)]*=\s*(\[\]|\{\})').hasMatch(contents)) {
        important.add(
          _debriefFinding(
            'mutable_default',
            relative,
            'Python mutable default argument',
            'A function uses a list or map literal as a default argument.',
            0.88,
          ),
        );
      }
      final todoCount = RegExp(
        r'\b(TODO|FIXME|HACK)\b',
        caseSensitive: false,
      ).allMatches(contents).length;
      if (todoCount >= 2) {
        minor.add(
          _debriefFinding(
            'todo_hotspot',
            relative,
            'TODO/FIXME hotspot',
            '$todoCount TODO/FIXME/HACK markers were detected.',
            0.74,
          ),
        );
      }
      if (lines.length > 500) {
        refactors.add(
          _debriefFinding(
            'large_file',
            relative,
            'Large implementation file',
            'This file has ${lines.length} lines and may be a refactor candidate.',
            0.62,
          ),
        );
      }
      final duplicateLiterals = _duplicatedLiterals(contents);
      if (duplicateLiterals.isNotEmpty) {
        redundancies.add(
          _debriefFinding(
            'duplicated_literals',
            relative,
            'Duplicated literals',
            'Repeated literals suggest possible configuration or helper extraction: ${duplicateLiterals.take(3).join(', ')}.',
            0.58,
          ),
        );
      }
      if (_hasTopLevelMutableState(relative, contents)) {
        important.add(
          _debriefFinding(
            'global_mutable_state',
            relative,
            'Global mutable state',
            'Top-level mutable state was detected in implementation code.',
            0.58,
          ),
        );
      }
    }

    if (!await _hasDependencyManifest(repositoryPath)) {
      twelveFactor.add(
        const DebriefFinding(
          id: '12factor:dependencies',
          category: '12-factor',
          title: 'Factor II dependencies',
          message: 'No common dependency manifest was detected.',
          confidence: 0.62,
        ),
      );
    }
    if (await File('$repositoryPath/.env').exists()) {
      twelveFactor.add(
        const DebriefFinding(
          id: '12factor:config',
          category: '12-factor',
          title: 'Factor III config',
          message:
              '.env exists in the repository root; verify secrets are not committed.',
          confidence: 0.7,
        ),
      );
    }
    if (!_hasLogAsEventStream(files, repositoryPath)) {
      twelveFactor.add(
        const DebriefFinding(
          id: '12factor:logs',
          category: '12-factor',
          title: 'Factor XI logs',
          message: 'No obvious stdout/stderr logging signal was found.',
          confidence: 0.42,
        ),
      );
    }

    final issueCount =
        critical.length + important.length + minor.length + twelveFactor.length;
    var report = CodebaseDebriefReport(
      metadata: ReportMetadata(
        generatedAt: DateTime.now(),
        source: ReportSource.localAnalysis,
        sourceFingerprint: await _sourceFingerprint(repositoryPath),
        uncertaintyNotes: const [
          'Codebase Debrief uses best-effort static heuristics and marks weak signals with lower confidence.',
          'Test files are excluded from this grade input.',
        ],
      ),
      grade: _debriefGrade(critical.length, important.length, issueCount),
      summary: issueCount == 0
          ? 'No major implementation risk signals were detected locally.'
          : 'Detected $issueCount implementation risk signal${issueCount == 1 ? '' : 's'} across local heuristics.',
      criticalFindings: critical,
      importantFindings: important,
      minorFindings: minor,
      refactorOpportunities: refactors,
      redundancyFindings: redundancies,
      twelveFactorFindings: twelveFactor,
      uncertaintyNotes: const [
        'Findings are candidates for review, not proof of defects.',
      ],
    );
    if (enrichWithBob) {
      report = await _enrichCodebaseDebriefReport(repositoryPath, report);
    }
    await _reports.saveCodebaseDebriefReport(repositoryPath, report);
    return report;
  }

  Future<FinalReport> refineFinalReport({
    required String repositoryPath,
    required FinalReport current,
    required RepoOverviewReport? repoOverview,
    required AppMapReport? appMap,
    required FrequencyAnalysisReport? frequencyAnalysis,
    required GitStoryReport? gitStory,
    required List<TabConfirmationState> tabStates,
  }) async {
    final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
    final agentsGuidance = hasAgentsMd
        ? '\n\nIMPORTANT: AGENTS.md was present in this repository. Its guidance should be reflected in the preserved confirmed content.'
        : '';
    final overviewContent = repoOverview?.confirmed ?? repoOverview?.generated;
    final payload = <String, Object?>{
      'confirmedRepoOverview': overviewContent?.toJson(),
      'confirmedMainFeatures': overviewContent?.mainFeatures ?? const [],
      'confirmedMainRequirements':
          overviewContent?.mainRequirements ?? const [],
      'frequencyAnalysis': frequencyAnalysis?.toJson(),
      'gitStory': gitStory?.toJson(),
      'confirmedOrReviewedTabOutputs': current.reportSnapshots,
      'tabStates': tabStates.map((state) => state.toJson()).toList(),
      'userEdits': current.userEdits,
      'uncertaintyNotes': current.uncertaintyNotes,
    };
    final inputFingerprint = _stableFingerprint(jsonEncode(payload));
    final cached = current.refinements
        .where((pass) => pass.inputFingerprint == inputFingerprint)
        .firstOrNull;
    if (cached != null) {
      return current;
    }

    final prompt =
        '''
Refine the confirmed Codebase Captain report using only the supplied evidence.
Preserve user-confirmed content. Improve insights, prioritization, and wording without discarding confirmed facts.
Do not invent routes, requirements, features, or code behavior. Mark uncertainty.
Return strict JSON:
{
  "improvedInsights": ["actionable insight, grounded in supplied evidence"],
  "preservedConfirmedContent": ["confirmed content that remains important"],
  "uncertaintyNotes": ["facts that remain uncertain"]
}

Evidence:
${const JsonEncoder.withIndent('  ').convert(payload)}$agentsGuidance
''';

    final result = await _bobClient.runPrompt(
      BobPromptRequest(
        prompt: prompt,
        repositoryPath: repositoryPath,
        label: 'Final report refinement',
        mode: 'ask',
        expectJson: true,
        timeout: const Duration(seconds: 90),
      ),
    );

    if (!result.success || result.json == null) {
      throw AnalysisException(
        result.errorMessage ?? 'Bob did not return a valid refinement.',
      );
    }
    if (!_hasStringList(result.json!, 'improvedInsights') ||
        !_hasStringList(result.json!, 'preservedConfirmedContent') ||
        !_hasStringList(result.json!, 'uncertaintyNotes')) {
      throw AnalysisException(
        'Bob returned refinement JSON with missing or invalid fields.',
      );
    }

    final now = DateTime.now();
    final nextVersion = current.metadata.version + 1;
    final pass = ReportRefinementPass.fromBobJson(
      version: nextVersion,
      refinedAt: now,
      inputFingerprint: inputFingerprint,
      json: result.json!,
    );
    final updated = current.copyWith(
      metadata: current.metadata.copyWith(
        version: nextVersion,
        refinedAt: now,
        source: ReportSource.mixed,
        uncertaintyNotes: [
          ...current.metadata.uncertaintyNotes,
          ...pass.uncertaintyNotes,
        ],
      ),
      uncertaintyNotes: [...current.uncertaintyNotes, ...pass.uncertaintyNotes],
      refinements: [...current.refinements, pass],
    );
    await _reports.saveFinalReport(repositoryPath, updated);
    return updated;
  }

  Future<MApiReport> _enrichMApiReport(
    String repositoryPath,
    MApiReport report,
  ) async {
    final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
    final agentsGuidance = hasAgentsMd
        ? '\n\nIMPORTANT: AGENTS.md exists in this repository. Respect its security guidelines and architectural patterns.'
        : '';
    final prompt =
        '''
Classify only the routes in this local extraction. Do not invent routes.
Return strict JSON:
{
  "routes": [
    {
      "id": "matching route id",
      "exposure": "fully_public | requires_auth | requires_auth_and_role_or_hierarchy | private_internal | unknown",
      "authNotes": "short note",
      "needsStrongerAuthorization": false,
      "confidence": 0.0,
      "evidence": ["evidence from local route data"],
      "uncertaintyNotes": ["uncertainty"]
    }
  ],
  "uncertaintyNotes": ["overall uncertainty"]
}

Routes:
${const JsonEncoder.withIndent(' ').convert(report.routes.map((route) => route.toJson()).toList())}$agentsGuidance
''';
    final result = await _bobClient.runPrompt(
      BobPromptRequest(
        prompt: prompt,
        repositoryPath: repositoryPath,
        label: 'M-API route enrichment',
        mode: 'ask',
        expectJson: true,
        timeout: const Duration(seconds: 90),
      ),
    );
    if (!result.success || result.json == null) {
      return report;
    }
    final rawRoutes = result.json!['routes'];
    if (rawRoutes is! List) {
      return report;
    }
    final enrichedById = <String, Map<String, Object?>>{};
    for (final raw in rawRoutes.whereType<Map<String, Object?>>()) {
      final id = raw['id'] as String?;
      if (id != null && id.isNotEmpty) {
        enrichedById[id] = raw;
      }
    }
    return report.copyWith(
      metadata: report.metadata.copyWith(source: ReportSource.mixed),
      routes: report.routes
          .map((route) {
            final enriched = enrichedById[route.id];
            if (enriched == null || route.userEdited) {
              return route;
            }
            return route.copyWith(
              exposure: ApiExposureClassification.fromKey(
                enriched['exposure'] as String?,
              ),
              authNotes: enriched['authNotes'] as String? ?? route.authNotes,
              needsStrongerAuthorization:
                  enriched['needsStrongerAuthorization'] == true,
              confidence: _double(
                enriched['confidence'],
                fallback: route.confidence,
              ),
              evidence: _stringList(enriched['evidence']).isEmpty
                  ? route.evidence
                  : _stringList(enriched['evidence']),
              uncertaintyNotes: _stringList(enriched['uncertaintyNotes']),
            );
          })
          .toList(growable: false),
      uncertaintyNotes: [
        ...report.uncertaintyNotes,
        ..._stringList(result.json!['uncertaintyNotes']),
      ],
    );
  }

  Future<TestTesterReport> _enrichTestTesterReport(
    String repositoryPath,
    TestTesterReport report,
    List<String> confirmedRequirements,
  ) async {
    final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
    final agentsGuidance = hasAgentsMd
        ? '\n\nIMPORTANT: AGENTS.md exists in this repository. Respect its testing conventions and architectural patterns.'
        : '';
    final payload = {
      'testFiles': report.testFiles.take(120).toList(),
      'frameworks': report.frameworks,
      'coveragePercent': report.coveragePercent,
      'coverageIsMeasured': report.coverageIsMeasured,
      'localFindings': report.findings
          .map((finding) => finding.toJson())
          .toList(),
      'confirmedRequirements': confirmedRequirements,
    };
    final prompt =
        '''
Grade the test codebase only. Do not let implementation code quality bias the grade.
Return strict JSON:
{
  "grade": "F|D|C|B|A",
  "coveragePercent": 0.0,
  "coverageIsMeasured": false,
  "summary": "1 to 3 sentences",
  "strengths": ["item"],
  "weaknesses": ["item"],
  "flakyTestRisks": ["item"],
  "sideEffectRisks": ["item"],
  "mockQualityFindings": ["item"],
  "missingCoverageAreas": ["item"],
  "uncertaintyNotes": ["item"]
}

Evidence:
${const JsonEncoder.withIndent('  ').convert(payload)}$agentsGuidance
''';
    final result = await _bobClient.runPrompt(
      BobPromptRequest(
        prompt: prompt,
        repositoryPath: repositoryPath,
        label: 'Test Tester grading',
        mode: 'ask',
        expectJson: true,
        timeout: const Duration(seconds: 90),
      ),
    );
    if (!result.success || result.json == null) {
      return report;
    }
    final json = result.json!;
    return report.copyWith(
      metadata: report.metadata.copyWith(
        source: ReportSource.mixed,
        uncertaintyNotes: [
          ...report.metadata.uncertaintyNotes,
          ..._stringList(json['uncertaintyNotes']),
        ],
      ),
      grade: _grade(json['grade'] as String?) ?? report.grade,
      coveragePercent: _double(
        json['coveragePercent'],
        fallback: report.coveragePercent,
      ),
      coverageIsMeasured:
          json['coverageIsMeasured'] == true || report.coverageIsMeasured,
      summary: json['summary'] as String? ?? report.summary,
      strengths: _stringList(json['strengths']).isEmpty
          ? report.strengths
          : _stringList(json['strengths']),
      weaknesses: _stringList(json['weaknesses']).isEmpty
          ? report.weaknesses
          : _stringList(json['weaknesses']),
      flakyTestRisks: _stringList(json['flakyTestRisks']),
      sideEffectRisks: _stringList(json['sideEffectRisks']),
      mockQualityFindings: _stringList(json['mockQualityFindings']),
      missingCoverageAreas: _stringList(json['missingCoverageAreas']).isEmpty
          ? report.missingCoverageAreas
          : _stringList(json['missingCoverageAreas']),
      uncertaintyNotes: [
        ...report.uncertaintyNotes,
        ..._stringList(json['uncertaintyNotes']),
      ],
    );
  }

  Future<CodebaseDebriefReport> _enrichCodebaseDebriefReport(
    String repositoryPath,
    CodebaseDebriefReport report,
  ) async {
    final hasAgentsMd = await File('$repositoryPath/AGENTS.md').exists();
    final agentsGuidance = hasAgentsMd
        ? '\n\nIMPORTANT: AGENTS.md exists in this repository. Respect its architectural patterns and development conventions.'
        : '';
    final payload = {
      'grade': report.grade,
      'summary': report.summary,
      'criticalFindings': report.criticalFindings
          .map((finding) => finding.toJson())
          .toList(),
      'importantFindings': report.importantFindings
          .map((finding) => finding.toJson())
          .toList(),
      'minorFindings': report.minorFindings
          .map((finding) => finding.toJson())
          .toList(),
      'refactorOpportunities': report.refactorOpportunities
          .map((finding) => finding.toJson())
          .toList(),
      'redundancyFindings': report.redundancyFindings
          .map((finding) => finding.toJson())
          .toList(),
      'twelveFactorFindings': report.twelveFactorFindings
          .map((finding) => finding.toJson())
          .toList(),
    };
    final prompt =
        '''
Summarize and prioritize implementation-code risks only. Exclude test-code quality from the grade.
Return strict JSON:
{
  "grade": "F|D|C|B|A",
  "summary": "1 to 3 sentences",
  "criticalFindings": ["item"],
  "importantFindings": ["item"],
  "minorFindings": ["item"],
  "refactorOpportunities": ["item"],
  "redundancyFindings": ["item"],
  "twelveFactorFindings": ["item"],
  "uncertaintyNotes": ["item"]
}

Evidence:
${const JsonEncoder.withIndent('  ').convert(payload)}$agentsGuidance
''';
    final result = await _bobClient.runPrompt(
      BobPromptRequest(
        prompt: prompt,
        repositoryPath: repositoryPath,
        label: 'Codebase Debrief summarization',
        mode: 'ask',
        expectJson: true,
        timeout: const Duration(seconds: 90),
      ),
    );
    if (!result.success || result.json == null) {
      return report;
    }
    final json = result.json!;
    return report.copyWith(
      metadata: report.metadata.copyWith(
        source: ReportSource.mixed,
        uncertaintyNotes: [
          ...report.metadata.uncertaintyNotes,
          ..._stringList(json['uncertaintyNotes']),
        ],
      ),
      grade: _grade(json['grade'] as String?) ?? report.grade,
      summary: json['summary'] as String? ?? report.summary,
      uncertaintyNotes: [
        ...report.uncertaintyNotes,
        ..._stringList(json['uncertaintyNotes']),
      ],
    );
  }

  Future<List<File>> _analysisFiles(String repositoryPath) async {
    final files = <File>[];
    final root = Directory(repositoryPath);
    if (!await root.exists()) {
      return files;
    }
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = _relativePath(repositoryPath, entity.path);
      if (_isIgnoredPath(relative)) {
        continue;
      }
      if (const {
        '.dart',
        '.js',
        '.jsx',
        '.ts',
        '.tsx',
        '.py',
        '.java',
        '.kt',
      }.contains(_extension(relative))) {
        files.add(entity);
      }
    }
    return files;
  }

  List<MApiRoute> _extractRoutes(String relative, String contents) {
    final routes = <MApiRoute>[];
    routes.addAll(_extractJsRoutes(relative, contents));
    routes.addAll(_extractPythonRoutes(relative, contents));
    routes.addAll(_extractDartRoutes(relative, contents));
    final seen = <String>{};
    return [
      for (final route in routes)
        if (seen.add(
          '${route.method}:${route.path}:${route.sourceFile}:${route.line}',
        ))
          route,
    ];
  }

  List<MApiRoute> _extractJsRoutes(String relative, String contents) {
    if (!const {'.js', '.jsx', '.ts', '.tsx'}.contains(_extension(relative))) {
      return const [];
    }
    final routes = <MApiRoute>[];
    final lines = contents.split('\n');
    var controllerPrefix = '';
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final controllerMatch = RegExp(
        r'''@Controller\(\s*['"`]([^'"`]*)['"`]\s*\)''',
      ).firstMatch(line);
      if (controllerMatch != null) {
        controllerPrefix = controllerMatch.group(1) ?? '';
      }
      final express = RegExp(
        r'''\b(?:app|router|server|fastify)\.(get|post|put|patch|delete|options|head|all)\s*\(\s*['"`]([^'"`]+)['"`]\s*(?:,\s*(.*))?''',
        caseSensitive: false,
      ).firstMatch(line);
      if (express != null) {
        final method = express.group(1)!.toUpperCase();
        final path = express.group(2)!;
        final trailing = express.group(3) ?? '';
        routes.add(
          _route(
            method,
            path,
            relative,
            index + 1,
            handler: _lastIdentifier(trailing),
            middleware: _middlewareIdentifiers(trailing),
            confidence: 0.78,
            evidence: [line.trim()],
          ),
        );
      }
      final decorator = RegExp(
        r'''@(Get|Post|Put|Patch|Delete|Options|Head)\(\s*['"`]?([^'"`)]*)['"`]?\s*\)''',
      ).firstMatch(line);
      if (decorator != null) {
        final handlerLine = index + 1 < lines.length ? lines[index + 1] : '';
        routes.add(
          _route(
            decorator.group(1)!.toUpperCase(),
            _joinRoute(controllerPrefix, decorator.group(2) ?? ''),
            relative,
            index + 1,
            handler: _firstFunctionName(handlerLine),
            confidence: 0.7,
            evidence: [line.trim(), handlerLine.trim()],
          ),
        );
      }
    }
    final routeObject = RegExp(
      r'''(?:app|server|fastify)\.route\(\s*\{[\s\S]{0,900}?\bmethod\s*:\s*['"`]([A-Za-z]+)['"`][\s\S]{0,500}?\b(?:url|path)\s*:\s*['"`]([^'"`]+)['"`]''',
      caseSensitive: false,
    );
    for (final match in routeObject.allMatches(contents)) {
      routes.add(
        _route(
          match.group(1)!.toUpperCase(),
          match.group(2)!,
          relative,
          _lineForOffset(contents, match.start),
          confidence: 0.68,
          evidence: [_excerpt(contents.substring(match.start, match.end))],
        ),
      );
    }
    return routes;
  }

  List<MApiRoute> _extractPythonRoutes(String relative, String contents) {
    if (_extension(relative) != '.py') {
      return const [];
    }
    final routes = <MApiRoute>[];
    final lines = contents.split('\n');
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final decorator = RegExp(
        r'''@(?:app|router|bp|blueprint)\.(get|post|put|patch|delete|options|head|route)\(\s*['"]([^'"]+)['"]([^)]*)''',
        caseSensitive: false,
      ).firstMatch(line);
      if (decorator != null) {
        final methodName = decorator.group(1)!.toLowerCase();
        final methods = methodName == 'route'
            ? _pythonMethods(decorator.group(3) ?? '')
            : [methodName.toUpperCase()];
        final handlerLine = index + 1 < lines.length ? lines[index + 1] : '';
        for (final method in methods) {
          routes.add(
            _route(
              method,
              decorator.group(2)!,
              relative,
              index + 1,
              handler: _pythonFunctionName(handlerLine),
              confidence: 0.76,
              evidence: [line.trim(), handlerLine.trim()],
            ),
          );
        }
      }
      final django = RegExp(
        r'''(?:path|re_path)\(\s*['"]([^'"]+)['"]\s*,\s*([A-Za-z0-9_\.]+)''',
      ).firstMatch(line);
      if (django != null) {
        routes.add(
          _route(
            'ANY',
            '/${django.group(1)!}'.replaceAll('//', '/'),
            relative,
            index + 1,
            handler: django.group(2) ?? '',
            confidence: 0.56,
            uncertaintyNotes: const [
              'Django URL patterns do not encode HTTP method locally.',
            ],
            evidence: [line.trim()],
          ),
        );
      }
    }
    return routes;
  }

  List<MApiRoute> _extractDartRoutes(String relative, String contents) {
    if (_extension(relative) != '.dart') {
      return const [];
    }
    final routes = <MApiRoute>[];
    final lines = contents.split('\n');
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final route = RegExp(
        r'''\b(?:router|app)\.(get|post|put|patch|delete|all)\s*\(\s*['"]([^'"]+)['"]''',
        caseSensitive: false,
      ).firstMatch(line);
      if (route != null) {
        routes.add(
          _route(
            route.group(1)!.toUpperCase(),
            route.group(2)!,
            relative,
            index + 1,
            confidence: 0.62,
            evidence: [line.trim()],
          ),
        );
      }
    }
    return routes;
  }

  List<MApiOutboundRequest> _extractOutboundRequests(
    String relative,
    String contents,
  ) {
    final outbound = <MApiOutboundRequest>[];
    final lines = contents.split('\n');
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      void add(String method, String destination, double confidence) {
        outbound.add(
          MApiOutboundRequest(
            id: _id('outbound:$relative:${index + 1}:$destination'),
            destination: destination,
            sourceFile: relative,
            line: index + 1,
            method: method,
            purpose: _outboundPurpose(line),
            confidence: confidence,
            evidence: [line.trim()],
          ),
        );
      }

      final fetch = RegExp(
        r'''fetch\(\s*['"`]([^'"`]+)['"`]''',
      ).firstMatch(line);
      if (fetch != null) {
        add('', fetch.group(1)!, 0.7);
      }
      final axios = RegExp(
        r'''\b(?:axios|client)\.(get|post|put|patch|delete)\(\s*['"`]([^'"`]+)['"`]''',
        caseSensitive: false,
      ).firstMatch(line);
      if (axios != null) {
        add(axios.group(1)!.toUpperCase(), axios.group(2)!, 0.74);
      }
      final python = RegExp(
        r'''\b(?:requests|httpx|aiohttp)\.(get|post|put|patch|delete)\(\s*['"]([^'"]+)['"]''',
        caseSensitive: false,
      ).firstMatch(line);
      if (python != null) {
        add(python.group(1)!.toUpperCase(), python.group(2)!, 0.74);
      }
      final dart = RegExp(
        r'''\b(?:http|dio)\.(get|post|put|patch|delete)\(\s*(?:Uri\.parse\()?['"]([^'"]+)['"]''',
        caseSensitive: false,
      ).firstMatch(line);
      if (dart != null) {
        add(dart.group(1)!.toUpperCase(), dart.group(2)!, 0.7);
      }
    }
    return outbound;
  }

  MApiRoute _route(
    String method,
    String path,
    String sourceFile,
    int line, {
    String handler = '',
    List<String> middleware = const [],
    double confidence = 0.6,
    List<String> evidence = const [],
    List<String> uncertaintyNotes = const [],
  }) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return MApiRoute(
      id: _id('route:$method:$normalizedPath:$sourceFile:$line'),
      method: method,
      path: normalizedPath,
      sourceFile: sourceFile,
      line: line,
      handler: handler,
      middleware: middleware,
      confidence: confidence,
      evidence: evidence,
      uncertaintyNotes: uncertaintyNotes,
    );
  }

  Future<List<String>> _existingOpenApiFiles(String repositoryPath) async {
    final matches = <String>[];
    final root = Directory(repositoryPath);
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = _relativePath(repositoryPath, entity.path);
      if (_isIgnoredPath(relative)) {
        continue;
      }
      final basename = relative.split('/').last.toLowerCase();
      if (basename == 'openapi.json' ||
          basename == 'openapi.yaml' ||
          basename == 'openapi.yml' ||
          basename == 'swagger.json' ||
          basename == 'swagger.yaml' ||
          basename == 'swagger.yml') {
        matches.add(relative);
      }
    }
    matches.sort();
    return matches;
  }

  Map<String, Object?> _openApiDraft(List<MApiRoute> routes) {
    final paths = <String, Object?>{};
    for (final route in routes) {
      final method = route.method == 'ANY' ? 'get' : route.method.toLowerCase();
      final pathItem = Map<String, Object?>.from(
        paths[route.path] as Map<String, Object?>? ?? const {},
      );
      pathItem[method] = {
        'summary': 'Draft ${route.method} ${route.path}',
        'description':
            'Draft generated from static route detection. Review before publishing.',
        'x-codebase-captain-draft': true,
        'x-source-file': route.sourceFile,
        'x-source-line': route.line,
        'responses': {
          '200': {
            'description': 'Success response shape was not inferred.',
            'content': {
              'application/json': {
                'example': {'draft': true},
              },
            },
          },
          '400': {
            'description': 'Error response shape was not inferred.',
            'content': {
              'application/json': {
                'example': {'error': 'Draft error example'},
              },
            },
          },
        },
      };
      paths[route.path] = pathItem;
    }
    return {
      'openapi': '3.0.3',
      'info': {
        'title': 'Codebase Captain Draft API',
        'version': '0.1.0',
        'description': 'Generated draft. Incomplete sections are marked draft.',
      },
      'paths': paths,
      'x-codebase-captain-draft': true,
    };
  }

  List<String> _detectTestFrameworks(String relative, String contents) {
    final frameworks = <String>[];
    final lower = contents.toLowerCase();
    if (relative.endsWith('_test.dart') || lower.contains('flutter_test')) {
      frameworks.add('Dart/Flutter test');
    }
    if (lower.contains('jest') || lower.contains('describe(')) {
      frameworks.add('Jest/Mocha-style');
    }
    if (lower.contains('vitest') || lower.contains('vi.')) {
      frameworks.add('Vitest');
    }
    if (lower.contains('pytest') || relative.contains('test_')) {
      frameworks.add('Pytest');
    }
    if (lower.contains('unittest')) {
      frameworks.add('unittest');
    }
    if (lower.contains('junit') || lower.contains('@test')) {
      frameworks.add('JUnit-style');
    }
    return frameworks;
  }

  List<TestFinding> _testFileFindings(String relative, String contents) {
    final findings = <TestFinding>[];
    void add(String category, String message, double confidence) {
      findings.add(
        TestFinding(
          id: _id('test:$category:$relative:${findings.length}'),
          category: category,
          message: message,
          sourceFile: relative,
          confidence: confidence,
        ),
      );
    }

    if (RegExp(
      r'\b(fetch|axios|requests\.|httpx\.|Socket|HttpClient)\b',
    ).hasMatch(contents)) {
      add(
        'side_effects',
        'Test appears to use real network/client APIs.',
        0.62,
      );
    }
    if (RegExp(
      r'\b(File|Directory|open\(|writeFile|readFile)\b',
    ).hasMatch(contents)) {
      add('side_effects', 'Test appears to touch the real filesystem.', 0.56);
    }
    if (RegExp(
      r'\b(DateTime\.now|new Date\(|time\.time|Random\(|Math\.random)',
    ).hasMatch(contents)) {
      add('flakiness', 'Test uses time or randomness directly.', 0.6);
    }
    if (RegExp(
      r'\b(sleep|delay|Timer|setTimeout|setInterval)\b',
    ).hasMatch(contents)) {
      add('flakiness', 'Test uses sleeps, timers, or delays.', 0.64);
    }
    if (RegExp(
      r'\b(snapshot|toMatchSnapshot|matchesSnapshot)\b',
    ).hasMatch(contents)) {
      add('snapshots', 'Snapshot assertion usage should be reviewed.', 0.58);
    }
    final mockCount = RegExp(
      r'\b(mock|Mock|jest\.fn|vi\.fn|when\(|Fake)',
    ).allMatches(contents).length;
    if (mockCount >= 8) {
      add('mocks', 'Mocks are repeated heavily in this test file.', 0.52);
    }
    if (RegExp(r'\bprivate|_\w+|implementation detail\b').hasMatch(contents)) {
      add(
        'coupling',
        'Test may be coupled to private or implementation-detail names.',
        0.42,
      );
    }
    return findings;
  }

  Future<_CoverageResult> _coverage(
    String repositoryPath,
    List<String> testFiles,
    List<File> allFiles,
  ) async {
    final lcov = File('$repositoryPath/coverage/lcov.info');
    if (await lcov.exists()) {
      final lines = await lcov.readAsLines();
      var found = 0;
      var hit = 0;
      for (final line in lines) {
        if (line.startsWith('LF:')) {
          found += int.tryParse(line.substring(3)) ?? 0;
        }
        if (line.startsWith('LH:')) {
          hit += int.tryParse(line.substring(3)) ?? 0;
        }
      }
      if (found > 0) {
        return _CoverageResult((hit / found) * 100, true);
      }
    }
    final coverageXml = File('$repositoryPath/coverage.xml');
    if (await coverageXml.exists()) {
      final contents = await _readLimited(coverageXml, maxBytes: 120000);
      final match = RegExp(
        r'''line-rate=["']([0-9.]+)["']''',
      ).firstMatch(contents);
      final rate = double.tryParse(match?.group(1) ?? '');
      if (rate != null) {
        return _CoverageResult(rate * 100, true);
      }
    }
    final summary = File('$repositoryPath/coverage/coverage-summary.json');
    if (await summary.exists()) {
      try {
        final decoded = jsonDecode(await summary.readAsString());
        if (decoded is Map && decoded['total'] is Map) {
          final lines = (decoded['total'] as Map)['lines'];
          if (lines is Map && lines['pct'] is num) {
            return _CoverageResult((lines['pct'] as num).toDouble(), true);
          }
        }
      } on FormatException {
        // Fall through to estimate.
      }
    }
    final sourceCount = max(
      1,
      allFiles.where((file) {
        final relative = _relativePath(repositoryPath, file.path);
        return !_isTestPath(relative);
      }).length,
    );
    final estimated = testFiles.isEmpty
        ? 0.0
        : min(85.0, max(12.0, (testFiles.length / sourceCount) * 70.0));
    return _CoverageResult(estimated, false);
  }

  bool _requirementAppearsTested(String requirement, List<String> testFiles) {
    final words = requirement
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.length >= 4)
        .take(5)
        .toList(growable: false);
    if (words.isEmpty) {
      return true;
    }
    final joined = testFiles.join(' ').toLowerCase();
    return words.any(joined.contains);
  }

  String _testGrade(
    double coverage,
    bool measured,
    int testFileCount,
    int findingCount,
  ) {
    var score = coverage;
    if (!measured) {
      score -= 12;
    }
    if (testFileCount == 0) {
      score -= 45;
    }
    score -= min(25, findingCount * 3);
    if (score >= 85) return 'A';
    if (score >= 70) return 'B';
    if (score >= 50) return 'C';
    if (score >= 30) return 'D';
    return 'F';
  }

  String _debriefGrade(int criticalCount, int importantCount, int issueCount) {
    var score = 88 - criticalCount * 20 - importantCount * 8 - issueCount * 2;
    if (score >= 85) return 'A';
    if (score >= 70) return 'B';
    if (score >= 52) return 'C';
    if (score >= 35) return 'D';
    return 'F';
  }

  DebriefFinding _debriefFinding(
    String category,
    String path,
    String title,
    String message,
    double confidence,
  ) {
    return DebriefFinding(
      id: _id('debrief:$category:$path:$title'),
      category: category,
      title: title,
      message: message,
      evidencePaths: [path],
      confidence: confidence,
    );
  }

  bool _containsSecret(String contents) {
    return RegExp(
      r'''\b(api[_-]?key|secret|password|token)\b\s*[:=]\s*['"][^'"]{8,}['"]''',
      caseSensitive: false,
    ).hasMatch(contents);
  }

  bool _hasBroadExceptionSwallow(String contents) {
    return RegExp(
          r'except\s+(Exception|BaseException)?\s*:\s*(pass)?',
        ).hasMatch(contents) ||
        RegExp(r'catch\s*\([^)]*\)\s*\{\s*\}').hasMatch(contents) ||
        RegExp(r'catch\s*\([^)]*\)\s*\{\s*(//[^\n]*)?\s*\}').hasMatch(contents);
  }

  Set<String> _duplicatedLiterals(String contents) {
    final counts = <String, int>{};
    for (final match in RegExp(
      r'''['"]([^'"\n]{12,})['"]''',
    ).allMatches(contents)) {
      final value = match.group(1)!;
      if (value.startsWith('package:') || value.startsWith('dart:')) {
        continue;
      }
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return counts.entries
        .where((entry) => entry.value >= 4)
        .map((entry) => entry.key)
        .toSet();
  }

  bool _hasTopLevelMutableState(String relative, String contents) {
    final lines = contents.split('\n').take(80);
    final extension = _extension(relative);
    for (final line in lines) {
      if (line.startsWith(' ') || line.startsWith('\t')) {
        continue;
      }
      if (extension == '.py' &&
          RegExp(r'^[A-Za-z_]\w*\s*=\s*(\[\]|\{\})').hasMatch(line)) {
        return true;
      }
      if (const {'.js', '.jsx', '.ts', '.tsx'}.contains(extension) &&
          RegExp(r'^(let|var)\s+\w+\s*=\s*(\[\]|\{\})').hasMatch(line)) {
        return true;
      }
      if (extension == '.dart' &&
          RegExp(r'^(var|List|Map|Set)\s+\w+\s*=').hasMatch(line)) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _hasDependencyManifest(String repositoryPath) async {
    for (final name in const [
      'pubspec.yaml',
      'package.json',
      'pyproject.toml',
      'requirements.txt',
      'pom.xml',
      'build.gradle',
    ]) {
      if (await File('$repositoryPath/$name').exists()) {
        return true;
      }
    }
    return false;
  }

  bool _hasLogAsEventStream(List<File> files, String repositoryPath) {
    for (final file in files.take(80)) {
      final contents = file.readAsStringSync();
      if (RegExp(
        r'\b(print|console\.log|stdout|stderr|logger\.)\b',
      ).hasMatch(contents)) {
        return true;
      }
    }
    return false;
  }

  bool _isTestPath(String relative) {
    final lower = relative.toLowerCase();
    final basename = lower.split('/').last;
    return lower.split('/').contains('test') ||
        lower.split('/').contains('tests') ||
        basename.startsWith('test_') ||
        basename.endsWith('_test.py') ||
        basename.endsWith('_test.dart') ||
        basename.contains('.test.') ||
        basename.contains('.spec.');
  }

  String? _grade(String? value) {
    if (value == null) {
      return null;
    }
    final normalized = value.trim().toUpperCase();
    return const {'A', 'B', 'C', 'D', 'F'}.contains(normalized)
        ? normalized
        : null;
  }

  String _joinRoute(String prefix, String path) {
    final joined = '/${prefix.trim()}/${path.trim()}'
        .replaceAll(RegExp(r'/+'), '/')
        .replaceAll(RegExp(r'/$'), '');
    return joined.isEmpty ? '/' : joined;
  }

  List<String> _pythonMethods(String raw) {
    final matches = RegExp(r'''['"]([A-Z]+)['"]''').allMatches(raw);
    final methods = matches.map((match) => match.group(1)!).toList();
    return methods.isEmpty ? const ['GET'] : methods;
  }

  String _firstFunctionName(String line) {
    final match = RegExp(
      r'(?:async\s+)?([A-Za-z_$][\w$]*)\s*\(',
    ).firstMatch(line.trim());
    return match?.group(1) ?? '';
  }

  String _pythonFunctionName(String line) {
    final match = RegExp(r'def\s+([A-Za-z_]\w*)\s*\(').firstMatch(line);
    return match?.group(1) ?? '';
  }

  String _lastIdentifier(String value) {
    final matches = RegExp(r'[A-Za-z_$][\w$]*').allMatches(value).toList();
    if (matches.isEmpty) {
      return '';
    }
    return matches.last.group(0) ?? '';
  }

  List<String> _middlewareIdentifiers(String value) {
    final names = RegExp(r'[A-Za-z_$][\w$]*')
        .allMatches(value)
        .map((match) => match.group(0) ?? '')
        .where(
          (name) => !const {
            'req',
            'res',
            'next',
            'async',
            'function',
            'return',
          }.contains(name),
        )
        .toList(growable: false);
    if (names.length <= 1) {
      return const [];
    }
    return names.take(names.length - 1).toList(growable: false);
  }

  String _outboundPurpose(String line) {
    final lower = line.toLowerCase();
    if (lower.contains('auth') || lower.contains('token')) {
      return 'Authentication or token exchange';
    }
    if (lower.contains('webhook')) {
      return 'Webhook call';
    }
    if (lower.contains('payment')) {
      return 'Payment integration';
    }
    return '';
  }

  int _lineForOffset(String contents, int offset) {
    return '\n'.allMatches(contents.substring(0, offset)).length + 1;
  }

  String _excerpt(String value, {int max = 180}) {
    final singleLine = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (singleLine.length <= max) {
      return singleLine;
    }
    return '${singleLine.substring(0, max)}...';
  }

  String _id(String input) => _stableFingerprint(input);

  Future<List<File>> _sourceFiles(String repositoryPath) async {
    final files = <File>[];
    final root = Directory(repositoryPath);
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = _relativePath(repositoryPath, entity.path);
      if (_isIgnoredPath(relative)) {
        continue;
      }
      final extension = _extension(relative);
      if (const {
        '.dart',
        '.js',
        '.jsx',
        '.ts',
        '.tsx',
        '.py',
      }.contains(extension)) {
        files.add(entity);
      }
    }
    return files;
  }

  List<String> _parseImports(String relativePath, String contents) {
    final imports = <String>[];
    final extension = _extension(relativePath);
    if (extension == '.dart') {
      final regex = RegExp(r'''(?:import|export|part)\s+['"]([^'"]+)['"]''');
      imports.addAll(
        regex.allMatches(contents).map((match) => match.group(1) ?? ''),
      );
    } else if (extension == '.py') {
      final importRegex = RegExp(
        r'^\s*import\s+([A-Za-z0-9_.,\s]+)$',
        multiLine: true,
      );
      final fromRegex = RegExp(
        r'^\s*from\s+([A-Za-z0-9_.]+)\s+import\s+',
        multiLine: true,
      );
      for (final match in importRegex.allMatches(contents)) {
        final raw = match.group(1) ?? '';
        imports.addAll(
          raw
              .split(',')
              .map((item) => item.trim().split(RegExp(r'\s+')).first)
              .where((item) => item.isNotEmpty),
        );
      }
      imports.addAll(
        fromRegex.allMatches(contents).map((match) => match.group(1) ?? ''),
      );
    } else {
      final fromRegex = RegExp(
        r'''import\s+(?:[\s\S]*?\s+from\s+)?['"]([^'"]+)['"]''',
      );
      final requireRegex = RegExp(r'''require\(\s*['"]([^'"]+)['"]\s*\)''');
      final dynamicRegex = RegExp(r'''import\(\s*['"]([^'"]+)['"]\s*\)''');
      imports.addAll(
        fromRegex.allMatches(contents).map((match) => match.group(1) ?? ''),
      );
      imports.addAll(
        requireRegex.allMatches(contents).map((match) => match.group(1) ?? ''),
      );
      imports.addAll(
        dynamicRegex.allMatches(contents).map((match) => match.group(1) ?? ''),
      );
    }
    return imports.where((item) => item.isNotEmpty).toList(growable: false);
  }

  String? _resolveInternalImport(
    String importer,
    String import,
    List<File> sourceFiles,
    String repositoryPath,
  ) {
    final sourceSet = sourceFiles
        .map((file) => _relativePath(repositoryPath, file.path))
        .toSet();
    if (import.startsWith('dart:')) {
      return null;
    }
    if (import.startsWith('package:')) {
      final parts = import.substring('package:'.length).split('/');
      if (parts.length < 2) {
        return null;
      }
      final candidate = 'lib/${parts.skip(1).join('/')}';
      return _resolveCandidate(candidate, sourceSet);
    }
    if (!import.startsWith('.') && _extension(importer) != '.dart') {
      return null;
    }
    final baseParts = importer.split('/')..removeLast();
    for (final segment in import.split('/')) {
      if (segment == '.' || segment.isEmpty) {
        continue;
      }
      if (segment == '..') {
        if (baseParts.isNotEmpty) {
          baseParts.removeLast();
        }
      } else {
        baseParts.add(segment);
      }
    }
    return _resolveCandidate(baseParts.join('/'), sourceSet);
  }

  String? _resolveCandidate(String candidate, Set<String> sourceSet) {
    if (sourceSet.contains(candidate)) {
      return candidate;
    }
    for (final extension in const [
      '.dart',
      '.js',
      '.jsx',
      '.ts',
      '.tsx',
      '.py',
    ]) {
      if (sourceSet.contains('$candidate$extension')) {
        return '$candidate$extension';
      }
    }
    for (final extension in const ['.js', '.jsx', '.ts', '.tsx', '.py']) {
      final indexCandidate = '$candidate/index$extension';
      if (sourceSet.contains(indexCandidate)) {
        return indexCandidate;
      }
    }
    return null;
  }

  Map<String, Set<String>> _indirectReferencers(
    Map<String, Set<String>> graph,
  ) {
    final referencers = <String, Set<String>>{};
    for (final source in graph.keys) {
      final direct = graph[source] ?? const <String>{};
      final visited = <String>{};
      void visit(String node) {
        for (final next in graph[node] ?? const <String>{}) {
          if (visited.add(next)) {
            visit(next);
          }
        }
      }

      visit(source);
      visited.remove(source);
      for (final reached in visited.difference(direct)) {
        referencers.putIfAbsent(reached, () => <String>{}).add(source);
      }
    }
    return referencers;
  }

  List<String> _sortedList(Set<String> values) {
    return values.toList(growable: false)..sort();
  }

  String? _packageName(String import) {
    if (import.startsWith('dart:') || import.startsWith('.')) {
      return null;
    }
    if (import.startsWith('package:')) {
      return import.substring('package:'.length).split('/').first;
    }
    if (import.startsWith('@')) {
      final parts = import.split('/');
      return parts.length >= 2 ? '${parts[0]}/${parts[1]}' : import;
    }
    return import.split('/').first;
  }

  Future<Set<String>> _declaredDependencies(String repositoryPath) async {
    return {
      ...await _pubspecDependencies(repositoryPath),
      ...await _packageJsonDependencies(repositoryPath),
      ...await _requirementsDependencies(repositoryPath),
      ...await _pyprojectDependencies(repositoryPath),
    };
  }

  Future<Set<String>> _pubspecDependencies(String repositoryPath) async {
    final file = File('$repositoryPath/pubspec.yaml');
    if (!await file.exists()) {
      return const {};
    }
    final dependencies = <String>{};
    String? section;
    for (final line in await file.readAsLines()) {
      final trimmed = line.trimRight();
      if (trimmed.startsWith('dependencies:')) {
        section = 'dependencies';
        continue;
      }
      if (trimmed.startsWith('dev_dependencies:')) {
        section = 'dev_dependencies';
        continue;
      }
      if (!line.startsWith(' ') && trimmed.endsWith(':')) {
        section = null;
      }
      if (section == null || !line.startsWith('  ')) {
        continue;
      }
      final match = RegExp(r'^\s{2}([A-Za-z0-9_]+):').firstMatch(line);
      final dependency = match?.group(1);
      if (dependency != null && dependency != 'flutter') {
        dependencies.add(dependency);
      }
    }
    return dependencies;
  }

  Future<Set<String>> _packageJsonDependencies(String repositoryPath) async {
    final file = File('$repositoryPath/package.json');
    if (!await file.exists()) {
      return const {};
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) {
        return const {};
      }
      final dependencies = <String>{};
      for (final key in const ['dependencies', 'devDependencies']) {
        final section = decoded[key];
        if (section is Map) {
          dependencies.addAll(section.keys.map((key) => key.toString()));
        }
      }
      return dependencies;
    } on FormatException {
      return const {};
    }
  }

  Future<Set<String>> _requirementsDependencies(String repositoryPath) async {
    final file = File('$repositoryPath/requirements.txt');
    if (!await file.exists()) {
      return const {};
    }
    final dependencies = <String>{};
    for (final line in await file.readAsLines()) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      final match = RegExp(r'^([A-Za-z0-9_.-]+)').firstMatch(trimmed);
      final dependency = match?.group(1);
      if (dependency != null && dependency.isNotEmpty) {
        dependencies.add(dependency);
      }
    }
    return dependencies;
  }

  Future<Set<String>> _pyprojectDependencies(String repositoryPath) async {
    final file = File('$repositoryPath/pyproject.toml');
    if (!await file.exists()) {
      return const {};
    }
    final dependencies = <String>{};
    for (final line in await file.readAsLines()) {
      final trimmed = line.trim();
      final quoted = RegExp(
        r'''["']([A-Za-z0-9_.-]+)[\s<>=!~;,\[]''',
      ).firstMatch(trimmed);
      if (quoted != null) {
        dependencies.add(quoted.group(1)!);
        continue;
      }
      final keyValue = RegExp(r'^([A-Za-z0-9_.-]+)\s*=').firstMatch(trimmed);
      if (keyValue != null &&
          !const {
            'name',
            'version',
            'description',
          }.contains(keyValue.group(1))) {
        dependencies.add(keyValue.group(1)!);
      }
    }
    return dependencies;
  }

  Future<AppMapItemType> _classifyEntity(
    FileSystemEntity entity,
    String relative,
  ) async {
    if (entity is Directory) {
      return AppMapItemType.folder;
    }
    final lower = relative.toLowerCase();
    final basename = lower.split('/').last;
    final pathParts = lower.split('/');
    if (pathParts.contains('test') ||
        pathParts.contains('tests') ||
        basename.contains('_test.') ||
        basename.contains('.test.') ||
        basename.contains('.spec.')) {
      return AppMapItemType.testFile;
    }
    if (_looksLikeDeclarationFile(basename)) {
      return AppMapItemType.declarationFile;
    }
    if (entity is File && await _looksLikeStructureFile(entity)) {
      return AppMapItemType.structureFile;
    }
    if (entity is File && await _looksLikeLogicFile(entity)) {
      return AppMapItemType.logicFile;
    }
    return AppMapItemType.genericFile;
  }

  bool _looksLikeDeclarationFile(String basename) {
    return basename.startsWith('.') ||
        basename.contains('config') ||
        basename.contains('settings') ||
        basename.endsWith('.yaml') ||
        basename.endsWith('.yml') ||
        basename.endsWith('.json') ||
        basename.endsWith('.toml') ||
        basename.endsWith('.env') ||
        basename == 'dockerfile' ||
        basename == 'makefile';
  }

  Future<bool> _looksLikeStructureFile(File file) async {
    final content = await _readLimited(file, maxBytes: 20000);
    final structureMatches = RegExp(
      r'\b(class|enum|interface|typedef|type|record|struct)\b',
    ).allMatches(content).length;
    final logicMatches = RegExp(
      r'\b(function|Future<|void |async |controller|service|repository)\b',
      caseSensitive: false,
    ).allMatches(content).length;
    return structureMatches >= 2 && structureMatches >= logicMatches;
  }

  Future<bool> _looksLikeLogicFile(File file) async {
    final content = await _readLimited(file, maxBytes: 20000);
    return RegExp(
      r'\b(function|async|await|Future<|Stream<|controller|service|repository|usecase|handler|middleware)\b',
      caseSensitive: false,
    ).hasMatch(content);
  }

  String _briefSummary(String relative, AppMapItemType type) {
    final name = relative.split('/').last;
    return switch (type) {
      AppMapItemType.folder => 'Folder containing repository items.',
      AppMapItemType.testFile => '$name appears to contain tests or specs.',
      AppMapItemType.declarationFile =>
        '$name appears to declare configuration, settings, or metadata.',
      AppMapItemType.structureFile =>
        '$name appears to define structural types or models.',
      AppMapItemType.logicFile => '$name appears to contain application logic.',
      AppMapItemType.genericFile =>
        '$name is a repository file with no confident local classification.',
    };
  }

  String _broadSummary(String relative, AppMapItemType type) {
    return '${_briefSummary(relative, type)} This summary was generated from local filename, path, and lightweight content heuristics.';
  }

  List<NavalBandEntrypoint> _pythonAsgiEntrypoints(
    String repositoryPath,
    String relative,
    String contents, {
    required bool hasAppFrameworkDependency,
    required bool hasUvicornDependency,
  }) {
    final assignments = RegExp(
      r'\b([A-Za-z_][A-Za-z0-9_]*)\s*=\s*Fast'
      'API'
      r'\s*\(',
    ).allMatches(contents);
    if (assignments.isEmpty) {
      return const [];
    }

    final importsAppFramework = RegExp(
      r'from\s+fastapi\s+import|import\s+fastapi\b',
    ).hasMatch(contents);
    final module = _pythonModuleName(relative);
    final preferredPath = _isPreferredPythonAppPath(relative);
    return assignments
        .map((match) {
          final variable = match.group(1) ?? 'app';
          final evidence = <String>[
            '$relative declares a launchable app object named $variable.',
            if (importsAppFramework) '$relative imports an app framework.',
            if (hasAppFrameworkDependency)
              'Repository declares a supported app framework dependency.',
            if (hasUvicornDependency)
              'Repository declares a uvicorn dependency.',
          ];
          var confidence = 0.70;
          if (importsAppFramework) {
            confidence += 0.08;
          }
          if (hasAppFrameworkDependency) {
            confidence += 0.08;
          }
          if (hasUvicornDependency) {
            confidence += 0.06;
          }
          if (preferredPath) {
            confidence += 0.04;
          }
          return NavalBandEntrypoint(
            id: 'python-asgi:$module:$variable',
            label: 'Python app $module:$variable',
            framework: 'Python ASGI',
            executable: 'python',
            arguments: ['-m', 'uvicorn', '$module:$variable', '--reload'],
            workingDirectory: repositoryPath,
            evidence: evidence,
            confidence: min(confidence, 0.96),
          );
        })
        .toList(growable: false);
  }

  String _pythonModuleName(String relative) {
    var withoutExtension = relative.endsWith('.py')
        ? relative.substring(0, relative.length - 3)
        : relative;
    if (withoutExtension.endsWith('/__init__')) {
      withoutExtension = withoutExtension.substring(
        0,
        withoutExtension.length - '/__init__'.length,
      );
    }
    return withoutExtension
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .join('.');
  }

  bool _isPreferredPythonAppPath(String relative) {
    return const {
      'main.py',
      'app.py',
      'api.py',
      'app/main.py',
      'src/main.py',
      'src/app.py',
      'src/api.py',
    }.contains(relative);
  }

  Future<bool> _declaresPythonDependency(
    String repositoryPath,
    String dependencyName,
  ) async {
    final normalized = dependencyName.toLowerCase();
    final files = [
      File('$repositoryPath/requirements.txt'),
      File('$repositoryPath/requirements-dev.txt'),
      File('$repositoryPath/pyproject.toml'),
      File('$repositoryPath/Pipfile'),
    ];
    for (final file in files) {
      if (!await file.exists()) {
        continue;
      }
      final contents = (await _readLimited(
        file,
        maxBytes: 200000,
      )).toLowerCase();
      if (RegExp(
        '(^|[^a-z0-9_-])${RegExp.escape(normalized)}([^a-z0-9_-]|\$)',
        multiLine: true,
      ).hasMatch(contents)) {
        return true;
      }
    }
    return false;
  }

  bool _isIgnoredPath(String relative) {
    return relative
        .split('/')
        .any((segment) => ignoredFolders.contains(segment));
  }

  String _relativePath(String root, String path) {
    final normalizedRoot = root.endsWith('/') ? root : '$root/';
    if (path.startsWith(normalizedRoot)) {
      return path.substring(normalizedRoot.length);
    }
    return path;
  }

  String _extension(String path) {
    final basename = path.split('/').last;
    final dot = basename.lastIndexOf('.');
    return dot <= 0 ? '' : basename.substring(dot);
  }

  Future<String> _readLimited(File file, {required int maxBytes}) async {
    final bytes = await file
        .openRead(0, maxBytes)
        .fold<List<int>>(<int>[], (buffer, chunk) => buffer..addAll(chunk));
    return utf8.decode(bytes, allowMalformed: true);
  }

  List<String> _stringList(Object? raw) {
    if (raw is! List) {
      return const [];
    }
    return raw.whereType<String>().toList(growable: false);
  }

  double _double(Object? value, {required double fallback}) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value) ?? fallback;
    }
    return fallback;
  }

  bool _hasStringList(Map<String, Object?> json, String key) {
    return json[key] is List &&
        (json[key] as List).every((item) => item is String);
  }

  Future<String> _sourceFingerprint(String repositoryPath) async {
    final root = Directory(repositoryPath);
    if (!await root.exists()) {
      return '';
    }
    final gitHead = (await _git(repositoryPath, ['rev-parse', 'HEAD'])).trim();
    final entries = <String>[];
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final relative = _relativePath(repositoryPath, entity.path);
      if (_isIgnoredPath(relative) || !_isFingerprintCandidate(relative)) {
        continue;
      }
      final stat = await entity.stat();
      entries.add(
        '$relative:${stat.size}:${stat.modified.millisecondsSinceEpoch}',
      );
    }
    entries.sort();
    return 'v1:${_stableFingerprint(['git:$gitHead', ...entries].join('\n'))}';
  }

  bool _isFingerprintCandidate(String relative) {
    final basename = relative.split('/').last.toLowerCase();
    final extension = _extension(relative);
    return const {
          '.dart',
          '.js',
          '.jsx',
          '.ts',
          '.tsx',
          '.py',
          '.java',
          '.kt',
          '.yaml',
          '.yml',
          '.json',
          '.toml',
          '.txt',
        }.contains(extension) ||
        basename == 'dockerfile' ||
        basename == 'makefile';
  }

  String _stableFingerprint(String input) {
    var hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  Future<String> _git(String repositoryPath, List<String> args) async {
    try {
      final result = await Process.run('git', [
        '-C',
        repositoryPath,
        ...args,
      ]).timeout(const Duration(seconds: 15));
      if (result.exitCode != 0) {
        return '';
      }
      return result.stdout.toString();
    } on Object {
      return '';
    }
  }

  Future<String> _defaultBranch(String repositoryPath) async {
    final remoteHead = await _git(repositoryPath, [
      'symbolic-ref',
      '--short',
      'refs/remotes/origin/HEAD',
    ]);
    if (remoteHead.trim().startsWith('origin/')) {
      return remoteHead.trim().substring('origin/'.length);
    }
    final localBranches =
        (await _git(repositoryPath, ['branch', '--format=%(refname:short)']))
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .toList();
    if (localBranches.contains('main')) {
      return 'main';
    }
    if (localBranches.contains('master')) {
      return 'master';
    }
    final current = await _git(repositoryPath, ['branch', '--show-current']);
    return current.trim().isNotEmpty
        ? current.trim()
        : localBranches.firstOrNull ?? '';
  }

  Future<List<BranchStory>> _branches(
    String repositoryPath,
    String defaultBranch,
  ) async {
    final raw = await _git(repositoryPath, [
      'branch',
      '--all',
      '--format=%(refname:short)',
    ]);
    final names =
        raw
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty && !line.endsWith('/HEAD'))
            .map(
              (line) => line.startsWith('origin/')
                  ? line.substring('origin/'.length)
                  : line,
            )
            .toSet()
            .toList()
          ..sort();
    final branches = <BranchStory>[];
    for (final name in names) {
      final latest = (await _git(repositoryPath, [
        'log',
        '-1',
        '--pretty=format:%h %s',
        name,
      ])).trim();
      final changedRaw = defaultBranch.isEmpty || defaultBranch == name
          ? ''
          : await _git(repositoryPath, [
              'diff',
              '--name-only',
              '$defaultBranch...$name',
            ]);
      final changedFiles = changedRaw
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .take(50)
          .toList(growable: false);
      branches.add(
        BranchStory(
          name: name,
          latestCommitSummary: latest.isEmpty ? 'No commits found.' : latest,
          description: changedFiles.isEmpty
              ? 'No changed files compared with the default branch were detected locally.'
              : 'Local comparison found ${changedFiles.length} changed file${changedFiles.length == 1 ? '' : 's'} compared with $defaultBranch.',
          changedFiles: changedFiles,
        ),
      );
    }
    return branches;
  }

  Future<List<GrowthCommit>> _growthCommits(String repositoryPath) async {
    final raw = await _git(repositoryPath, [
      'log',
      '--all',
      '--numstat',
      '--pretty=format:COMMIT%x09%H%x09%ad%x09%s',
      '--date=short',
      '-n',
      '200',
    ]);
    final commits = <GrowthCommit>[];
    String hash = '';
    String date = '';
    String summary = '';
    var filesChanged = 0;
    var insertions = 0;
    var deletions = 0;

    void flush() {
      if (hash.isEmpty) {
        return;
      }
      commits.add(
        GrowthCommit(
          hash: hash,
          date: date,
          summary: summary,
          filesChanged: filesChanged,
          insertions: insertions,
          deletions: deletions,
        ),
      );
    }

    for (final line in raw.split('\n')) {
      if (line.startsWith('COMMIT\t')) {
        flush();
        final parts = line.split('\t');
        hash = parts.length > 1 ? parts[1] : '';
        date = parts.length > 2 ? parts[2] : '';
        summary = parts.length > 3 ? parts.sublist(3).join('\t') : '';
        filesChanged = 0;
        insertions = 0;
        deletions = 0;
        continue;
      }
      final parts = line.split('\t');
      if (parts.length >= 3) {
        final added = int.tryParse(parts[0]) ?? 0;
        final removed = int.tryParse(parts[1]) ?? 0;
        insertions += added;
        deletions += removed;
        filesChanged += 1;
      }
    }
    flush();
    commits.sort((a, b) => b.totalChanges.compareTo(a.totalChanges));
    return commits.take(min(25, commits.length)).toList(growable: false);
  }
}

class AnalysisException implements Exception {
  AnalysisException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _CoverageResult {
  const _CoverageResult(this.percent, this.isMeasured);

  final double percent;
  final bool isMeasured;
}
