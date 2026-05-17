import 'app_language.dart';
import 'app_map.dart';
import 'app_theme.dart';
import 'bob_models.dart';
import 'frequency_analysis.dart';

class AppStrings {
  const AppStrings(this.selectedLanguage);

  final AppLanguage selectedLanguage;

  bool get _spanish => selectedLanguage == AppLanguage.spanish;

  String _pick(String english, String spanish) {
    return _spanish ? spanish : english;
  }

  String get appName => 'Codebase Captain';
  String get settings => _pick('Settings', 'Configuración');
  String get theme => _pick('Theme', 'Tema');
  String get applicationTheme =>
      _pick('Application theme', 'Tema de la aplicación');
  String get language => _pick('Language', 'Idioma');
  String get applicationLanguage =>
      _pick('Application language', 'Idioma de la aplicación');
  String get ibmBob => 'IBM Bob';
  String get bobNotChecked =>
      _pick('Bob has not been checked yet.', 'Bob aún no se ha verificado.');
  String bobHealthMessage(BobHealthStatus health) {
    if (!health.isInstalled) {
      return _pick(
        'Bob Shell was not found on PATH. Install IBM Bob and ensure the bob command is available.',
        'Bob Shell no se encontró en PATH. Instala IBM Bob y asegúrate de que el comando bob esté disponible.',
      );
    }
    if (!health.isConfigured) {
      return _pick(
        'Bob is installed, but no API key is saved for non-interactive use.',
        'Bob está instalado, pero no hay una clave de API guardada para uso no interactivo.',
      );
    }
    if (health.ready) {
      return _pick(
        'Bob is available for non-interactive analysis.',
        'Bob está disponible para análisis no interactivo.',
      );
    }
    return _pick(
      'Bob is installed, but the non-interactive smoke test did not return valid JSON.',
      'Bob está instalado, pero la prueba no interactiva no devolvió JSON válido.',
    );
  }

  String get version => _pick('Version', 'Versión');
  String get apiKeySavedLocally =>
      _pick('API key saved locally.', 'Clave de API guardada localmente.');
  String get noApiKeySaved =>
      _pick('No API key saved.', 'No hay clave de API guardada.');
  String get checkBob => _pick('Check Bob', 'Verificar Bob');
  String get checkBobCommand =>
      _pick('Check Bob Command', 'Verificar comando Bob');
  String get clearApiKey => _pick('Clear API Key', 'Borrar clave de API');
  String get currentLoadedProject =>
      _pick('Currently loaded project', 'Proyecto cargado actualmente');
  String get noProjectLoaded =>
      _pick('No project loaded.', 'No hay ningún proyecto cargado.');
  String get gatheredInformation =>
      _pick('Gathered information', 'Información recopilada');
  String get deleteGatheredInformation =>
      _pick('Delete gathered information', 'Eliminar información recopilada');
  String get deleteGatheredInformationHelp => _pick(
    'Deletes Codebase Captain report files from the loaded project only.',
    'Elimina solo los archivos de informes de Codebase Captain del proyecto cargado.',
  );
  String get deleteGatheredInformationTitle => _pick(
    'Delete Gathered Information?',
    '¿Eliminar información recopilada?',
  );
  String deleteGatheredInformationMessage(String folder) => _pick(
    'This deletes known Codebase Captain files in $folder. Other repository files are left untouched.',
    'Esto elimina los archivos conocidos de Codebase Captain en $folder. Los demás archivos del repositorio no se modifican.',
  );
  String get gatheredInformationDeleted => _pick(
    'Gathered information was deleted.',
    'La información recopilada fue eliminada.',
  );
  String get cancel => _pick('Cancel', 'Cancelar');
  String get delete => _pick('Delete', 'Eliminar');

