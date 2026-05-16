import 'package:flutter/material.dart';

import '../../models/m_api.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class MApiScreen extends StatefulWidget {
  const MApiScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<MApiScreen> createState() => _MApiScreenState();
}

class _MApiScreenState extends State<MApiScreen> {
  ApiExposureClassification? _classification;
  bool _highConfidenceOnly = false;

  @override
  Widget build(BuildContext context) {
    final report = widget.controller.mApiReport;
    final routes = _routes(report?.routes ?? const []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.controller.strings.mApi,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.generateMApiReport,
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
                'No M-API report exists yet. Generate it to detect routes, outbound requests, and OpenAPI drafts.',
          )
        else
          Expanded(
            child: ListView(
              children: [
                _Summary(report: report),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 280,
                      child:
                          DropdownButtonFormField<ApiExposureClassification?>(
                            initialValue: _classification,
                            decoration: const InputDecoration(
                              labelText: 'Exposure',
                              prefixIcon: Icon(Icons.filter_alt_outlined),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All exposure classes'),
                              ),
                              ...ApiExposureClassification.values.map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value.label),
                                ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _classification = value),
                          ),
                    ),
                    FilterChip(
                      selected: _highConfidenceOnly,
                      avatar: const Icon(Icons.verified_outlined),
                      label: const Text('Confidence >= 70%'),
                      onSelected: (value) =>
                          setState(() => _highConfidenceOnly = value),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Routes', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (routes.isEmpty)
                  const StatusBanner(message: 'No routes match the filters.')
                else
                  _RoutesTable(controller: widget.controller, routes: routes),
                const SizedBox(height: 22),
                Text(
                  'Outbound Requests',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                _OutboundTable(requests: report.outboundRequests),
                if (report.uncertaintyNotes.isNotEmpty) ...[
                  const SizedBox(height: 18),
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
              ],
            ),
          ),
      ],
    );
  }

  List<MApiRoute> _routes(List<MApiRoute> routes) {
    return routes
        .where((route) {
          if (_classification != null && route.exposure != _classification) {
            return false;
          }
          if (_highConfidenceOnly && route.confidence < 0.7) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.report});

  final MApiReport report;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        Chip(label: Text('${report.routes.length} routes')),
        Chip(label: Text('${report.outboundRequests.length} outbound calls')),
        if (report.existingOpenApiFiles.isNotEmpty)
          Chip(
            label: Text(
              'Existing OpenAPI: ${report.existingOpenApiFiles.first}',
            ),
          ),
        if (report.generatedOpenApiPath != null)
          Chip(label: Text('Draft OpenAPI: ${report.generatedOpenApiPath}')),
      ],
    );
  }
}

class _RoutesTable extends StatelessWidget {
  const _RoutesTable({required this.controller, required this.routes});

  final AppController controller;
  final List<MApiRoute> routes;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Method')),
          DataColumn(label: Text('Path')),
          DataColumn(label: Text('Exposure')),
          DataColumn(label: Text('Auth/role notes')),
          DataColumn(label: Text('Handler')),
          DataColumn(label: Text('Source')),
          DataColumn(label: Text('Confidence')),
          DataColumn(label: Text('Review')),
        ],
        rows: [
          for (final route in routes)
            DataRow(
              cells: [
                DataCell(Text(route.method)),
                DataCell(SelectableText(route.path)),
                DataCell(Text(route.exposure.label)),
                DataCell(SizedBox(width: 260, child: Text(route.authNotes))),
                DataCell(Text(route.handler.isEmpty ? '-' : route.handler)),
                DataCell(Text('${route.sourceFile}:${route.line}')),
                DataCell(Text('${(route.confidence * 100).round()}%')),
                DataCell(
                  TextButton.icon(
                    onPressed: controller.isBusy
                        ? null
                        : () => _editRoute(context, route),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(route.reviewStatus),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _editRoute(BuildContext context, MApiRoute route) async {
    var exposure = route.exposure;
    final notes = TextEditingController(text: route.authNotes);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${route.method} ${route.path}'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<ApiExposureClassification>(
                  initialValue: exposure,
                  decoration: const InputDecoration(labelText: 'Exposure'),
                  items: ApiExposureClassification.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(value.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      exposure = value;
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Auth notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await controller.updateMApiRoute(
                  routeId: route.id,
                  exposure: exposure,
                  authNotes: notes.text,
                );
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save'),
            ),
          ],
        );
      },
    );
    notes.dispose();
  }
}

class _OutboundTable extends StatelessWidget {
  const _OutboundTable({required this.requests});

  final List<MApiOutboundRequest> requests;

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return const StatusBanner(message: 'No outbound HTTP requests detected.');
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Destination')),
          DataColumn(label: Text('Source')),
          DataColumn(label: Text('Method')),
          DataColumn(label: Text('Purpose')),
          DataColumn(label: Text('Confidence')),
        ],
        rows: [
          for (final request in requests)
            DataRow(
              cells: [
                DataCell(SelectableText(request.destination)),
                DataCell(Text('${request.sourceFile}:${request.line}')),
                DataCell(Text(request.method.isEmpty ? '-' : request.method)),
                DataCell(Text(request.purpose.isEmpty ? '-' : request.purpose)),
                DataCell(Text('${(request.confidence * 100).round()}%')),
              ],
            ),
        ],
      ),
    );
  }
}
