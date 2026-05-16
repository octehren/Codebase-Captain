# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Project Overview

**Codebase Captain** is a local-first Flutter desktop application for Linux that provides codebase analysis capabilities. The application integrates with IBM Bob Shell (a CLI tool) to generate comprehensive repository insights while maintaining a local-first architecture where all reports are stored as JSON files within each analyzed repository's `.codebase_captain/` directory.

### Core Technologies

- **Flutter 3.11.4+** - Cross-platform UI framework (targeting Linux desktop)
- **Dart** - Primary programming language
- **IBM Bob Shell** - External CLI dependency for AI-powered code analysis
- **JSON** - Report storage format

### Architecture

The application follows a clean architecture pattern with clear separation of concerns:

```
lib/
├── main.dart                    # Application entry point with dependency injection
├── src/
    ├── app.dart                 # Root MaterialApp widget
    ├── models/                  # Data models and domain entities
    │   ├── bob_models.dart      # Bob Shell integration models (BobPromptRequest, BobResult, BobHealthStatus)
    │   ├── repo_overview.dart   # Repository overview report model
    │   ├── app_map.dart         # Filesystem structure analysis model
    │   ├── frequency_analysis.dart  # Import/dependency frequency model
    │   ├── git_story.dart       # Git history analysis model
    │   └── ...
    ├── services/                # Business logic and external integrations
    │   ├── app_controller.dart  # Main application state controller
    │   ├── bob_client.dart      # Bob Shell subprocess integration
    │   ├── local_analysis_service.dart  # Local codebase analysis logic
    │   ├── report_repository.dart  # JSON report persistence
    │   └── ...
    └── ui/                      # User interface components
        ├── screens/             # Full-screen views
        ├── widgets/             # Reusable UI components
        └── themes/              # IBM and Ubuntu theme definitions
```

## Key Features

1. **Bob Shell Integration**: Communicates with IBM Bob Shell via subprocess for AI-powered analysis
2. **Local Analysis**: Performs filesystem scanning, import analysis, and Git history inspection without external dependencies
3. **Report Persistence**: Stores all generated reports as JSON in `.codebase_captain/` within each repository
4. **Multi-Report Types**:
   - Repository Overview (Bob-generated)
   - App Map (local filesystem classification with optional Bob enrichment)
   - Frequency Analysis (import/dependency usage tracking)
   - Git Story (branch and commit growth analysis)
5. **Inspection Mode**: Allows viewing existing reports without Bob Shell configured
6. **Theme Support**: IBM and Ubuntu light/dark themes with persistence

## Building and Running

### Prerequisites

- Flutter SDK 3.11.4 or higher
- Linux desktop environment
- IBM Bob Shell CLI (optional, required for AI-powered analysis)
  - Must be available as `bob` on PATH
  - Requires IBM API key for non-interactive use

### Development Commands

```bash
# Run static analysis
flutter analyze

# Run tests (uses FakeBobClient, no Bob Shell required)
flutter test --timeout 30s --concurrency=1

# Build Linux desktop application
flutter build linux

# Run in development mode
flutter run -d linux
```

### Testing

Tests use `FakeBobClient` to mock Bob Shell interactions, so a real Bob installation is not required for testing. Tests should be run with `--concurrency=1` to avoid race conditions in file system operations.

## Development Conventions

### Bob Shell Integration

The application communicates with Bob Shell through the `BobClient` abstraction:

- **RealBobClient**: Spawns Bob Shell as a subprocess with proper argument handling
- **FakeBobClient**: Test double for unit testing without external dependencies

#### Bob Shell Command Structure

```dart
final args = <String>[
  '--auth-method', 'api-key',
  '--hide-intermediary-output',
  '--chat-mode', 'ask',  // Optional: specify Bob mode (plan, code, advanced, ask)
  '--include-directories', '/path/to/repo',  // Include target directory
  '--prompt', promptText, // Makes sure that each cycle of request/response is non-streaming
];
```

**Important**: The `--include-directories` argument takes a direct path (no `@` prefix).

