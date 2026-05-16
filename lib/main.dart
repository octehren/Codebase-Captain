import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/services/app_controller.dart';
import 'src/services/app_settings_store.dart';
import 'src/services/bob_client.dart';
import 'src/services/bob_setup_store.dart';
import 'src/services/folder_picker_service.dart';
import 'src/services/local_analysis_service.dart';
import 'src/services/report_repository.dart';

void main() {
  final settingsStore = FileAppSettingsStore();
  final setupStore = FileBobSetupStore();
  final bobClient = RealBobClient(setupStore: setupStore);
  final reports = FileReportRepository();
  final localAnalysis = LocalAnalysisService(
    reports: reports,
    bobClient: bobClient,
  );

  runApp(
    CaptainApp(
      controller: AppController(
        settingsStore: settingsStore,
        setupStore: setupStore,
        bobClient: bobClient,
        reports: reports,
        localAnalysis: localAnalysis,
        folderPicker: ZenityFolderPickerService(),
      )..initialize(),
    ),
  );
}
