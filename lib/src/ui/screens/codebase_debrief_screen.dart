import 'package:flutter/material.dart';

import '../../models/codebase_debrief.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class CodebaseDebriefScreen extends StatefulWidget {
  const CodebaseDebriefScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<CodebaseDebriefScreen> createState() => _CodebaseDebriefScreenState();
}

class _CodebaseDebriefScreenState extends State<CodebaseDebriefScreen> {
  final TextEditingController _notesController = TextEditingController();
  CodebaseDebriefReport? _loadedReport;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.codebaseDebriefReport;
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
                widget.controller.strings.codebaseDebrief,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.generateCodebaseDebriefReport,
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
                'No Codebase Debrief exists yet. Generate it to inspect implementation risk signals.',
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
                const SizedBox(height: 18),
                _FindingSection(
                  title: 'Critical findings',
                  findings: report.criticalFindings,
                  controller: widget.controller,
                ),
                _FindingSection(
                  title: 'Important findings',
                  findings: report.importantFindings,
                  controller: widget.controller,
                ),
                _FindingSection(
                  title: 'Minor findings',
                  findings: report.minorFindings,
                  controller: widget.controller,
                ),
                _FindingSection(
                  title: 'Refactor opportunities',
                  findings: report.refactorOpportunities,
                  controller: widget.controller,
                ),
                _FindingSection(
                  title: 'Redundancy findings',
                  findings: report.redundancyFindings,
                  controller: widget.controller,
                ),
                _FindingSection(
                  title: '12-Factor findings',
                  findings: report.twelveFactorFindings,
                  controller: widget.controller,
                ),
                if (report.uncertaintyNotes.isNotEmpty) ...[
                  Text(
                    'Uncertainty',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final note in report.uncertaintyNotes)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.help_outline),
                      title: Text(note),
                    ),
                ],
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
                          : () => widget.controller.updateCodebaseDebriefNotes(
                              _notesController.text,
                            ),
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save Notes'),
                    ),
                    FilledButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller.confirmTab(
                              AppSection.codebaseDebrief,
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

class _FindingSection extends StatelessWidget {
  const _FindingSection({
    required this.title,
    required this.findings,
    required this.controller,
  });

  final String title;
  final List<DebriefFinding> findings;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final visible = findings.where((finding) => !finding.hidden).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final finding in visible)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.report_problem_outlined),
              title: Text(finding.title),
              subtitle: Text(
                '${finding.message}\n${finding.evidencePaths.join(', ')} | ${(finding.confidence * 100).round()}%',
              ),
              trailing: TextButton(
                onPressed: controller.isBusy
                    ? null
                    : () => controller.hideDebriefFinding(finding.id),
                child: const Text('Hide'),
              ),
            ),
        ],
      ),
    );
  }
}
