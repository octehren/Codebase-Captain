import 'package:flutter/material.dart';

import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final TextEditingController _apiKeyController = TextEditingController();

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final health = widget.controller.bobHealthStatus;
    final strings = widget.controller.strings;
    return ListView(
      children: [
        Text(
          strings.ibmBobSetup,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          strings.bobSetupDescription,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _apiKeyController,
          obscureText: true,
          decoration: InputDecoration(
            labelText: strings.ibmBobApiKey,
            prefixIcon: const Icon(Icons.key_outlined),
          ),
          onSubmitted: widget.controller.saveApiKeyAndCheck,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : () => widget.controller.saveApiKeyAndCheck(
                      _apiKeyController.text,
                    ),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(strings.saveAndCheckBob),
            ),
            OutlinedButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.checkBob,
              icon: const Icon(Icons.terminal),
              label: Text(strings.checkBobCommand),
            ),
            TextButton.icon(
              onPressed: widget.controller.isBusy
                  ? null
                  : widget.controller.continueInInspectionMode,
              icon: const Icon(Icons.visibility_outlined),
              label: Text(strings.continueInInspectionMode),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (health != null)
          StatusBanner(
            icon: health.ready
                ? Icons.verified_outlined
                : Icons.warning_amber_outlined,
            isError: !health.isInstalled,
            message: [
              strings.bobHealthMessage(health),
              if (health.version != null)
                '${strings.version}: ${health.version}',
              if (!health.isConfigured) strings.apiKeyAuthRequired,
            ].where((line) => line.isNotEmpty).join('\n'),
          ),
      ],
    );
  }
}
