import 'package:flutter/material.dart';

import '../../models/bob_message.dart';
import '../../services/app_controller.dart';
import '../themes/bob_message_colors.dart';
import '../widgets/status_banner.dart';

class BobMessagesScreen extends StatelessWidget {
  const BobMessagesScreen({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final messages = controller.bobMessages;
    final strings = controller.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.bobMessages,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            FilledButton.icon(
              onPressed:
                  messages.isEmpty || controller.bobMessageSessionPersisted
                  ? null
                  : controller.persistBobMessageSession,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                controller.bobMessageSessionPersisted
                    ? strings.sessionPersisted
                    : strings.persistSession,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          strings.repliesReceivedForSession,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (messages.isEmpty)
          StatusBanner(message: strings.noBobReplies)
        else
          Expanded(
            child: ListView.separated(
              itemCount: messages.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                return _BobMessageTile(
                  controller: controller,
                  message: messages[index],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _BobMessageTile extends StatelessWidget {
  const _BobMessageTile({required this.controller, required this.message});

  final AppController controller;
  final BobMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = BobMessageColors.of(context, message.severity);
    final strings = controller.strings;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  message.severity.isError
                      ? Icons.error_outline
                      : Icons.info_outline,
                  color: colors.foreground,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.title,
                        style: TextStyle(
                          color: colors.foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message.receivedAt.toLocal().toString(),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(message.body),
            if (message.repositoryPath != null) ...[
              const SizedBox(height: 8),
              SelectableText(strings.repositoryLine(message.repositoryPath!)),
            ],
            if (message.outputExcerpt.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                strings.output,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              SelectableText(message.outputExcerpt),
            ],
          ],
        ),
      ),
    );
  }
}
