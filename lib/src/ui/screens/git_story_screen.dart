import 'package:flutter/material.dart';

import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class GitStoryScreen extends StatelessWidget {
  const GitStoryScreen({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final report = controller.gitStory;
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.gitStory,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(strings.gitStorySubtitle),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: controller.isBusy ? null : controller.generateGitStory,
              icon: const Icon(Icons.refresh),
              label: Text(strings.generate),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (controller.project == null)
          StatusBanner(message: strings.openRepositoryBeforeGitStory)
        else if (report == null)
          StatusBanner(message: strings.noGitStory)
        else if (report.branches.isEmpty)
          StatusBanner(
            isError: report.metadata.uncertaintyNotes.isNotEmpty,
            message: report.metadata.uncertaintyNotes.isEmpty
                ? strings.noBranchesFound
                : report.metadata.uncertaintyNotes.join('\n'),
          )
        else
          Expanded(
            child: ListView(
              children: [
                Text(
                  strings.defaultBranchLine(report.defaultBranch),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                Text(
                  strings.branches,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                ...report.branches.map(
                  (branch) => ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(branch.name),
                    subtitle: Text(branch.latestCommitSummary),
                    childrenPadding: const EdgeInsets.only(
                      left: 16,
                      bottom: 12,
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(branch.description),
                      ),
                      if (branch.changedFiles.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ...branch.changedFiles
                            .take(20)
                            .map(
                              (file) => Align(
                                alignment: Alignment.centerLeft,
                                child: Text(file),
                              ),
                            ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  strings.codebaseGrowthChart,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (report.growthCommits.isEmpty)
                  Text(strings.noGrowthCommits)
                else
                  ...report.growthCommits.map(
                    (commit) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.timeline),
                      title: Text(commit.summary),
                      subtitle: Text(
                        '${commit.hash.substring(0, commit.hash.length < 8 ? commit.hash.length : 8)}  |  ${commit.date}  |  ${strings.filesChangedLine(commit.filesChanged)}',
                      ),
                      trailing: Text(
                        '+${commit.insertions} / -${commit.deletions}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
