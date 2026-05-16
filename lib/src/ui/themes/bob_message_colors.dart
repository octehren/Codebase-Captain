import 'package:flutter/material.dart';

import '../../models/bob_message.dart';

class BobMessageColors {
  const BobMessageColors({
    required this.background,
    required this.border,
    required this.foreground,
  });

  final Color background;
  final Color border;
  final Color foreground;

  static BobMessageColors of(
    BuildContext context,
    BobMessageSeverity severity,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = switch (severity) {
      BobMessageSeverity.error => scheme.error,
      BobMessageSeverity.info =>
        isDark ? const Color(0xFF7EE787) : const Color(0xFF0F7A34),
    };

    return BobMessageColors(
      background: Color.alphaBlend(
        foreground.withValues(alpha: isDark ? 0.18 : 0.10),
        scheme.surface,
      ),
      border: foreground.withValues(alpha: isDark ? 0.65 : 0.50),
      foreground: foreground,
    );
  }
}
