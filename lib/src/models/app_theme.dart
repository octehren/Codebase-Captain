enum AppTheme {
  ibmLight('ibm_light', 'IBM Light', false, ThemeFamily.ibm),
  ibmDark('ibm_dark', 'IBM Dark', true, ThemeFamily.ibm),
  ubuntuLight('ubuntu_light', 'Ubuntu Light', false, ThemeFamily.ubuntu),
  ubuntuDark('ubuntu_dark', 'Ubuntu Dark', true, ThemeFamily.ubuntu);

  const AppTheme(this.key, this.label, this.isDark, this.family);

  final String key;
  final String label;
  final bool isDark;
  final ThemeFamily family;

  static AppTheme fromKey(String? key) {
    return AppTheme.values.firstWhere(
      (theme) => theme.key == key,
      orElse: () => AppTheme.ibmLight,
    );
  }
}

enum ThemeFamily { ibm, ubuntu }