  String get repository => _pick('Repository', 'Repositorio');
  String get repoOverview => _pick('Repo Overview', 'Resumen del repositorio');
  String get appMap => _pick('App Map', 'Mapa de la app');
  String get frequencyAnalysis =>
      _pick('Frequency Analysis', 'Análisis de frecuencia');
  String get gitStory => _pick('Git Story', 'Historia de Git');
  String get navalBand => _pick('Naval Band', 'Banda naval');
  String get bobMessages => _pick('Bob Messages', 'Mensajes de Bob');
  String get mApi => 'M-API';
  String get testTester => _pick('Test Tester', 'Probador de tests');
  String get codebaseDebrief =>
      _pick('Codebase Debrief', 'Informe del codebase');
  String get finalReport => _pick('Final Review', 'Revisión final');
  String get commodoreMode => _pick('Commodore Mode', 'Modo Commodore');
  String tabTooltip(String sectionId) {
    return switch (sectionId) {
      'repository' => _pick(
        'Open a local repository, manage recent projects, and inspect generated report status.',
        'Abre un repositorio local, gestiona proyectos recientes e inspecciona informes generados.',
      ),
      'repo_overview' => _pick(
        'Generate and confirm the main repository overview, features, and requirements.',
        'Genera y confirma el resumen del repositorio, funciones y requisitos.',
      ),
      'app_map' => _pick(
        'Browse the filesystem map, classifications, summaries, and file-level uncertainty.',
        'Explora el mapa de archivos, clasificaciones, resúmenes e incertidumbre.',
      ),
      'frequency_analysis' => _pick(
        'Review internal and package dependency reuse, import references, and suspected unused dependencies.',
        'Revisa reutilización de dependencias, referencias de imports y dependencias posiblemente sin uso.',
      ),
      'git_story' => _pick(
        'Inspect branches and high-churn commits using local Git history.',
        'Inspecciona ramas y commits de alto cambio usando el historial local de Git.',
      ),
      'naval_band' => _pick(
        'Detect runnable entrypoint commands and control the analyzed app process.',
        'Detecta comandos de arranque y controla el proceso de la app analizada.',
      ),
      'm_api' => _pick(
        'Map inbound routes, outbound HTTP calls, exposure classification, and draft OpenAPI output.',
        'Mapea rutas entrantes, llamadas HTTP salientes, exposición y borrador OpenAPI.',
      ),
      'test_tester' => _pick(
        'Grade the test codebase, coverage signals, flakiness, side effects, mocks, and missing requirement coverage.',
        'Califica los tests, cobertura, inestabilidad, efectos secundarios, mocks y requisitos sin cubrir.',
      ),
      'codebase_debrief' => _pick(
        'Find implementation risks, refactor opportunities, redundancies, and 12-Factor concerns.',
        'Encuentra riesgos de implementación, refactors, redundancias y puntos 12-Factor.',
      ),
      'final_report' => _pick(
        'Review selected tabs, confirm the final report, refine with Bob, and export Markdown or JSON.',
        'Revisa pestañas, confirma el informe final, refina con Bob y exporta Markdown o JSON.',
      ),
      'bob_messages' => _pick(
        'Inspect Bob request results and errors from this app session.',
        'Inspecciona resultados y errores de Bob de esta sesión.',
      ),
      'commodore_mode' => _pick(
        'Roadmap-only mode for future automated code operations. Not implemented yet.',
        'Modo de hoja de ruta para futuras operaciones automáticas. Aún no implementado.',
      ),
      'settings' => _pick(
        'Change theme, language, Bob setup, and local generated information settings.',
        'Cambia tema, idioma, configuración de Bob e información generada local.',
      ),
      _ => _pick('Open this section.', 'Abre esta sección.'),
    };
  }

  String get inspectionMode => _pick('Inspection mode', 'Modo inspección');
  String unreadSection(String section) =>
      _pick('Unread $section', '$section sin leer');

