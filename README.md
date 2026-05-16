# Codebase Captain

Codebase Captain is a local-first Flutter desktop Linux app for codebase
analysis. This MVP uses IBM Bob Shell through a centralized CLI abstraction and
stores generated reports as JSON under each selected repository's
`.codebase_captain/` folder.

## MVP Status

- Left navigation shell with setup, repository, analysis, and settings screens.
- IBM/Ubuntu light and dark themes with local theme persistence.
- Bob setup checks, API-key storage abstraction, and inspection mode.
- Repository report persistence under `.codebase_captain/`.
- Repo Overview review/confirm flow.
- App Map filesystem browsing with local classification and Bob enrichment hooks.
- Local Frequency Analysis for Dart and JavaScript/TypeScript imports.
- Local Git Story branch and growth analysis.

## Development

Run checks:

```sh
flutter analyze
flutter test --timeout 30s --concurrency=1
flutter build linux
```

Bob must be installed separately and available as `bob` on `PATH` for generated
analysis. Tests use `FakeBobClient` and do not require a real Bob installation.
