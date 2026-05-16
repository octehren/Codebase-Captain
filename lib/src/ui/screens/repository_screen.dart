import 'package:flutter/material.dart';

import '../../models/app_strings.dart';
import '../../models/report_metadata.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class RepositoryScreen extends StatefulWidget {
  const RepositoryScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<RepositoryScreen> createState() => _RepositoryScreenState();
}

class _RepositoryScreenState extends State<RepositoryScreen> {
  late final TextEditingController _pathController;
  late final TextEditingController _externalUriController;
  late final TextEditingController _cloneDestinationController;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(
      text: widget.controller.repositoryPathDraft,
    );
    _externalUriController = TextEditingController(
      text: widget.controller.externalRepositoryUriDraft,
    );
    _cloneDestinationController = TextEditingController(
      text: widget.controller.cloneDestinationDraft,
    );
  }

  @override
  void didUpdateWidget(covariant RepositoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pathController.text != widget.controller.repositoryPathDraft) {
      _pathController.text = widget.controller.repositoryPathDraft;
    }
    if (_externalUriController.text !=
        widget.controller.externalRepositoryUriDraft) {
      _externalUriController.text =
          widget.controller.externalRepositoryUriDraft;
    }
    if (_cloneDestinationController.text !=
        widget.controller.cloneDestinationDraft) {
      _cloneDestinationController.text =
          widget.controller.cloneDestinationDraft;
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    _externalUriController.dispose();
    _cloneDestinationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.controller.project;
    final strings = widget.controller.strings;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _showGeneratedGitignoreOfferIfNeeded(),
    );
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.repository,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            Flexible(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : () {
                            widget.controller.newRepository();
                            _pathController.clear();
                            _externalUriController.clear();
                            _cloneDestinationController.text =
                                widget.controller.cloneDestinationDraft;
                          },
                    icon: const Icon(Icons.add),
                    label: Text(strings.newLabel),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : widget.controller.startAnalysis,
                    icon: const Icon(Icons.article_outlined),
                    label: Text(strings.generateOverview),
                  ),
                  FilledButton.icon(
                    onPressed: widget.controller.isBusy || project == null
                        ? null
                        : widget.controller.performFullAnalysis,
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text(strings.performFullAnalysis),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (widget.controller.inspectionMode) ...[
          StatusBanner(
            icon: Icons.visibility_outlined,
            message: strings.inspectionModeRepositoryNotice,
          ),
          const SizedBox(height: 16),
        ],
        DropdownButtonFormField<RepositoryOpenMode>(
          key: ValueKey(widget.controller.repositoryOpenMode),
          initialValue: widget.controller.repositoryOpenMode,
          decoration: InputDecoration(
            labelText: strings.repositorySource,
            prefixIcon: const Icon(Icons.source_outlined),
          ),
          items: [
            DropdownMenuItem(
              value: RepositoryOpenMode.local,
              child: Text(strings.localRepository),
            ),
            DropdownMenuItem(
              value: RepositoryOpenMode.external,
              child: Text(strings.externalRepository),
            ),
          ],
          onChanged: widget.controller.isBusy
              ? null
              : (mode) {
                  if (mode != null) {
                    widget.controller.setRepositoryOpenMode(mode);
                  }
                },
        ),
        const SizedBox(height: 12),
        if (widget.controller.repositoryOpenMode == RepositoryOpenMode.local)
          _localRepositoryFields(strings)
        else
          _externalRepositoryFields(strings),
        if (widget.controller.recentProjects.isNotEmpty) ...[
          const SizedBox(height: 18),
          _RecentProjects(controller: widget.controller),
        ],
        const SizedBox(height: 24),
        if (project == null)
          StatusBanner(
            icon: Icons.info_outline,
            message: strings.openRepositoryToCreateReports,
          )
        else
          _ProjectSummary(controller: widget.controller),
      ],
    );
  }

  Widget _localRepositoryFields(AppStrings strings) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _pathController,
            decoration: InputDecoration(
              labelText: strings.localRepositoryFolder,
              prefixIcon: const Icon(Icons.folder_outlined),
            ),
            onChanged: widget.controller.setRepositoryPathDraft,
            onSubmitted: (_) => widget.controller.openRepository(),
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: widget.controller.isBusy
              ? null
              : () async {
                  await widget.controller.pickRepositoryFolder();
                  _pathController.text = widget.controller.repositoryPathDraft;
                },
          icon: const Icon(Icons.folder_open),
          label: Text(strings.browse),
        ),
        const SizedBox(width: 10),
        FilledButton.icon(
          onPressed: widget.controller.isBusy
              ? null
              : widget.controller.openRepository,
          icon: const Icon(Icons.input),
          label: Text(strings.open),
        ),
      ],
    );
  }

  Widget _externalRepositoryFields(AppStrings strings) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _externalUriController,
                decoration: InputDecoration(
                  labelText: strings.externalRepositoryUri,
                  prefixIcon: const Icon(Icons.link),
                ),
                onChanged: widget.controller.setExternalRepositoryUriDraft,
                onSubmitted: (_) => widget.controller.openRepository(),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.openRepository,
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(strings.cloneAndOpen),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _cloneDestinationController,
                decoration: InputDecoration(
                  labelText: strings.cloneDestinationFolder,
                  helperText: strings.cloneDestinationHelp,
                  prefixIcon: const Icon(Icons.folder_copy_outlined),
                ),
                onChanged: widget.controller.setCloneDestinationDraft,
                onSubmitted: (_) => widget.controller.openRepository(),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : () async {
                      await widget.controller.pickCloneDestinationFolder();
                      _cloneDestinationController.text =
                          widget.controller.cloneDestinationDraft;
                    },
              icon: const Icon(Icons.folder_open),
              label: Text(strings.browse),
            ),
          ],
        ),
      ],
    );
  }

  String? _shownGitignoreOfferPath;

  Future<void> _showGeneratedGitignoreOfferIfNeeded() async {
    if (!mounted) {
      return;
    }
    final controller = widget.controller;
    if (!controller.generatedGitignoreOfferPending) {
      _shownGitignoreOfferPath = null;
      return;
    }
    final path = controller.generatedGitignoreOfferPath;
    if (path == null || _shownGitignoreOfferPath == path) {
      return;
    }
    _shownGitignoreOfferPath = path;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final strings = controller.strings;
        return AlertDialog(
          title: Text(strings.ignoreGeneratedReports),
          content: Text(
            strings.ignoreGeneratedReportsMessage(
              AppController.generatedReportsIgnorePattern,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                controller.dismissGeneratedGitignoreOffer();
              },
              child: Text(strings.notNow),
            ),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await controller.addGeneratedFilesToTargetGitignore();
              },
              icon: const Icon(Icons.rule_folder_outlined),
              label: Text(strings.addRule),
            ),
          ],
        );
      },
    );
  }
}