  String get ibmBobSetup => _pick('IBM Bob Setup', 'Configuración de IBM Bob');
  String get bobSetupDescription => _pick(
    'Codebase Captain uses Bob Shell as a local CLI dependency for generated analysis.',
    'Codebase Captain usa Bob Shell como dependencia local de CLI para el análisis generado.',
  );
  String get ibmBobApiKey =>
      _pick('IBM Bob API key', 'Clave de API de IBM Bob');
  String get saveAndCheckBob =>
      _pick('Save and Check Bob', 'Guardar y verificar Bob');
  String get continueInInspectionMode =>
      _pick('Continue in Inspection Mode', 'Continuar en modo inspección');
  String get apiKeyAuthRequired => _pick(
    'API-key authentication is required for analysis.',
    'La autenticación con clave de API es necesaria para el análisis.',
  );

  String get newLabel => _pick('New', 'Nuevo');
  String get generateOverview => _pick('Generate Overview', 'Generar resumen');
  String get performFullAnalysis =>
      _pick('Perform Full Analysis', 'Ejecutar análisis completo');
  String get inspectionModeRepositoryNotice => _pick(
    'Inspection mode is active. Existing .codebase_captain reports can be opened, but Bob analysis is disabled.',
    'El modo inspección está activo. Se pueden abrir informes existentes de .codebase_captain, pero el análisis con Bob está desactivado.',
  );
  String get repositorySource =>
      _pick('Repository source', 'Origen del repositorio');
  String get localRepository => _pick('Local repository', 'Repositorio local');
  String get externalRepository =>
      _pick('External repository URI', 'URI de repositorio externo');
  String get localRepositoryFolder =>
      _pick('Local repository folder', 'Carpeta local del repositorio');
  String get externalRepositoryUri =>
      _pick('External repository URI', 'URI de repositorio externo');
  String get cloneDestinationFolder =>
      _pick('Clone destination folder', 'Carpeta de destino para clonar');
  String get cloneDestinationHelp => _pick(
    'Default: ~/Documents/codebase_captain_cloned_repos/',
    'Predeterminado: ~/Documents/codebase_captain_cloned_repos/',
  );
  String get browse => _pick('Browse', 'Examinar');
  String get open => _pick('Open', 'Abrir');
  String get cloneAndOpen => _pick('Clone and Open', 'Clonar y abrir');
  String get openRepositoryToCreateReports => _pick(
    'Open a repository to create or load .codebase_captain JSON reports.',
    'Abre un repositorio para crear o cargar informes JSON de .codebase_captain.',
  );
  String get ignoreGeneratedReports =>
      _pick('Ignore Generated Reports?', '¿Ignorar informes generados?');
  String ignoreGeneratedReportsMessage(String pattern) => _pick(
    'Codebase Captain writes generated reports to $pattern inside the target repository. Add that rule to this repository .gitignore?',
    'Codebase Captain escribe los informes generados en $pattern dentro del repositorio objetivo. ¿Agregar esa regla al .gitignore de este repositorio?',
  );
  String get notNow => _pick('Not Now', 'Ahora no');
  String get addRule => _pick('Add Rule', 'Agregar regla');
  String get recentProjects => _pick('Recent Projects', 'Proyectos recientes');
  String get openRepository => _pick('Open Repository', 'Repositorio abierto');
  String reportFolderLine(String path) =>
      _pick('Report folder: $path', 'Carpeta de informes: $path');
  String get gitRepositoryDetected =>
      _pick('Git repository detected', 'Repositorio Git detectado');
  String get notGitRepository =>
      _pick('Not a Git repository', 'No es un repositorio Git');
  String get tabs => _pick('Tabs', 'Pestañas');
  String get waitingForReplies =>
      _pick('Waiting for replies', 'Esperando respuestas');
  String bobRepliesThisSession(int count) {
    if (_spanish) {
      return count == 1
          ? '1 respuesta en esta sesión'
          : '$count respuestas en esta sesión';
    }
    return count == 1 ? '1 reply this session' : '$count replies this session';
  }

