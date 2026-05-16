import 'package:flutter/material.dart';

import '../../models/naval_band.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class NavalBandScreen extends StatelessWidget {
  const NavalBandScreen({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    final report = controller.navalBandReport;
    final entrypoints = report?.entrypoints ?? const <NavalBandEntrypoint>[];
    final selected =
        report?.entrypointById(controller.selectedNavalBandEntrypointId) ??
        entrypoints.firstOrNull;
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.navalBand,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.navalBandDescription,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            _RuntimePill(controller: controller),
          ],
        ),
        const SizedBox(height: 18),
        if (controller.project == null)
          StatusBanner(
            message: strings.openRepositoryBeforeAnalysis,
            icon: Icons.info_outline,
          )
        else ...[
          _CommandBar(controller: controller, selected: selected),
          const SizedBox(height: 16),
          if (controller.navalBandRuntimeMessage != null) ...[
            StatusBanner(
              message: controller.navalBandRuntimeMessage!,
              icon: _statusIcon(controller.navalBandRuntimeStatus),
              accentColor: _statusColor(
                context,
                controller.navalBandRuntimeStatus,
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (controller.navalBandRuntimeOutput != null) ...[
            _RuntimeOutput(controller: controller),
            const SizedBox(height: 16),
          ],
          if (entrypoints.isEmpty)
            StatusBanner(
              message: strings.noNavalBandEntrypoints,
              icon: Icons.search_off_outlined,
            )
          else ...[
            Text(
              strings.detectedEntrypoints,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final entrypoint in entrypoints) ...[
              _EntrypointTile(
                controller: controller,
                entrypoint: entrypoint,
                selected: selected?.id == entrypoint.id,
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ],
    );
  }

  IconData _statusIcon(NavalBandRuntimeStatus status) {
    return switch (status) {
      NavalBandRuntimeStatus.offline => Icons.radio_button_unchecked,
      NavalBandRuntimeStatus.bootingUp => Icons.sync,
      NavalBandRuntimeStatus.online => Icons.check_circle_outline,
      NavalBandRuntimeStatus.error => Icons.error_outline,
    };
  }

  Color _statusColor(BuildContext context, NavalBandRuntimeStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      NavalBandRuntimeStatus.offline => scheme.outline,
      NavalBandRuntimeStatus.bootingUp => Colors.blue,
      NavalBandRuntimeStatus.online => Colors.green,
      NavalBandRuntimeStatus.error => scheme.error,
    };
  }
}

class _CommandBar extends StatelessWidget {
  const _CommandBar({required this.controller, required this.selected});

  final AppController controller;
  final NavalBandEntrypoint? selected;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    final canSpinUp =
        selected != null &&
        controller.navalBandRuntimeStatus != NavalBandRuntimeStatus.bootingUp &&
        controller.navalBandRuntimeStatus != NavalBandRuntimeStatus.online;
    final canSpinDown =
        controller.navalBandRuntimeStatus == NavalBandRuntimeStatus.online ||
        controller.navalBandRuntimeStatus == NavalBandRuntimeStatus.bootingUp;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: controller.isBusy
              ? null
              : controller.generateNavalBandReport,
          icon: const Icon(Icons.radar_outlined),
          label: Text(strings.analyzeEntrypoints),
        ),
        FilledButton.icon(
          onPressed: canSpinUp ? controller.spinUpNavalBandApp : null,
          icon: const Icon(Icons.play_arrow),
          label: Text(strings.spinUp),
        ),
        OutlinedButton.icon(
          onPressed: canSpinDown ? controller.spinDownNavalBandApp : null,
          icon: const Icon(Icons.stop),
          label: Text(strings.spinDown),
        ),
      ],
    );
  }
}

class _RuntimePill extends StatelessWidget {
  const _RuntimePill({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.navalBandRuntimeStatus;
    final color = switch (status) {
      NavalBandRuntimeStatus.offline => Theme.of(context).colorScheme.outline,
      NavalBandRuntimeStatus.bootingUp => Colors.blue,
      NavalBandRuntimeStatus.online => Colors.green,
      NavalBandRuntimeStatus.error => Theme.of(context).colorScheme.error,
    };
    final label = switch (status) {
      NavalBandRuntimeStatus.offline => controller.strings.offline,
      NavalBandRuntimeStatus.bootingUp => controller.strings.bootingUp,
      NavalBandRuntimeStatus.online => controller.strings.online,
      NavalBandRuntimeStatus.error => controller.strings.error,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 10),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _RuntimeOutput extends StatelessWidget {
  const _RuntimeOutput({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.error.withValues(alpha: 0.08),
          scheme.surface,
        ),
        border: Border.all(color: scheme.error.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.terminal, color: scheme.error, size: 18),
                const SizedBox(width: 8),
                Text(
                  controller.strings.errorOutput,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              controller.navalBandRuntimeOutput ?? '',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntrypointTile extends StatefulWidget {
  const _EntrypointTile({
    required this.controller,
    required this.entrypoint,
    required this.selected,
  });

  final AppController controller;
  final NavalBandEntrypoint entrypoint;
  final bool selected;

  @override
  State<_EntrypointTile> createState() => _EntrypointTileState();
}

class _EntrypointTileState extends State<_EntrypointTile> {
  late final TextEditingController _commandController;

  @override
  void initState() {
    super.initState();
    _commandController = TextEditingController(
      text: widget.entrypoint.commandPreview,
    );
  }

  @override
  void didUpdateWidget(covariant _EntrypointTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entrypoint.id != widget.entrypoint.id ||
        oldWidget.entrypoint.commandPreview !=
            widget.entrypoint.commandPreview) {
      _commandController.text = widget.entrypoint.commandPreview;
    }
  }

  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final entrypoint = widget.entrypoint;
    final strings = controller.strings;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: widget.selected
          ? scheme.primary.withValues(alpha: 0.08)
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: widget.selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => controller.selectNavalBandEntrypoint(entrypoint.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    widget.selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: widget.selected
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entrypoint.label,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(entrypoint.framework)),
                  Chip(
                    label: Text(
                      '${strings.confidence} ${(entrypoint.confidence * 100).round()}%',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                strings.command,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _commandController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.terminal),
                  suffixIcon: entrypoint.hasCommandOverride
                      ? const Icon(Icons.edit_note)
                      : null,
                ),
                onSubmitted: (value) =>
                    controller.updateNavalBandEntrypointCommand(
                      entrypointId: entrypoint.id,
                      command: value,
                    ),
              ),
              if (entrypoint.hasCommandOverride) ...[
                const SizedBox(height: 6),
                Text(
                  '${strings.detectedCommand}: ${entrypoint.detectedCommandPreview}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        controller.updateNavalBandEntrypointCommand(
                          entrypointId: entrypoint.id,
                          command: _commandController.text,
                        ),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(strings.saveCommand),
                  ),
                  OutlinedButton.icon(
                    onPressed: entrypoint.hasCommandOverride
                        ? () async {
                            await controller.resetNavalBandEntrypointCommand(
                              entrypoint.id,
                            );
                            _commandController.text =
                                entrypoint.detectedCommandPreview;
                          }
                        : null,
                    icon: const Icon(Icons.restore),
                    label: Text(strings.resetCommand),
                  ),
                ],
              ),
              if (entrypoint.evidence.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  strings.evidence,
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: scheme.primary),
                ),
                const SizedBox(height: 4),
                for (final item in entrypoint.evidence)
                  Text(item, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
