import 'package:flutter/material.dart';

import 'models/app_theme.dart';
import 'services/app_controller.dart';
import 'ui/screens/app_shell.dart';
import 'ui/themes/captain_themes.dart';

class CaptainApp extends StatelessWidget {
  const CaptainApp({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final selectedTheme = controller.selectedTheme;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: controller.strings.appName,
          theme: CaptainThemes.themeData(selectedTheme),
          darkTheme: CaptainThemes.themeData(
            selectedTheme.isDark ? selectedTheme : AppTheme.ibmDark,
          ),
          themeMode: selectedTheme.isDark ? ThemeMode.dark : ThemeMode.light,
          home: AppShell(controller: controller),
        );
      },
    );
  }
}