  String get available => _pick('Available', 'Disponible');
  String get notAvailableYet => _pick('Not available yet', 'Aún no disponible');
  String get currentTab => _pick('Current tab', 'Pestaña actual');
  String get waitingForAnalysis =>
      _pick('Waiting for analysis', 'Esperando análisis');
  String get ready => _pick('Ready', 'Listo');
  String get loadedWaitingForConfirmation => _pick(
    'Loaded, waiting for confirmation',
    'Cargado, esperando confirmación',
  );
  String get waitingForLoad => _pick('Waiting for load', 'Esperando carga');
  String get partiallyAnalyzed =>
      _pick('Partially analyzed', 'Analizado parcialmente');
  String get loadedWaitingForAnalysis =>
      _pick('Loaded, waiting for analysis', 'Cargado, esperando análisis');
  String get needsAttention => _pick('Needs attention', 'Requiere atención');

  String get analyzeYoHo => _pick('Analyze, Yo Ho!', 'Analizar');
  String get openRepositoryBeforeOverview => _pick(
    'Open a repository before generating an overview.',
    'Abre un repositorio antes de generar un resumen.',
  );
  String get noOverviewReport => _pick(
    'No overview report exists yet. Run analysis to generate the first report.',
    'Todavía no existe un informe de resumen. Ejecuta el análisis para generar el primer informe.',
  );
  String get overviewConfirmed => _pick(
    'This overview has been reviewed and confirmed by the user.',
    'Este resumen fue revisado y confirmado por el usuario.',
  );
  String get reviewGeneratedOverview => _pick(
    'Review and edit the generated overview. Confirmed content will be used in later Bob prompts.',
    'Revisa y edita el resumen generado. El contenido confirmado se usará en solicitudes posteriores a Bob.',
  );
  String get classificationLabel =>
      _pick('Classification label', 'Etiqueta de clasificación');
  String get overview => _pick('Overview', 'Resumen');
  String get mainFeatures => _pick('Main Features', 'Funciones principales');
  String get oneItemPerLine =>
      _pick('One item per line', 'Un elemento por línea');
  String get mainRequirements =>
      _pick('Main Requirements', 'Requisitos principales');
  String get confirmOverview => _pick('Confirm Overview', 'Confirmar resumen');
  String get uncertaintyNotes =>
      _pick('Uncertainty Notes', 'Notas de incertidumbre');
  String get availableTabs => _pick('Available Tabs', 'Pestañas disponibles');
  String get runSelectedTabs =>
      _pick('Run Selected Tabs', 'Ejecutar pestañas seleccionadas');
  String get finalReportBlocked => _pick(
    'The final report can only be confirmed after every selected tab is reviewed or explicitly skipped.',
    'El informe final solo se puede confirmar después de revisar u omitir explícitamente cada pestaña seleccionada.',
  );
  String get finalReportReviewHelp => _pick(
    'Review each selected tab, skip anything intentionally excluded, then confirm the final report. Refinement will call Bob and reuse the confirmed report content.',
    'Revisa cada pestaña seleccionada, omite lo que se excluya intencionalmente y confirma el informe final. El refinamiento llamará a Bob y reutilizará el contenido confirmado.',
  );
  String get selectedReportTabs =>
      _pick('Selected report tabs', 'Pestañas de informe seleccionadas');
  String get noSelectedTabsForFinal => _pick(
    'No report tabs are selected yet. Confirm the repo overview and run selected tabs first.',
    'Aún no hay pestañas seleccionadas. Confirma el resumen del repositorio y ejecuta las pestañas seleccionadas primero.',
  );
  String get markReviewed => _pick('Mark Reviewed', 'Marcar revisada');
  String get confirmTab => _pick('Confirm Tab', 'Confirmar pestaña');
  String get skipTab => _pick('Skip Tab', 'Omitir pestaña');
  String get userEdits => _pick('User edits', 'Ediciones del usuario');
  String get confirmFinalReport =>
      _pick('Confirm Final Report', 'Confirmar informe final');
  String get refineReport => _pick('Refine Report', 'Refinar informe');
  String get exportMarkdown => _pick('Export Markdown', 'Exportar Markdown');
  String get exportJson => _pick('Export JSON', 'Exportar JSON');
  String latestExportPath(String path) =>
      _pick('Latest export: $path', 'Última exportación: $path');
  String get finalReportSummary =>
      _pick('Final report summary', 'Resumen del informe final');
  String versionLine(int version) =>
      _pick('Version $version', 'Versión $version');
  String confirmedAtLine(String value) =>
      _pick('Confirmed $value', 'Confirmado $value');
  String refinedAtLine(String value) =>
      _pick('Refined $value', 'Refinado $value');
  String get noRefinementsYet =>
      _pick('No refinement passes yet.', 'Aún no hay refinamientos.');
  String refinementVersion(int version) =>
      _pick('Refinement v$version', 'Refinamiento v$version');
  String get reportStaleReason => _pick(
    'Relevant source files or Git HEAD changed since this report was generated.',
    'Los archivos fuente relevantes o Git HEAD cambiaron desde que se generó este informe.',
  );