#### Mode Selection

- **ask mode**: Use for analysis questions and JSON responses (repo overview, file summaries)
- **code mode**: Use for code generation tasks
- **plan mode**: Use for planning and architecture discussions
- **advanced mode**: Use for complex multi-step operations

### Prompt Engineering

When crafting prompts for Bob Shell:

1. **Be concise**: Remove unnecessary context and instructions
2. **Specify JSON schema**: Always provide exact JSON structure when `expectJson: true`
3. **Use appropriate mode**: Select the Bob mode that matches the task type
4. **Include minimal context**: Only provide essential repository information

Example:
```dart
final prompt = '''
Analyze this file and return strict JSON:
{
  "briefSummary": "max 2 sentences",
  "broadSummary": "longer but concise summary",
  "uncertaintyNotes": ["facts you cannot determine confidently"]
}

File: ${item.path}
Content:
${contents}
''';
```

### Report Storage

All reports are stored in `.codebase_captain/` within the analyzed repository:

```
repository/
└── .codebase_captain/
    ├── repo_overview.json
    ├── app_map.json
    ├── frequency_analysis.json
    ├── git_story.json
    ├── tab_states.json
    └── summary_cache.json
```

**Git Integration**: The application offers to add `.codebase_captain/` to `.gitignore` to prevent committing generated reports.

### State Management

The application uses `AppController` (extends `ChangeNotifier`) as the central state manager:

- All UI screens observe `AppController` via `AnimatedBuilder`
- Async operations use `_run()` helper for consistent error handling and loading states
- Business logic is delegated to service classes (`LocalAnalysisService`, `BobClient`, etc.)

### Error Handling

- Use `AnalysisException` for domain-specific errors
- All async operations in `AppController` are wrapped in try-catch
- Errors are displayed to users via `errorMessage` property
- Bob Shell failures are gracefully handled with fallback to local analysis

### Code Style

- Follow `package:flutter_lints/flutter.yaml` rules
- Use `const` constructors where possible
- Prefer immutable data models
- Use named parameters for clarity
- Keep widget build methods focused and extract complex UI into separate widgets

### File Organization

- **Models**: Pure data classes with `fromJson`/`toJson` methods
- **Services**: Business logic with clear single responsibilities
- **UI Screens**: Full-page views that observe `AppController`
- **UI Widgets**: Reusable components with clear props

## Common Tasks

### Adding a New Report Type

1. Create model in `lib/src/models/`
2. Add generation method to `LocalAnalysisService`
3. Add persistence methods to `ReportRepository`
4. Add UI screen in `lib/src/ui/screens/`
5. Register in `AppSection` enum in `app_controller.dart`
6. Update `AppController` to load/generate the new report

### Modifying Bob Shell Prompts

1. Locate the prompt in `LocalAnalysisService`
2. Update prompt text for clarity and token efficiency
3. Ensure JSON schema matches model expectations
4. Select appropriate `mode` parameter
5. Test with both `RealBobClient` and `FakeBobClient`

### Adding New Themes

1. Define theme in `lib/src/ui/themes/captain_themes.dart`
2. Add to `AppTheme` enum in `lib/src/models/app_theme.dart`
3. Theme will automatically persist via `AppSettingsStore`

## Dependencies

The project intentionally minimizes external dependencies:

- **flutter**: Core framework
- **cupertino_icons**: iOS-style icons
- **flutter_lints**: Static analysis rules (dev)
- **flutter_test**: Testing framework (dev)

All other functionality (JSON parsing, file I/O, subprocess management) uses Dart standard library.

## Platform-Specific Notes

### Linux Desktop

- Uses `zenity` for folder picker dialog (via `ZenityFolderPickerService`)
- Bob Shell must be installed separately and available on PATH
- Application stores settings in user's home directory

### Future Platform Support

The architecture is designed to support macOS and Windows with minimal changes:
- Replace `ZenityFolderPickerService` with platform-specific implementations
- Adjust file path handling for platform conventions
- Bob Shell availability and subprocess handling may need platform-specific adjustments
