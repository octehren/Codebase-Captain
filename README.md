![alt text](CodebaseCaptain.png)

# Codebase Captain

Codebase Captain is a local-first Flutter desktop app for developers who need a
structured review of an existing codebase. It opens a repository on disk, runs a
mix of local static analysis and IBM Bob Shell prompts, and stores the resulting
reports inside that repository under `.codebase_captain/`.

The app is designed for codebase discovery and review rather than remote
indexing. Local analysis works without Bob for filesystem, dependency, and Git
signals. Bob is used when configured for generated summaries, enrichment, route
classification, test/debrief refinement, and final report refinement.

## Install & Run

```bash
# Clone repo.
git clone https://github.com/octehren/Codebase-Captain

# Makes sure install script has execution permissions.
chmod +x ./Codebase-Captain/scripts/install_and_run.sh

# Run the install script; will check for flutter installed locally & will install stable flutter if not present.
./Codebase-Captain/scripts/install_and_run.sh 

```

## Typical Workflow

1. Configure IBM Bob with an API key, or continue in inspection mode to view
   existing reports.
2. Open a local repository from the Repository tab, or clone an external Git
   URI into a local folder and open the cloned copy.
3. Generate and confirm the Repo Overview. The confirmed overview becomes the
   trusted context for later prompts.
4. Run selected analyses or perform a full analysis.
5. Use Naval Band to inspect detected launch commands and start or stop the
   analyzed app locally when an entrypoint is available.
6. Review, edit, confirm, or skip selected report tabs.
7. Use Final Review to capture the selected reports, add user edits, optionally
   refine with Bob, and export Markdown or JSON.

## Tabs

### Repository

Opens a local repository or clones an external Git URI before opening the cloned
copy. External clones default to `~/Documents/codebase_captain_cloned_repos/`,
and the destination folder can be changed before cloning. The tab also tracks
recent projects, shows the report directory, Git detection, AGENTS.md
detection, and shortcut status for each tab. Opening a repository prepares
`.codebase_captain/`, loads existing reports, marks stale reports when the
source fingerprint changes, and auto-generates missing local reports for App
Map, Frequency Analysis, Git Story, and Naval Band.

This tab can also run the initial Bob overview or perform the full analysis. If
the generated report folder is not ignored, the app offers to add
`.codebase_captain/` to the target repository's `.gitignore`.

### Repo Overview

Uses Bob to generate the high-level repository classification, overview, main
features, main requirements, and uncertainty notes. The user reviews and edits
the generated content before confirming it. Confirmed overview content is reused
by later analysis and final-report refinement.

When the target repository has an `AGENTS.md`, Bob prompts are told to treat it
as authoritative project guidance.

### App Map

Builds a local filesystem tree while ignoring common generated or dependency
folders. Files and folders are classified into broad types such as logic,
structure, declarations, tests, and generic files.

Selecting an item shows local summaries and uncertainty notes. Individual files
can be enriched with Bob when Bob is available, and enriched summaries are
cached by file path and modified timestamp.

### Frequency Analysis

Parses Dart and JavaScript/TypeScript imports locally. The tab ranks internal
files and third-party packages by direct and indirect reuse, shows referencing
files, supports filtering and sorting, and flags suspected unused declared
dependencies. Unused dependency results are intentionally treated as suspected
because dynamic imports and framework conventions can hide usage.

### Git Story

Uses local Git commands to summarize repository history. It identifies the
default branch, branch descriptions, changed files, and growth-heavy commits
with insertions, deletions, and files changed. Non-Git folders produce a report
with uncertainty notes instead of failing the app.

### Naval Band

Detects runnable entrypoint commands from static repository evidence. The local
pass finds Python app objects and produces uvicorn-compatible commands such as
`python -m uvicorn app.main:app --reload`.

From this tab the analyzed app can be spun up or down locally. Runtime state is
shown as offline, booting up, online, or error. Failed commands surface captured
stderr/stdout on screen. Detected commands can be manually edited before
launch, with the original detected command kept available for reset.

### M-API