  String get openAll => _pick('Open All', 'Abrir todo');
  String get closeAll => _pick('Close All', 'Cerrar todo');
  String get generate => _pick('Generate', 'Generar');
  String get openRepositoryBeforeAppMap => _pick(
    'Open a repository before generating an app map.',
    'Abre un repositorio antes de generar un mapa de la app.',
  );
  String get noAppMapGenerated => _pick(
    'No app map has been generated yet.',
    'Aún no se ha generado un mapa de la app.',
  );
  String get selectFilesystemItem => _pick(
    'Select a filesystem item to inspect details.',
    'Selecciona un elemento del sistema de archivos para ver sus detalles.',
  );
  String get briefSummary => _pick('Brief Summary', 'Resumen breve');
  String get broadSummary => _pick('Broad Summary', 'Resumen amplio');
  String get enrichSelected => _pick('Enrich Selected', 'Enriquecer selección');

  String get totalReferences =>
      _pick('Total references', 'Referencias totales');
  String get directReferences =>
      _pick('Direct references', 'Referencias directas');
  String get indirectReferences =>
      _pick('Indirect references', 'Referencias indirectas');
  String get identifier => _pick('Identifier', 'Identificador');
  String get allClassifications =>
      _pick('All classifications', 'Todas las clasificaciones');
  String get internalOnly => _pick('Internal only', 'Solo internas');
  String get thirdPartyOnly => _pick('3rd party only', 'Solo terceros');
  String get openRepositoryBeforeFrequency => _pick(
    'Open a repository before running frequency analysis.',
    'Abre un repositorio antes de ejecutar el análisis de frecuencia.',
  );
  String get noFrequencyAnalysis => _pick(
    'No frequency analysis exists yet. This tab uses local parsing, not Bob.',
    'Todavía no existe un análisis de frecuencia. Esta pestaña usa análisis local, no Bob.',
  );
  String get frequencyAnalysisHelp => _pick(
    'Direct references are files that import an item directly. Indirect references are files that reach an item through another imported file. Unused declared dependencies are suspected only because dynamic imports and framework conventions can hide usage.',
    'Las referencias directas son archivos que importan un elemento directamente. Las referencias indirectas son archivos que llegan a un elemento mediante otro archivo importado. Las dependencias declaradas sin uso son solo sospechas porque las importaciones dinámicas y las convenciones del framework pueden ocultar su uso.',
  );
  String entriesOfTotal(int shown, int total) =>
      _pick('$shown of $total entries', '$shown de $total entradas');
  String get previousPage => _pick('Previous page', 'Página anterior');
  String get nextPage => _pick('Next page', 'Página siguiente');
  String pageOf(int page, int pageCount) =>
      _pick('Page $page of $pageCount', 'Página $page de $pageCount');
  String get noEntriesMatch => _pick(
    'No entries match the filters.',
    'Ninguna entrada coincide con los filtros.',
  );
  String get directReferencesTitle =>
      _pick('Direct References', 'Referencias directas');
  String get indirectReferencesTitle =>
      _pick('Indirect References', 'Referencias indirectas');
  String get directlyReferencingFiles =>
      _pick('Directly referencing files', 'Archivos con referencia directa');
  String get indirectlyReferencingFiles => _pick(
    'Indirectly referencing files',
    'Archivos con referencia indirecta',
  );
  String get close => _pick('Close', 'Cerrar');
  String get regenerateFrequencyForReferences => _pick(
    'Regenerate frequency analysis to include file-level references.',
    'Regenera el análisis de frecuencia para incluir referencias por archivo.',
  );
  String get noReferencesFound =>
      _pick('No references found.', 'No se encontraron referencias.');
  String get filterItems => _pick('Filter items', 'Filtrar elementos');
  String get type => _pick('Type', 'Tipo');
  String get sortBy => _pick('Sort by', 'Ordenar por');
  String get excludeThirdParty =>
      _pick('Exclude 3rd party', 'Excluir terceros');
  String get direct => _pick('Direct', 'Directas');
  String get indirect => _pick('Indirect', 'Indirectas');
  String totalCount(int count) => _pick('Total $count', 'Total $count');
  String get suspectedUnused => _pick('Suspected unused', 'Posible sin uso');

