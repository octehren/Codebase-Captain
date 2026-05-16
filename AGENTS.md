# AGENTS.md

This file provides guidance to agents working in this repository.

## Project Overview

**Codebase Captain** is a local-first Flutter desktop application for codebase
analysis and developer review. It opens a repository from disk or clones an
external Git URI into a local folder, runs local analysis plus IBM Bob Shell
prompts when Bob is configured, and stores all generated artifacts inside the
analyzed repository's `.codebase_captain/` directory.

The project has moved beyond the original MVP. In addition to repository
overview, app map, frequency analysis, and Git story reports, it now includes
M-API analysis, Test Tester, Codebase Debrief, final report review/export,
Bob message logging, source-staleness tracking, AGENTS.md-aware Bob prompts,
recent projects, language selection, Naval Band entrypoint detection/runtime
control, and generated-information cleanup.

### Core Technologies

- **Flutter / Dart** - Cross-platform UI framework and application language
- **IBM Bob Shell** - External CLI dependency for generated and enriched
  analysis
- **JSON** - Local report and settings storage format
- **Git CLI** - External clone support, local history inspection for Git Story,
  and repository metadata
- **Process APIs** - Local runtime launch/stop control for detected entrypoints

### Architecture

The application follows a controller/service/model split:

```text
lib/
|-- main.dart
`-- src/
    |-- app.dart                 # Root MaterialApp and dependency injection
    |-- models/                  # Immutable report and settings models
    |   |-- bob_models.dart
    |   |-- repo_overview.dart
    |   |-- app_map.dart
    |   |-- frequency_analysis.dart
    |   |-- git_story.dart
    |   |-- m_api.dart
    |   |-- test_tester.dart
    |   |-- codebase_debrief.dart
    |   |-- final_report.dart
    |   |-- tab_state.dart
    |   `-- ...
    |-- services/
    |   |-- app_controller.dart        # Main ChangeNotifier state controller
    |   |-- bob_client.dart            # Bob Shell subprocess abstraction
    |   |-- local_analysis_service.dart
    |   |-- naval_band_runtime_service.dart
    |   |-- repository_clone_service.dart # External Git clone support
    |   |-- report_repository.dart
    |   |-- app_settings_store.dart
    |   |-- bob_setup_store.dart
    |   `-- folder_picker_service.dart
    `-- ui/
        |-- screens/
        |-- widgets/
        `-- themes/