Maps machine-facing API surfaces. Local heuristics detect inbound routes,
outbound HTTP requests, existing OpenAPI files, and a draft OpenAPI document
when no OpenAPI file exists. Bob enrichment can classify detected routes by
exposure, authorization needs, confidence, and supporting evidence.

Users can review and edit route exposure and auth notes. The app does not
invent routes; it classifies only what local extraction found.

### Test Tester

Grades the test codebase independently from implementation quality. It detects
test files and frameworks, estimates or reads coverage signals, reports
strengths and weaknesses, and highlights flakiness, side-effect, mock-quality,
and missing requirement coverage concerns.

Findings can be hidden during review, reviewer notes can be saved, and the tab
can be confirmed for inclusion in the final report.

### Codebase Debrief

Reviews implementation risk signals outside of test files. It reports an
overall grade, critical/important/minor findings, refactor opportunities,
redundancy signals, and 12-Factor concerns. Examples include hardcoded
secret-like values, broad exception handling, hardcoded environment URLs, large
files, duplicated literals, and missing dependency or logging signals.

Findings are candidates for human review, not proof of defects. Users can hide
items, save notes, and confirm the report.

### Final Review

Coordinates final report assembly. Selected tabs must be reviewed, confirmed,
or explicitly skipped before the final report can be confirmed. The final report
stores selected tab states, report snapshots, user edits, uncertainty notes,
hidden item counts, and refinement passes.

After confirmation, Bob can refine the final report using only supplied
evidence and confirmed content. Exports are written as Markdown or JSON under
`.codebase_captain/exports/`.

### Bob Messages

Shows Bob request results and errors from the current app session, including
repository context and output excerpts. Sessions can be persisted through the
settings store for later inspection.

The sidebar also shows a small activity indicator beside the Codebase Captain
logo while Bob-backed work is running.

### Commodore Mode

Placeholder tab for future automated code operations. It is intentionally not
implemented.

### Settings

Controls theme, language, current project information, generated report cleanup,
and IBM Bob health. It can re-check Bob, clear the saved API key, and delete
known Codebase Captain report files from the loaded repository without touching
other repository files.

## Local Report Storage

Reports are written to the selected repository:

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

The repository stores all reports as JSON so they can be inspected, copied, or
deleted without a service dependency.

## Architecture

The app uses a simple controller/service/model split:

```text
lib/
|-- main.dart
`-- src/
    |-- app.dart
    |-- models/
    |-- services/
    |   |-- app_controller.dart
    |   |-- bob_client.dart
    |   |-- local_analysis_service.dart
    |   |-- naval_band_runtime_service.dart
    |   |-- repository_clone_service.dart
    |   `-- report_repository.dart
    `-- ui/
        |-- screens/
        |-- themes/
        `-- widgets/
```

- `AppController` owns app state, tab selection, review state, async operation
  flow, and persistence orchestration.
- `LocalAnalysisService` performs local analysis and owns Bob prompt generation.
- `NavalBandRuntimeService` starts and stops analyzed-app entrypoints detected
  by static launch analysis.
- `RepositoryCloneService` clones external Git URIs into local folders before
  the regular repository-opening flow continues.
- `ReportRepository` reads and writes `.codebase_captain/` report files.
- `BobClient` abstracts the real Bob subprocess integration and test doubles.
- UI screens observe `AppController` and keep business logic in services.

## Requirements

- Flutter SDK with Dart `^3.11.4`
- Linux desktop environment for the primary supported target
- Git CLI available on `PATH` for external repository cloning and Git Story
- IBM Bob Shell installed as `bob` on `PATH` for generated analysis
- IBM Bob API key for non-interactive Bob usage

Inspection mode can open existing reports without a configured Bob installation.
Tests use `FakeBobClient` and do not require Bob.

## Development

For a first-time local run, use the helper script. It installs Flutter stable
into `$HOME/development/flutter` if `flutter` is not already available:

```sh
./scripts/install_and_run.sh
```

```sh
flutter analyze
flutter test --timeout 30s --concurrency=1
flutter build linux
flutter run -d linux
```

Use `--concurrency=1` for tests because several tests exercise filesystem
state.
