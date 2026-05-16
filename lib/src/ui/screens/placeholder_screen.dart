import 'package:flutter/material.dart';

import '../../services/app_controller.dart';
import '../widgets/status_banner.dart';

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    required this.controller,
    required this.section,
    super.key,
  });

  final AppController controller;
  final AppSection section;

  @override
  Widget build(BuildContext context) {
    final sectionLabel = controller.sectionLabel(section);
    return ListView(
      children: [
        Text(sectionLabel, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        StatusBanner(
          icon: Icons.construction_outlined,
          message: controller.strings.placeholderMessage(sectionLabel),
        ),
      ],
    );
  }
}