```

`AppController` owns app state and orchestration. Business logic belongs in
services. Models should remain data-only with `fromJson`/`toJson` support.
Screens should observe the controller and delegate work back to it.

## Current Feature Surface

### Repository And Setup

- Bob setup supports API-key storage, health checks, and inspection mode.
- Repository selection supports local folders by default or an external Git URI
  cloned into a user-selected local parent folder. The default clone parent is
  `~/Documents/codebase_captain_cloned_repos/`.
- Repository opening prepares `.codebase_captain/`, loads existing reports,
  remembers recent projects, detects Git repositories, detects `AGENTS.md`, and
  offers to add `.codebase_captain/` to the target repo `.gitignore`.
- Opening a repository auto-generates missing local App Map, Frequency
  Analysis, Git Story, and Naval Band reports.
- Existing reports are marked stale when the source fingerprint changes.
- The sidebar shows Bob activity beside the Codebase Captain logo while
  Bob-backed work is running.

### Report Tabs

- **Repo Overview**: Bob-generated classification, overview, features,
  requirements, and uncertainty notes. Users review and confirm the overview;
  confirmed content feeds later prompts.
- **App Map**: local filesystem classification and tree browsing with optional
  Bob enrichment for selected files. Enriched file summaries are cached by path
  and modified timestamp.
- **Frequency Analysis**: local Dart and JavaScript/TypeScript import parsing,
  direct/indirect internal reuse, third-party package reuse, filtering,
  sorting, pagination, and suspected unused declared dependencies.
- **Git Story**: local Git branch summaries and growth-heavy commits, with
  graceful uncertainty notes for non-Git folders.
- **Naval Band**: local static launch analysis, focused first on FastAPI
  `FastAPI()` app objects and uvicorn commands, plus runtime spin up/down with
  offline/booting up/online/error feedback. Failed commands display captured
  stderr/stdout. Users can manually override detected commands and reset back
  to the detected command.
- **M-API**: local inbound route and outbound HTTP request extraction, existing
  OpenAPI discovery, draft OpenAPI generation, optional Bob route exposure
  enrichment, and user-editable auth/exposure notes.
- **Test Tester**: test-codebase grading, test framework detection, measured or
  estimated coverage, flakiness/side-effect/mock findings, missing requirement
  coverage, hideable findings, reviewer notes, and confirmation.
- **Codebase Debrief**: implementation risk grading, critical/important/minor
  findings, refactor opportunities, redundancy findings, 12-Factor signals,
  hideable findings, reviewer notes, and confirmation.
- **Final Review**: selected tab review states, mark reviewed/confirm/skip
  workflow, final report confirmation, hidden-item counts, Bob refinement, and
  Markdown/JSON export.
- **Bob Messages**: session-scoped Bob replies and errors with optional
  persistence.
- **Commodore Mode**: roadmap placeholder only; do not imply it is functional.
- **Settings**: theme, language, current project display, generated-information
  deletion, Bob health check, and API-key clearing.

### Review And Finalization

Report review state is stored as `TabConfirmationState` in
`tab_confirmation_states.json`.

- `generated`: report exists but has not been reviewed.
- `reviewed`: user marked the tab reviewed.
- `confirmed`: user confirmed the tab content.
- `skipped`: user explicitly excluded the selected tab from finalization.
- `stale`: source fingerprint changed after report generation.
- `failed`: selected tab generation failed and stores a failure message.

The final report can be confirmed only after the repo overview is confirmed and
all selected non-overview tabs are reviewed, confirmed, or skipped.

## Bob Shell Integration

The application communicates with Bob Shell through the `BobClient`
abstraction:

- **RealBobClient** spawns `bob` with API-key auth, optional chat mode,
  repository include directories, non-streaming prompts, timeout handling,
  JSON extraction, debug logging, and session message notifications.
- **FakeBobClient** is used by tests so test runs do not require Bob.

### Command Shape

```dart
final args = <String>[
  '--auth-method',
  'api-key',
  '--hide-intermediary-output',
  if (request.mode != null) ...['--chat-mode', request.mode!],
  if (includedDirectory != null) ...[
    '--include-directories',
    includedDirectory,
  ],
  '--prompt',
  request.prompt,
];
```

`--include-directories` takes a direct path with no `@` prefix. When a
repository is included, Bob runs with that directory as the working directory.

### Mode Selection

- **ask**: analysis questions, JSON responses, route classification, report
  refinement, file summaries.
- **code**: future code generation tasks.
- **plan**: future planning or architecture discussions.
- **advanced**: future complex multi-step operations.

### Prompt Conventions

When editing prompts in `LocalAnalysisService`:

1. Keep prompts concise and grounded in local evidence.
2. Provide an exact JSON schema whenever `expectJson: true`.
3. Validate Bob output before applying it to reports.
4. Do not invent routes, requirements, features, or behavior that was not found
   locally or supplied in confirmed evidence.
5. If the target repository has `AGENTS.md`, include guidance telling Bob to
   respect it for architecture, conventions, security, and testing context.
6. Preserve user-confirmed content during final report refinement.

## Report Storage

All repository-specific reports are stored below `.codebase_captain/` in the
analyzed repository:

```text
repository/
`-- .codebase_captain/
    |-- project_metadata.json
    |-- bob_setup_status.json
    |-- repo_overview.json
    |-- app_map.json
    |-- frequency_analysis.json
    |-- git_story.json
    |-- naval_band.json
    |-- m_api.json
    |-- test_tester.json
    |-- codebase_debrief.json
    |-- final_report.json
    |-- tab_confirmation_states.json
    |-- app_map_summary_cache.json
    |-- m_api/
    |   `-- openapi_draft.json
    `-- exports/
        |-- final_report_v*.md
        `-- final_report_v*.json
