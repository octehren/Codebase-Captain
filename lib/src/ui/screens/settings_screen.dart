import 'package:flutter/material.dart';

import '../../models/app_language.dart';
import '../../models/app_theme.dart';
import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final health = controller.bobHealthStatus;
    final strings = controller.strings;
    final project = controller.project;
    return ListView(
      children: [
        Text(
          strings.settings,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 20),
        Text(strings.theme, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<AppTheme>(
          key: ValueKey(controller.selectedTheme),
          initialValue: controller.selectedTheme,
          decoration: InputDecoration(
            labelText: strings.applicationTheme,
            prefixIcon: const Icon(Icons.palette_outlined),
          ),
          items: AppTheme.values
              .map(
                (theme) => DropdownMenuItem(
                  value: theme,
                  child: Text(strings.themeLabel(theme)),
                ),
              )
              .toList(),
          onChanged: (theme) {
            if (theme != null) {
              controller.setTheme(theme);
            }
          },
        ),
        const SizedBox(height: 24),
        Text(strings.language, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<AppLanguage>(
          key: ValueKey(controller.selectedLanguage),
          initialValue: controller.selectedLanguage,
          decoration: InputDecoration(
            labelText: strings.applicationLanguage,
            prefixIcon: const Icon(Icons.language),
          ),
          items: AppLanguage.values
              .map(
                (language) => DropdownMenuItem(
                  value: language,
                  child: Text(language.label),
                ),
              )
              .toList(),
          onChanged: (language) {
            if (language != null) {
              controller.setLanguage(language);
            }
          },
        ),
        const SizedBox(height: 24),
        Text(
          strings.currentLoadedProject,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (project == null)
          StatusBanner(message: strings.noProjectLoaded)
        else
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _projectDisplayName(project.repositoryPath),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(project.repositoryPath),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          strings.gatheredInformation,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        StatusBanner(
          icon: Icons.info_outline,
          message: strings.deleteGatheredInformationHelp,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: controller.isBusy || project == null
                ? null
                : () => _confirmDeleteGatheredInformation(context),
            icon: const Icon(Icons.delete_outline),
            label: Text(strings.deleteGatheredInformation),
          ),
        ),
        const SizedBox(height: 24),
        Text(strings.ibmBob, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        StatusBanner(
          icon: health?.ready == true
              ? Icons.verified_outlined
              : Icons.warning_amber_outlined,
          isError: health?.isInstalled == false,
          message: health == null
              ? strings.bobNotChecked
              : [
                  strings.bobHealthMessage(health),
                  if (health.version != null)
                    '${strings.version}: ${health.version}',
                  controller.hasSavedApiKey
                      ? strings.apiKeySavedLocally
                      : strings.noApiKeySaved,
                ].join('\n'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: controller.isBusy ? null : controller.checkBob,
              icon: const Icon(Icons.terminal),
              label: Text(strings.checkBob),
            ),
            OutlinedButton.icon(
              onPressed: controller.isBusy ? null : controller.clearApiKey,
              icon: const Icon(Icons.key_off_outlined),
              label: Text(strings.clearApiKey),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _confirmDeleteGatheredInformation(BuildContext context) async {
    final strings = controller.strings;
    final project = controller.project;
    if (project == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(strings.deleteGatheredInformationTitle),
          content: Text(
            strings.deleteGatheredInformationMessage(project.reportDirectory),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.delete_outline),
              label: Text(strings.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    await controller.deleteGatheredInformation();
    if (!context.mounted || controller.errorMessage != null) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(controller.strings.gatheredInformationDeleted)),
    );
  }

  String _projectDisplayName(String path) {
    final segments = path
        .split(RegExp(r'[/\\]'))
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return segments.isEmpty ? path : segments.last;
  }
}
