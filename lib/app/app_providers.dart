import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/data_transfer_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/software_update_controller.dart';
import '../core/database.dart';
import '../services/data_transfer_service.dart';
import '../services/new_work_tracking_controller.dart';
import '../services/scrape_job_coordinator.dart';
import '../services/software_update_installer.dart';
import '../services/software_update_preferences.dart';
import '../services/software_update_service.dart';
import '../services/update_cache_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw StateError('appDatabaseProvider must be overridden at the app root.');
});

final softwareUpdateServiceProvider = Provider<SoftwareUpdateService>((ref) {
  final service = SoftwareUpdateService();
  ref.onDispose(service.dispose);
  return service;
});

final softwareUpdateInstallerProvider = Provider<SoftwareUpdateInstaller>((
  ref,
) {
  return SoftwareUpdateInstaller.forCurrentPlatform(
    onBeforeWindowsUpdate: ref.read(appDatabaseProvider).close,
  );
});

final softwareUpdatePreferencesProvider = Provider<SoftwareUpdatePreferences>(
  (ref) => SoftwareUpdatePreferences(),
);

final softwareUpdateControllerProvider = Provider<SoftwareUpdateController>((
  ref,
) {
  final controller = SoftwareUpdateController(
    service: ref.read(softwareUpdateServiceProvider),
    installer: ref.read(softwareUpdateInstallerProvider),
    preferences: ref.read(softwareUpdatePreferencesProvider),
    disposeService: false,
  );
  ref.onDispose(controller.dispose);
  return controller;
});

final dataTransferServiceProvider = Provider<DataTransferService>((ref) {
  return DataTransferService(db: ref.read(appDatabaseProvider));
});

final dataTransferControllerProvider = Provider<DataTransferController>((ref) {
  final controller = DataTransferController(
    service: ref.read(dataTransferServiceProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

final settingsControllerProvider = Provider<SettingsController>((ref) {
  final controller = SettingsController(db: ref.read(appDatabaseProvider));
  ref.onDispose(controller.dispose);
  return controller;
});

final updateCacheServiceProvider = Provider<UpdateCacheService>(
  (ref) => UpdateCacheService(
    preferences: ref.read(softwareUpdatePreferencesProvider),
  ),
);

final newWorkTrackingControllerProvider = Provider<NewWorkTrackingController>((
  ref,
) {
  final controller = NewWorkTrackingController(
    db: ref.read(appDatabaseProvider),
    coordinator: ref.read(scrapeJobCoordinatorProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

final scrapeJobCoordinatorProvider = Provider<ScrapeJobCoordinator>((ref) {
  final coordinator = ScrapeJobCoordinator(db: ref.read(appDatabaseProvider));
  ref.onDispose(() {
    coordinator.rulesRepository.close();
    coordinator.dispose();
  });
  return coordinator;
});