```

`ReportRepository.deleteGeneratedReports` deletes only known Codebase Captain
files and refuses to delete anything outside a `.codebase_captain` directory.

Legacy filenames from early storage drafts may still be recognized during
cleanup:

- `tab_states.json`
- `summary_cache.json`

## Building And Running

### Prerequisites

- Flutter SDK with Dart `^3.11.4`
- Linux desktop environment for the primary supported target
- Git CLI available on `PATH` for external repository cloning and Git Story
- IBM Bob Shell available as `bob` on `PATH` for generated analysis
- IBM Bob API key for non-interactive Bob usage

### Development Commands

```bash
flutter analyze
flutter test --timeout 30s --concurrency=1
flutter build linux
flutter run -d linux
```

Tests use `FakeBobClient`; a real Bob installation is not required. Keep
`--concurrency=1` for tests because filesystem-heavy tests can race when run in
parallel.

## Development Conventions

### State Management

- `AppController` extends `ChangeNotifier` and is the single app state source.
- UI screens use `AnimatedBuilder` through the app shell and call controller
  methods for actions.
- Async controller operations should use `_run()` for busy state, errors, and
  notifications.
- Report generation should update both the report model and tab review state.
- Preserve existing stale/fingerprint behavior when adding report types.

### Error Handling

- Use `AnalysisException` for domain-level analysis failures.
- Bob failures should become user-visible messages without crashing the app.
- Selected-tab generation should mark the tab `failed` and preserve the failure
  message.
- Local analysis should degrade to uncertainty notes where practical.

### File Organization

- **Models**: pure data classes with JSON serialization.
- **Services**: business logic, local analysis, subprocess integration, and
  persistence.
- **Screens**: full-tab views that render controller state.
- **Widgets/themes**: reusable UI pieces and theme definitions.

### UI Style

- Follow existing Material 3 desktop patterns.
- Keep screens work-focused and dense enough for review workflows.
- Use existing IBM/Ubuntu theme and localization patterns.
- Avoid placing business logic in widgets when it belongs in a service or the
  controller.

## Common Tasks

### Adding A New Report Type

1. Create the model in `lib/src/models/` with `fromJson`/`toJson`.
2. Add generation logic to `LocalAnalysisService`.
3. Add save/load methods to `ReportRepository` and include the filename in
   generated cleanup.
4. Add an `AppSection` entry in `app_controller.dart`.
5. Add controller state, load/generate methods, tab-state updates, stale
   handling, final report snapshots, and selected-tab behavior if the report can
   be finalized.
6. Add a screen in `lib/src/ui/screens/` and register it in `AppShell`.
7. Add labels/tooltips/localized strings in `AppStrings`.
8. Update README.md and this AGENTS.md if the new feature changes user or agent
   workflows.
9. Add or update tests using `FakeBobClient`.

### Modifying Bob Prompts

1. Locate the prompt in `LocalAnalysisService`.
2. Keep the prompt evidence-based and token-conscious.
3. Keep the JSON schema synchronized with the target model.
4. Use the appropriate Bob mode, usually `ask`.
5. Include `AGENTS.md` guidance when repository-specific instructions should
   influence Bob output.
6. Test both success and failure paths with `FakeBobClient`.

### Adding New Themes Or Languages

1. Add theme values in `lib/src/models/app_theme.dart` and
   `lib/src/ui/themes/captain_themes.dart`, or language values in
   `lib/src/models/app_language.dart`.
2. Extend `AppStrings` for user-visible text.
3. Persist selection through `AppSettingsStore`.

## Platform Notes

### Linux Desktop

- Folder picking uses `zenity` through `ZenityFolderPickerService`.
- Bob Shell must be installed separately and available on `PATH`.
- Settings and API-key storage are local.

### Generated Flutter Platforms

Android, iOS, macOS, Windows, web, and Linux platform folders exist from the
Flutter scaffold. Linux is the active desktop target. Broader platform support
will require platform-specific folder picking and Bob availability decisions.