  String get gitStorySubtitle => _pick(
    'More than a history, a story',
    'Más que un historial, una historia',
  );
  String get openRepositoryBeforeGitStory => _pick(
    'Open a repository before generating a Git story.',
    'Abre un repositorio antes de generar una historia de Git.',
  );
  String get noGitStory => _pick(
    'No Git story exists yet. This tab uses local git commands for history calculations.',
    'Todavía no existe una historia de Git. Esta pestaña usa comandos git locales para calcular el historial.',
  );
  String get noBranchesFound =>
      _pick('No branches were found.', 'No se encontraron ramas.');
  String defaultBranchLine(String branch) => _pick(
    'Default branch: ${branch.isEmpty ? unknown : branch}',
    'Rama predeterminada: ${branch.isEmpty ? unknown : branch}',
  );
  String get branches => _pick('Branches', 'Ramas');
  String get codebaseGrowthChart =>
      _pick('Codebase Growth Chart', 'Gráfico de crecimiento del codebase');
  String get noGrowthCommits => _pick(
    'No growth commits were detected locally.',
    'No se detectaron commits de crecimiento localmente.',
  );
  String filesChangedLine(int filesChanged) {
    if (_spanish) {
      return filesChanged == 1 ? '1 archivo' : '$filesChanged archivos';
    }
    return filesChanged == 1 ? '1 file' : '$filesChanged files';
  }

  String get unknown => _pick('unknown', 'desconocida');