class _RecentProjects extends StatelessWidget {
  const _RecentProjects({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final projects = controller.recentProjects;
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.recentProjects,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              for (var index = 0; index < projects.length; index++) ...[
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.history),
                  title: Text(
                    projects[index].displayName,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    projects[index].repositoryPath,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: TextButton.icon(
                    onPressed: controller.isBusy
                        ? null
                        : () => controller.openRecentProject(
                            projects[index].repositoryPath,
                          ),
                    icon: const Icon(Icons.folder_open),
                    label: Text(strings.open),
                  ),
                ),
                if (index != projects.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProjectSummary extends StatelessWidget {
  const _ProjectSummary({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final project = controller.project!;
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.openRepository,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        SelectableText(project.repositoryPath),
        const SizedBox(height: 8),
        Text(strings.reportFolderLine(project.reportDirectory)),
        Text(
          project.isGitRepository
              ? strings.gitRepositoryDetected
              : strings.notGitRepository,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              controller.hasAgentsMd
                  ? Icons.description_outlined
                  : Icons.description_off_outlined,
              size: 16,
              color: controller.hasAgentsMd
                  ? Colors.green
                  : Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(width: 6),
            Text(
              controller.hasAgentsMd
                  ? 'AGENTS.md detected - Bob will use project-specific guidance'
                  : 'No AGENTS.md found - Bob will analyze without project-specific guidance',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: controller.hasAgentsMd
                    ? Colors.green
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(strings.tabs, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        _TabShortcuts(controller: controller),
      ],
    );
  }
}

class _TabShortcuts extends StatelessWidget {
  const _TabShortcuts({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final sections = AppSection.values
        .where((section) => section != AppSection.repository)
        .toList(growable: false);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 3
            : constraints.maxWidth >= 720
            ? 2
            : 1;
        final spacing = 10.0;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final section in sections)
              SizedBox(
                width: itemWidth,
                child: _TabShortcut(
                  controller: controller,
                  data: _tabShortcutData(section),
                  onTap: () => controller.selectSection(section),
                ),
              ),
          ],
        );
      },
    );
  }

  _TabShortcutData _tabShortcutData(AppSection section) {
    final strings = controller.strings;
    return switch (section) {
      AppSection.repoOverview => _repoOverviewData(section),
      AppSection.appMap => _appMapData(section),
      AppSection.frequencyAnalysis => _frequencyData(section),
      AppSection.gitStory => _gitStoryData(section),
      AppSection.navalBand => _navalBandData(section),
      AppSection.mApi => _genericReportData(
        section,
        controller.mApiReport?.metadata,
      ),
      AppSection.testTester => _genericReportData(
        section,
        controller.testTesterReport?.metadata,
      ),
      AppSection.codebaseDebrief => _genericReportData(
        section,
        controller.codebaseDebriefReport?.metadata,
      ),
      AppSection.finalReport => _finalReportData(section),
      AppSection.bobMessages => _TabShortcutData(
        section: section,
        status: controller.bobMessages.isEmpty
            ? strings.waitingForReplies
            : strings.bobRepliesThisSession(controller.bobMessages.length),
        state: controller.bobMessages.any((message) => message.severity.isError)
            ? _TabShortcutState.attention
            : controller.bobMessages.isEmpty
            ? _TabShortcutState.waiting
            : _TabShortcutState.ready,
      ),
      AppSection.settings => _TabShortcutData(
        section: section,
        status: strings.available,
        state: _TabShortcutState.ready,
      ),
      AppSection.commodoreMode => _TabShortcutData(
        section: section,
        status: strings.notAvailableYet,
        state: _TabShortcutState.unavailable,
      ),
      AppSection.repository => _TabShortcutData(
        section: section,
        status: strings.currentTab,
        state: _TabShortcutState.ready,
      ),
    };
  }

  _TabShortcutData _genericReportData(
    AppSection section,
    ReportMetadata? metadata,
  ) {
    final strings = controller.strings;
    if (metadata == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForAnalysis,
        state: _TabShortcutState.waiting,
      );
    }
    if (metadata.isStale || metadata.uncertaintyNotes.isNotEmpty) {
      return _TabShortcutData(
        section: section,
        status: strings.needsAttention,
        state: _TabShortcutState.attention,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.ready,
      state: _TabShortcutState.ready,
    );
  }

  _TabShortcutData _finalReportData(AppSection section) {
    final strings = controller.strings;
    final report = controller.finalReport;
    if (report == null) {
      return _TabShortcutData(
        section: section,
        status: controller.canConfirmFinalReport
            ? strings.loadedWaitingForConfirmation
            : strings.waitingForAnalysis,
        state: controller.canConfirmFinalReport
            ? _TabShortcutState.partial
            : _TabShortcutState.waiting,
      );
    }
    if (report.metadata.isStale) {
      return _TabShortcutData(
        section: section,
        status: strings.needsAttention,
        state: _TabShortcutState.attention,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.ready,
      state: _TabShortcutState.ready,
    );
  }

  _TabShortcutData _repoOverviewData(AppSection section) {
    final strings = controller.strings;
    final overview = controller.repoOverview;
    if (overview == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForAnalysis,
        state: _TabShortcutState.waiting,
      );
    }
    if (overview.metadata.confirmedByUser || overview.confirmed != null) {
      return _TabShortcutData(
        section: section,
        status: strings.ready,
        state: _TabShortcutState.ready,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.loadedWaitingForConfirmation,
      state: _TabShortcutState.partial,
    );
  }

  _TabShortcutData _appMapData(AppSection section) {
    final strings = controller.strings;
    final appMap = controller.appMap;
    if (appMap == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForLoad,
        state: _TabShortcutState.waiting,
      );
    }
    if (appMap.metadata.source == ReportSource.mixed) {
      return _TabShortcutData(
        section: section,
        status: strings.partiallyAnalyzed,
        state: _TabShortcutState.partial,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.loadedWaitingForAnalysis,
      state: _TabShortcutState.partial,
    );
  }

  _TabShortcutData _frequencyData(AppSection section) {
    final strings = controller.strings;
    if (controller.frequencyAnalysis == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForAnalysis,
        state: _TabShortcutState.waiting,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.ready,
      state: _TabShortcutState.ready,
    );
  }

  _TabShortcutData _gitStoryData(AppSection section) {
    final strings = controller.strings;
    final gitStory = controller.gitStory;
    if (gitStory == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForAnalysis,
        state: _TabShortcutState.waiting,
      );
    }
    if (gitStory.metadata.uncertaintyNotes.isNotEmpty) {
      return _TabShortcutData(
        section: section,
        status: strings.needsAttention,
        state: _TabShortcutState.attention,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.ready,
      state: _TabShortcutState.ready,
    );
  }

  _TabShortcutData _navalBandData(AppSection section) {
    final strings = controller.strings;
    if (controller.navalBandRuntimeStatus == NavalBandRuntimeStatus.online) {
      return _TabShortcutData(
        section: section,
        status: strings.online,
        state: _TabShortcutState.ready,
      );
    }
    if (controller.navalBandRuntimeStatus == NavalBandRuntimeStatus.bootingUp) {
      return _TabShortcutData(
        section: section,
        status: strings.bootingUp,
        state: _TabShortcutState.partial,
      );
    }
    if (controller.navalBandRuntimeStatus == NavalBandRuntimeStatus.error) {
      return _TabShortcutData(
        section: section,
        status: strings.error,
        state: _TabShortcutState.attention,
      );
    }
    final report = controller.navalBandReport;
    if (report == null) {
      return _TabShortcutData(
        section: section,
        status: strings.waitingForAnalysis,
        state: _TabShortcutState.waiting,
      );
    }
    if (report.entrypoints.isEmpty) {
      return _TabShortcutData(
        section: section,
        status: strings.needsAttention,
        state: _TabShortcutState.attention,
      );
    }
    return _TabShortcutData(
      section: section,
      status: strings.offline,
      state: _TabShortcutState.waiting,
    );
  }
}

class _TabShortcut extends StatelessWidget {
  const _TabShortcut({
    required this.controller,
    required this.data,
    required this.onTap,
  });

  final AppController controller;
  final _TabShortcutData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = _stateColors(context, data.state);
    final label = controller.sectionLabel(data.section);
    return Material(
      color: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(_icon(data.section), color: colors.foreground, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      data.status,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.foreground),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.foreground, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  _TabShortcutColors _stateColors(
    BuildContext context,
    _TabShortcutState state,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return switch (state) {
      _TabShortcutState.ready => _TabShortcutColors(
        background: Color.alphaBlend(
          Colors.green.withValues(alpha: isDark ? 0.24 : 0.14),
          scheme.surface,
        ),
        border: Colors.green.withValues(alpha: isDark ? 0.60 : 0.45),
        foreground: isDark ? const Color(0xFFB7F7C3) : const Color(0xFF0B5D1E),
      ),
      _TabShortcutState.partial => _TabShortcutColors(
        background: Color.alphaBlend(
          Colors.amber.withValues(alpha: isDark ? 0.24 : 0.18),
          scheme.surface,
        ),
        border: Colors.amber.withValues(alpha: isDark ? 0.65 : 0.55),
        foreground: isDark ? const Color(0xFFFFE6A3) : const Color(0xFF6A4400),
      ),
      _TabShortcutState.waiting => _TabShortcutColors(
        background: scheme.surface,
        border: scheme.outlineVariant,
        foreground: scheme.onSurfaceVariant,
      ),
      _TabShortcutState.attention => _TabShortcutColors(
        background: Color.alphaBlend(
          scheme.error.withValues(alpha: isDark ? 0.20 : 0.10),
          scheme.surface,
        ),
        border: scheme.error.withValues(alpha: 0.50),
        foreground: scheme.error,
      ),
      _TabShortcutState.unavailable => _TabShortcutColors(
        background: scheme.surface,
        border: scheme.outlineVariant,
        foreground: scheme.outline,
      ),
    };
  }

  IconData _icon(AppSection section) {
    return switch (section) {
      AppSection.repository => Icons.folder_open,
      AppSection.repoOverview => Icons.article_outlined,
      AppSection.appMap => Icons.account_tree_outlined,
      AppSection.frequencyAnalysis => Icons.hub_outlined,
      AppSection.gitStory => Icons.commit_outlined,
      AppSection.navalBand => Icons.sensors_outlined,
      AppSection.finalReport => Icons.fact_check_outlined,
      AppSection.bobMessages => Icons.mark_chat_unread_outlined,
      AppSection.mApi => Icons.map_outlined,
      AppSection.testTester => Icons.science_outlined,
      AppSection.codebaseDebrief => Icons.forum_outlined,
      AppSection.commodoreMode => Icons.admin_panel_settings_outlined,
      AppSection.settings => Icons.settings_outlined,
    };
  }
}

class _TabShortcutData {
  const _TabShortcutData({
    required this.section,
    required this.status,
    required this.state,
  });

  final AppSection section;
  final String status;
  final _TabShortcutState state;
}

class _TabShortcutColors {
  const _TabShortcutColors({
    required this.background,
    required this.border,
    required this.foreground,
  });

  final Color background;
  final Color border;
  final Color foreground;
}

enum _TabShortcutState { ready, partial, waiting, attention, unavailable }
