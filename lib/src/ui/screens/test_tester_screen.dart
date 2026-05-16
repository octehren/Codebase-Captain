import 'package:flutter/material.dart';

import '../../models/test_tester.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class TestTesterScreen extends StatefulWidget {
  const TestTesterScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<TestTesterScreen> createState() => _TestTesterScreenState();
}

class _TestTesterScreenState extends State<TestTesterScreen> {
  final TextEditingController _notesController = TextEditingController();
  TestTesterReport? _loadedReport;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.testTesterReport;
    if (report != null && report != _loadedReport) {
      _loadedReport = report;
      _notesController.text = report.userNotes;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.controller.strings.testTester,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.generateTestTesterReport,
              icon: const Icon(Icons.refresh),
              label: Text(widget.controller.strings.generate),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.controller.project == null)
          StatusBanner(
            message: widget.controller.strings.openRepositoryBeforeAnalysis,
          )
        else if (report == null)
          const StatusBanner(
            message:
                'No Test Tester report exists yet. Generate it to grade the test codebase.',
          )
        else
          Expanded(
            child: ListView(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('Grade ${report.grade}')),
                    Chip(
                      label: Text(
                        '${report.coveragePercent.toStringAsFixed(1)}% ${report.coverageIsMeasured ? 'measured' : 'estimated'} coverage',
                      ),
                    ),
                    Chip(label: Text('${report.testFiles.length} test files')),
                    if (report.hiddenFindingCount > 0)
                      Chip(
                        label: Text(
                          '${report.hiddenFindingCount} items hidden',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(report.summary),
                const SizedBox(height: 16),
                _StringSection(title: 'Strengths', items: report.strengths),
                _StringSection(title: 'Weaknesses', items: report.weaknesses),
                _StringSection(
                  title: 'Flaky test risks',
                  items: report.flakyTestRisks,
                ),
                _StringSection(
                  title: 'Side-effect risks',
                  items: report.sideEffectRisks,
                ),
                _StringSection(
                  title: 'Mock quality',
                  items: report.mockQualityFindings,
                ),
                _StringSection(
                  title: 'Missing coverage areas',
                  items: report.missingCoverageAreas,
                ),
                Text(
                  'Findings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...report.findings
                    .where((finding) => !finding.hidden)
                    .map(
                      (finding) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.science_outlined),
                        title: Text(finding.message),
                        subtitle: Text(
                          '${finding.category} | ${finding.sourceFile ?? 'repo'} | ${(finding.confidence * 100).round()}%',
                        ),
                        trailing: TextButton(
                          onPressed: widget.controller.isBusy
                              ? null
                              : () => widget.controller.hideTestFinding(
                                  finding.id,
                                ),
                          child: const Text('Hide'),
                        ),
                      ),
                    ),
                if (report.findings.where((finding) => !finding.hidden).isEmpty)
                  const StatusBanner(message: 'No visible findings.'),
                const SizedBox(height: 18),
                TextField(
                  controller: _notesController,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Reviewer notes',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller.updateTestTesterNotes(
                              _notesController.text,
                            ),
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save Notes'),
                    ),
                    FilledButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller.confirmTab(
                              AppSection.testTester,
                            ),
                      icon: const Icon(Icons.verified_outlined),
                      label: const Text('Confirm Report'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StringSection extends StatelessWidget {
  const _StringSection({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final item in items)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.circle_outlined, size: 14),
              title: Text(item),
            ),
        ],
      ),
    );
  }
}