  String get navalBandDescription => _pick(
    'Static launch analysis for the selected repository. Entrypoint detection looks for app objects and startup commands that can be run locally.',
    'Análisis estático de arranque para el repositorio seleccionado. La detección de puntos de entrada busca objetos de app y comandos de inicio que se puedan ejecutar localmente.',
  );
  String get analyzeEntrypoints =>
      _pick('Analyze Entrypoints', 'Analizar puntos de entrada');
  String get detectedEntrypoints =>
      _pick('Detected entrypoints', 'Puntos de entrada detectados');
  String get command => _pick('Command', 'Comando');
  String get detectedCommand => _pick('Detected command', 'Comando detectado');
  String get saveCommand => _pick('Save Command', 'Guardar comando');
  String get resetCommand => _pick('Reset Command', 'Restablecer comando');
  String get commandCannotBeEmpty => _pick(
    'Entrypoint command cannot be empty.',
    'El comando de punto de entrada no puede estar vacío.',
  );
  String get evidence => _pick('Evidence', 'Evidencia');
  String get confidence => _pick('Confidence', 'Confianza');
  String get spinUp => _pick('Spin Up', 'Arrancar');
  String get spinDown => _pick('Spin Down', 'Detener');
  String get offline => _pick('Offline', 'Desconectada');
  String get bootingUp => _pick('Booting up', 'Arrancando');
  String get online => _pick('Online', 'En línea');
  String get error => _pick('Error', 'Error');
  String get errorOutput => _pick('Error output', 'Salida de error');
  String get noNavalBandEntrypoints => _pick(
    'No launch entrypoint commands were detected.',
    'No se detectaron comandos de entrada de arranque.',
  );
  String get navalBandOffline => _pick(
    'The analyzed app is offline.',
    'La app analizada está desconectada.',
  );
  String navalBandBooting(String command) =>
      _pick('Booting with $command', 'Arrancando con $command');
  String navalBandOnline(String command) =>
      _pick('Online with $command', 'En línea con $command');
  String navalBandExited(int exitCode) => _pick(
    'The analyzed app stopped with exit code $exitCode.',
    'La app analizada se detuvo con código de salida $exitCode.',
  );
  String navalBandFailed(int exitCode) => _pick(
    'The analyzed app failed with exit code $exitCode.',
    'La app analizada falló con código de salida $exitCode.',
  );
  String get navalBandStartFailed => _pick(
    'The analyzed app command failed to start.',
    'El comando de la app analizada no pudo arrancar.',
  );
  String get noErrorOutputCaptured => _pick(
    'No stderr or stdout output was captured.',
    'No se capturó salida stderr ni stdout.',
  );
  String get bobRunning => _pick('Bob is running', 'Bob está ejecutándose');

  String get persistSession => _pick('Persist Session', 'Persistir sesión');
  String get sessionPersisted =>
      _pick('Session Persisted', 'Sesión persistida');
  String get repliesReceivedForSession => _pick(
    'Replies received for this session',
    'Respuestas recibidas en esta sesión',
  );
  String get noBobReplies => _pick(
    'No Bob replies have been received in this session.',
    'No se han recibido respuestas de Bob en esta sesión.',
  );
  String repositoryLine(String path) =>
      _pick('Repository: $path', 'Repositorio: $path');
  String get output => _pick('Output', 'Salida');

  String placeholderMessage(String section) => _pick(
    '$section is intentionally out of scope for this first MVP pass.',
    '$section está intencionalmente fuera del alcance de esta primera versión MVP.',
  );

