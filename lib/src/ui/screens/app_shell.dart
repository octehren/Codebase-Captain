import 'package:flutter/material.dart';

import '../../models/bob_message.dart';
import '../../services/app_controller.dart';
import '../themes/bob_message_colors.dart';
import '../widgets/status_banner.dart';
import 'app_map_screen.dart';
import 'bob_messages_screen.dart';
import 'codebase_debrief_screen.dart';
import 'final_report_review_screen.dart';
import 'frequency_analysis_screen.dart';
import 'git_story_screen.dart';
import 'm_api_screen.dart';
import 'naval_band_screen.dart';
import 'placeholder_screen.dart';
import 'repo_overview_screen.dart';
import 'repository_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'test_tester_screen.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          body: Row(
            children: [
              _Sidebar(controller: controller),
              Expanded(
                child: Column(
                  children: [
                    if (controller.isBusy)
                      LinearProgressIndicator(
                        minHeight: 3,
                        semanticsLabel: controller.busyMessage,
                      ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _content(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _content(BuildContext context) {
    if (!controller.initialized) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!controller.setupComplete &&
        controller.selectedSection != AppSection.settings &&
        controller.selectedSection != AppSection.bobMessages) {
      return SetupScreen(controller: controller);
    }
    final error = controller.errorMessage;
    final bobMessage = controller.latestUnreadBobMessage;
    final body = switch (controller.selectedSection) {
      AppSection.repository => RepositoryScreen(controller: controller),
      AppSection.repoOverview => RepoOverviewScreen(controller: controller),
      AppSection.appMap => AppMapScreen(controller: controller),
      AppSection.frequencyAnalysis => FrequencyAnalysisScreen(
        controller: controller,
      ),
      AppSection.gitStory => GitStoryScreen(controller: controller),
      AppSection.navalBand => NavalBandScreen(controller: controller),
      AppSection.mApi => MApiScreen(controller: controller),
      AppSection.testTester => TestTesterScreen(controller: controller),
      AppSection.codebaseDebrief => CodebaseDebriefScreen(
        controller: controller,
      ),
      AppSection.finalReport => FinalReportReviewScreen(controller: controller),
      AppSection.bobMessages => BobMessagesScreen(controller: controller),
      AppSection.settings => SettingsScreen(controller: controller),
      AppSection.commodoreMode => PlaceholderScreen(
        controller: controller,
        section: controller.selectedSection,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (error != null) ...[
          StatusBanner(
            message: error,
            isError: true,
            icon: Icons.error_outline,
          ),
          const SizedBox(height: 16),
        ],
        if (bobMessage != null &&
            controller.selectedSection != AppSection.bobMessages) ...[
          Builder(
            builder: (context) {
              final colors = BobMessageColors.of(context, bobMessage.severity);
              return StatusBanner(
                message: bobMessage.body,
                isError: bobMessage.severity.isError,
                icon: bobMessage.severity.isError
                    ? Icons.error_outline
                    : Icons.info_outline,
                accentColor: colors.foreground,
              );
            },
          ),
          const SizedBox(height: 16),
        ],
        Expanded(child: body),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sections = AppSection.values;
    final strings = controller.strings;
    return Container(
      width: 244,
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.anchor, color: scheme.primary),
              const SizedBox(width: 10),
              if (controller.isBobBusy) ...[
                Tooltip(
                  message: strings.bobRunning,
                  child: SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  strings.appName,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemBuilder: (context, index) {
                final section = sections[index];
                final hasRepo = controller.project != null;
                final enabled =
                    section == AppSection.settings ||
                    section == AppSection.repository ||
                    section == AppSection.bobMessages ||
                    hasRepo ||
                    !controller.setupComplete;
                return _NavButton(
                  controller: controller,
                  section: section,
                  selected: controller.selectedSection == section,
                  enabled: enabled,
                  notificationSeverity:
                      section == AppSection.bobMessages &&
                          controller.unreadBobMessageCount > 0
                      ? controller.latestUnreadBobMessage?.severity
                      : null,
                  onTap: () => controller.selectSection(section),
                );
              },
              separatorBuilder: (context, index) => const SizedBox(height: 4),
              itemCount: sections.length,
            ),
          ),
          if (controller.inspectionMode)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(strings.inspectionMode),
            ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.controller,
    required this.section,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.notificationSeverity,
  });

  final AppController controller;
  final AppSection section;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final BobMessageSeverity? notificationSeverity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurface;
    final label = controller.sectionLabel(section);
    final notificationSeverity = this.notificationSeverity;
    final notificationColor = notificationSeverity == null
        ? null
        : BobMessageColors.of(context, notificationSeverity).foreground;
    return Tooltip(
      message: controller.strings.tabTooltip(section.id),
      waitDuration: const Duration(milliseconds: 350),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? onTap : null,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? scheme.primary.withValues(alpha: 0.10) : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                _icon(section),
                size: 18,
                color: enabled ? color : scheme.outline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: enabled ? color : scheme.outline,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (notificationColor != null) ...[
                const SizedBox(width: 8),
                Semantics(
                  label: controller.strings.unreadSection(label),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: notificationColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 1.5),
                    ),
                    child: const SizedBox.square(dimension: 10),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
