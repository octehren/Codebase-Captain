enum AppLanguage {
  english('en', 'English'),
  spanish('es', 'Español');

  const AppLanguage(this.key, this.label);

  final String key;
  final String label;

  static AppLanguage fromKey(String? key) {
    return AppLanguage.values.firstWhere(
      (language) => language.key == key,
      orElse: () => AppLanguage.english,
    );
  }
}