  String get enterApiKeyOrInspection => _pick(
    'Enter an IBM Bob API key or continue in inspection mode.',
    'Ingresa una clave de API de IBM Bob o continúa en modo inspección.',
  );
  String get enterOrSelectRepository => _pick(
    'Enter or select a repository folder.',
    'Ingresa o selecciona una carpeta de repositorio.',
  );
  String get enterExternalRepositoryUri => _pick(
    'Enter an external repository URI.',
    'Ingresa un URI de repositorio externo.',
  );
  String get enterCloneDestinationFolder => _pick(
    'Enter or select a clone destination folder.',
    'Ingresa o selecciona una carpeta de destino para clonar.',
  );
  String get openRepositoryBeforeAnalysis => _pick(
    'Open a repository before running analysis.',
    'Abre un repositorio antes de ejecutar el análisis.',
  );
  String get bobNotReady => _pick(
    'Bob is not ready. Check setup or use inspection mode with existing reports.',
    'Bob no está listo. Verifica la configuración o usa el modo inspección con informes existentes.',
  );
  String localAnalysisCompletedBobFailed(String error) => _pick(
    'Local analysis completed, but Bob overview failed: $error',
    'El análisis local se completó, pero el resumen de Bob falló: $error',
  );
  String get bobMustBeReadyForSummary => _pick(
    'Bob must be ready before enriching file summaries.',
    'Bob debe estar listo antes de enriquecer resúmenes de archivos.',
  );
  String get loadingAppSettings =>
      _pick('Loading app settings', 'Cargando configuración de la app');
  String get checkingIbmBob => _pick('Checking IBM Bob', 'Verificando IBM Bob');
  String get clearingApiKey =>
      _pick('Clearing API key', 'Borrando clave de API');
  String get openingRepositoryAndRunningLocalAnalysis => _pick(
    'Opening repository and running local analysis',
    'Abriendo repositorio y ejecutando análisis local',
  );
  String get cloningRepository =>
      _pick('Cloning repository', 'Clonando repositorio');
  String get generatingRepoOverview =>
      _pick('Generating repo overview', 'Generando resumen del repositorio');
  String get savingConfirmedOverview =>
      _pick('Saving confirmed overview', 'Guardando resumen confirmado');
  String get runningSelectedAnalyses =>
      _pick('Running selected analyses', 'Ejecutando análisis seleccionados');
  String get selectedAnalysesFailed => _pick(
    'One or more selected analyses failed. Review the failed tab state and retry that tab when ready.',
    'Uno o más análisis seleccionados fallaron. Revisa el estado de la pestaña fallida y vuelve a intentarlo cuando esté listo.',
  );
  String get performingFullAnalysis =>
      _pick('Performing full analysis', 'Ejecutando análisis completo');
  String get generatingAppMap =>
      _pick('Generating app map', 'Generando mapa de la app');
  String get enrichingFileSummary =>
      _pick('Enriching file summary', 'Enriqueciendo resumen del archivo');
  String get generatingFrequencyAnalysis => _pick(
    'Generating frequency analysis',
    'Generando análisis de frecuencia',
  );
  String get generatingGitStory =>
      _pick('Generating Git story', 'Generando historia de Git');
  String get analyzingNavalBand =>
      _pick('Analyzing Naval Band entrypoints', 'Analizando puntos de entrada');
  String get generatingMApi =>
      _pick('Generating M-API report', 'Generando informe M-API');
  String get generatingTestTester =>
      _pick('Generating Test Tester report', 'Generando informe Test Tester');
  String get generatingCodebaseDebrief => _pick(
    'Generating Codebase Debrief report',
    'Generando informe Codebase Debrief',
  );
  String get savingTabReviewState => _pick(
    'Saving tab review state',
    'Guardando estado de revisión de pestaña',
  );
  String get confirmingFinalReport =>
      _pick('Confirming final report', 'Confirmando informe final');
  String get refiningFinalReport =>
      _pick('Refining final report', 'Refinando informe final');
  String get exportingFinalReport =>
      _pick('Exporting final report', 'Exportando informe final');
  String get updatingRepositoryGitignore => _pick(
    'Updating repository .gitignore',
    'Actualizando .gitignore del repositorio',
  );
  String get deletingGatheredInformation => _pick(
    'Deleting gathered information',
    'Eliminando información recopilada',
  );

  String themeLabel(AppTheme theme) {
    return switch (theme) {
      AppTheme.ibmLight => _pick('IBM Light', 'IBM claro'),
      AppTheme.ibmDark => _pick('IBM Dark', 'IBM oscuro'),
      AppTheme.ubuntuLight => _pick('Ubuntu Light', 'Ubuntu claro'),
      AppTheme.ubuntuDark => _pick('Ubuntu Dark', 'Ubuntu oscuro'),
    };
  }

  String appMapItemTypeLabel(AppMapItemType type) {
    return switch (type) {
      AppMapItemType.folder => _pick('Folder', 'Carpeta'),
      AppMapItemType.logicFile => _pick('Logic file', 'Archivo de lógica'),
      AppMapItemType.structureFile => _pick(
        'Structure file',
        'Archivo de estructura',
      ),
      AppMapItemType.declarationFile => _pick(
        'Declaration file',
        'Archivo de declaración',
      ),
      AppMapItemType.testFile => _pick('Test file', 'Archivo de prueba'),
      AppMapItemType.genericFile => _pick('Generic file', 'Archivo genérico'),
    };
  }

  String dependencyClassificationLabel(
    DependencyClassification classification,
  ) {
    return switch (classification) {
      DependencyClassification.internal => _pick('Internal', 'Interna'),
      DependencyClassification.thirdParty => _pick('Third party', 'Terceros'),
    };
  }
}
