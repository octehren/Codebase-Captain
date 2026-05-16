import 'package:flutter/material.dart';

import '../../models/tab_state.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class FinalReportReviewScreen extends StatefulWidget {
  const FinalReportReviewScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<FinalReportReviewScreen> createState() =>
      _FinalReportReviewScreenState();
}

class _FinalReportReviewScreenState extends State<FinalReportReviewScreen> {
  final TextEditingController _editsController = TextEditingController();
  Object? _loadedReportIdentity;

  @override
  void dispose() {
    _editsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final report = controller.finalReport;
    if (_loadedReportIdentity != report && report != null) {
      _loadedReportIdentity = report;
      _editsController.text = report.userEdits;
    }
    final strings = controller.strings;
    final selectedStates = controller.selectedTabStates;
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.finalReport,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            OutlinedButton.icon(
              onPressed: report == null || controller.isBusy
                  ? null
                  : () => controller.exportFinalReportMarkdown(),
              icon: const Icon(Icons.description_outlined),
              label: Text(strings.exportMarkdown),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: report == null || controller.isBusy
                  ? null
                  : () => controller.exportFinalReportJson(),
              icon: const Icon(Icons.data_object),
              label: Text(strings.exportJson),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (controller.project == null)
          StatusBanner(message: strings.openRepositoryBeforeAnalysis)
        else ...[
          StatusBanner(
            icon: Icons.fact_check_outlined,
            message: strings.finalReportReviewHelp,
            isError: !controller.canConfirmFinalReport && report == null,
          ),
          if (controller.latestExportPath != null) ...[
            const SizedBox(height: 12),
            StatusBanner(
              icon: Icons.file_present_outlined,
              message: strings.latestExportPath(controller.latestExportPath!),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            strings.selectedReportTabs,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (selectedStates.isEmpty)
            StatusBanner(message: strings.noSelectedTabsForFinal)
          else
            ...selectedStates.map(
              (state) => _TabReviewTile(controller: controller, state: state),
            ),
          const SizedBox(height: 18),
          TextField(
            controller: _editsController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: strings.userEdits,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed:
                    controller.isBusy || !controller.canConfirmFinalReport
                    ? null
                    : () =>
                          controller.confirmFinalReport(_editsController.text),
                icon: const Icon(Icons.verified_outlined),
                label: Text(strings.confirmFinalReport),
              ),
              FilledButton.tonalIcon(
                onPressed:
                    report == null ||
                        !report.isConfirmed ||
                        controller.isBusy ||
                        !controller.canRunBob
                    ? null
                    : () => controller.refineFinalReport(_editsController.text),
                icon: const Icon(Icons.auto_awesome),
                label: Text(strings.refineReport),
              ),
            ],
          ),
          if (report != null) ...[
            const SizedBox(height: 22),
            _FinalReportSummary(controller: controller),
          ],
        ],
      ],
    );
  }
}

class _TabReviewTile extends StatelessWidget {
  const _TabReviewTile({required this.controller, required this.state});

  final AppController controller;
  final TabConfirmationState state;

  @override
  Widget build(BuildContext context) {
    final section = AppSection.values
        .where((section) => section.id == state.tabId)
        .firstOrNull;
    final title = section == null
        ? state.tabId
        : controller.sectionLabel(section);
    final status = state.skipped ? 'skipped' : state.status.key;
    final staleReason = state.metadata.staleReason;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(_statusIcon(state)),
        title: Text(title),
        subtitle: Text(staleReason == null ? status : '$status: $staleReason'),
        trailing: section == null || section == AppSection.repoOverview
            ? null
            : Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: controller.isBusy
                        ? null
                        : () => controller.markTabReviewed(section),
                    child: Text(controller.strings.markReviewed),
                  ),
                  TextButton(
                    onPressed: controller.isBusy
                        ? null
                        : () => controller.confirmTab(section),
                    child: Text(controller.strings.confirmTab),
                  ),
                  TextButton(
                    onPressed: controller.isBusy
                        ? null
                        : () => controller.skipTab(section),
                    child: Text(controller.strings.skipTab),
                  ),
                ],
              ),
      ),
    );
  }

  IconData _statusIcon(TabConfirmationState state) {
    if (state.skipped) {
      return Icons.skip_next_outlined;
    }
    return switch (state.status) {
      ReportReviewStatus.notGenerated => Icons.radio_button_unchecked,
      ReportReviewStatus.generated => Icons.pending_actions_outlined,
      ReportReviewStatus.reviewed => Icons.rate_review_outlined,
      ReportReviewStatus.confirmed => Icons.verified_outlined,
      ReportReviewStatus.stale => Icons.update_disabled_outlined,
      ReportReviewStatus.failed => Icons.error_outline,
    };
  }
}

class _FinalReportSummary extends StatelessWidget {
  const _FinalReportSummary({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final report = controller.finalReport!;
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.finalReportSummary,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text(strings.versionLine(report.metadata.version))),
            if (report.metadata.confirmedAt != null)
              Chip(
                label: Text(
                  strings.confirmedAtLine(
                    report.metadata.confirmedAt!.toIso8601String(),
                  ),
                ),
              ),
            if (report.metadata.refinedAt != null)
              Chip(
                label: Text(
                  strings.refinedAtLine(
                    report.metadata.refinedAt!.toIso8601String(),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (report.refinements.isEmpty)
          Text(strings.noRefinementsYet)
        else
          ...report.refinements.reversed.map(
            (pass) => ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(strings.refinementVersion(pass.version)),
              subtitle: Text(pass.refinedAt.toIso8601String()),
              childrenPadding: const EdgeInsets.only(left: 16, bottom: 12),
              children: [
                for (final insight in pass.improvedInsights)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('- $insight'),
                  ),
                if (pass.uncertaintyNotes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(strings.uncertaintyNotes),
                  ),
                  for (final note in pass.uncertaintyNotes)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('- $note'),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
