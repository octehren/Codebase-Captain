import 'package:flutter/material.dart';

import '../../models/repo_overview.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class RepoOverviewScreen extends StatefulWidget {
  const RepoOverviewScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<RepoOverviewScreen> createState() => _RepoOverviewScreenState();
}

class _RepoOverviewScreenState extends State<RepoOverviewScreen> {
  final TextEditingController _classificationController =
      TextEditingController();
  final TextEditingController _overviewController = TextEditingController();
  final TextEditingController _featuresController = TextEditingController();
  final TextEditingController _requirementsController = TextEditingController();
  RepoOverviewReport? _loadedReport;

  @override
  void dispose() {
    _classificationController.dispose();
    _overviewController.dispose();
    _featuresController.dispose();
    _requirementsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.repoOverview;
    final strings = widget.controller.strings;
    if (report != _loadedReport && report != null) {
      _load(report);
    }
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.repoOverview,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.startAnalysis,
              icon: const Icon(Icons.travel_explore),
              label: Text(strings.analyzeYoHo),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.controller.project == null)
          StatusBanner(message: strings.openRepositoryBeforeOverview)
        else if (report == null)
          StatusBanner(message: strings.noOverviewReport)
        else ...[
          if (report.metadata.confirmedByUser)
            StatusBanner(
              icon: Icons.verified_outlined,
              message: strings.overviewConfirmed,
            )
          else
            StatusBanner(
              icon: Icons.edit_note,
              message: strings.reviewGeneratedOverview,
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _classificationController,
            decoration: InputDecoration(labelText: strings.classificationLabel),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _overviewController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(labelText: strings.overview),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _featuresController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: strings.mainFeatures,
              helperText: strings.oneItemPerLine,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _requirementsController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: strings.mainRequirements,
              helperText: strings.oneItemPerLine,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: widget.controller.isBusy ? null : _confirm,
              icon: const Icon(Icons.verified_outlined),
              label: Text(strings.confirmOverview),
            ),
          ),
          if (report.generated.uncertaintyNotes.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              strings.uncertaintyNotes,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            ...report.generated.uncertaintyNotes.map(
              (note) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.help_outline),
                title: Text(note),
              ),
            ),
          ],
          if (report.metadata.confirmedByUser) ...[
            const SizedBox(height: 24),
            _AnalysisChecklist(controller: widget.controller),
          ],
        ],
      ],
    );
  }

  void _load(RepoOverviewReport report) {
    _loadedReport = report;
    final content = report.confirmed ?? report.generated;
    _classificationController.text = content.classificationLabel;
    _overviewController.text = content.overview;
    _featuresController.text = content.mainFeatures.join('\n');
    _requirementsController.text = content.mainRequirements.join('\n');
  }

  Future<void> _confirm() async {
    await widget.controller.confirmOverview(
      RepoOverviewContent(
        classificationLabel: _classificationController.text.trim(),
        overview: _overviewController.text.trim(),
        mainFeatures: _lines(_featuresController.text),
        mainRequirements: _lines(_requirementsController.text),
        uncertaintyNotes:
            widget.controller.repoOverview?.generated.uncertaintyNotes ??
            const [],
      ),
    );
  }

  List<String> _lines(String value) {
    return value
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }
}

class _AnalysisChecklist extends StatelessWidget {
  const _AnalysisChecklist({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    const sections = [
      AppSection.repoOverview,
      AppSection.appMap,
      AppSection.frequencyAnalysis,
      AppSection.gitStory,
    ];
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.availableTabs,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        ...sections.map(
          (section) => CheckboxListTile(
            value: controller.selectedAnalysisTabs[section] ?? true,
            onChanged: section == AppSection.repoOverview
                ? null
                : (value) => controller.setAnalysisTabSelected(
                    section,
                    value ?? false,
                  ),
            title: Text(controller.sectionLabel(section)),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: controller.isBusy ? null : controller.runSelectedTabs,
          icon: const Icon(Icons.playlist_add_check),
          label: Text(strings.runSelectedTabs),
        ),
      ],
    );
  }
}
