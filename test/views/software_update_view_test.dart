import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:avaca/controllers/software_update_controller.dart';
import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/software_update_models.dart';
import 'package:avaca/services/app_version_provider.dart';
import 'package:avaca/services/software_update_installer.dart';
import 'package:avaca/services/software_update_service.dart';
import 'package:avaca/views/settings_view.dart';
import 'package:avaca/views/software_update_view.dart';

class _FakeDatabase extends AppDatabase {
  final Map<String, String> settings = {};

  @override
  Future<String?> getSetting(String key) async => settings[key];

  @override
  Future<void> setSetting(String key, String value) async {
    settings[key] = value;
  }
}

class _FakeVersionProvider implements AppVersionProvider {
  @override
  Future<AppVersionInfo> load() async => const AppVersionInfo(
    version: '0.8.1',
    buildNumber: '2026',
    platform: SoftwareUpdatePlatform.android,
    architecture: 'arm64-v8a',
  );
}

class _FakeInstaller implements SoftwareUpdateInstaller {
  bool called = false;

  @override
  Future<SoftwareInstallResult> install(DownloadedUpdate update) async {
    called = true;
    return const SoftwareInstallResult(started: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'theme_mode': 'system',
      'pure_black': false,
      'app_locale': 'en',
    });
  });

  testWidgets(
    'System & About contains Software update with the requested controls',
    (tester) async {
      final controller = await _buildController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_SettingsHarness(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('System & About'), findsOneWidget);
      await tester.tap(find.text('System & About'));
      await tester.pumpAndSettle();
      expect(find.text('Software update'), findsOneWidget);
      expect(find.text('Scrape sources'), findsNothing);

      await tester.tap(find.text('Software update'));
      await tester.pumpAndSettle();

      expect(find.text('Current version'), findsOneWidget);
      expect(find.text('0.8.1'), findsOneWidget);
      expect(find.text('0.8.1+2026'), findsNothing);
      expect(find.text('Latest version'), findsOneWidget);
      expect(find.text('Check for updates automatically'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('software-update-check')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'manual check opens a dialog whose Update now action starts install',
    (tester) async {
      final installer = _FakeInstaller();
      final controller = await _buildController(installer: installer);
      addTearDown(controller.dispose);

      await tester.pumpWidget(_SettingsHarness(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('System & About'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Software update'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('software-update-check')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('AVACA 0.8.2'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('0.8.1 \u2192 0.8.2'),
        ),
        findsOneWidget,
      );
      expect(find.text('Current version: 0.8.1+2026'), findsNothing);
      expect(find.byKey(const ValueKey('software-update-now')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('software-update-now')));
      await tester.runAsync(() async {
        for (var attempt = 0; attempt < 20 && !installer.called; attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(
        installer.called,
        isTrue,
        reason: 'status=${controller.status}, error=${controller.error}',
      );
    },
  );

  testWidgets(
    'update dialog shows version, scrollable bullets, equal buttons',
    (tester) async {
      final notes = List.generate(30, (i) => '- Change number ${i + 1}');
      final controller = await _buildController(
        releaseBody: '## Notes\n${notes.join('\n')}',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_SettingsHarness(controller: controller));
      await tester.pumpAndSettle();
      await tester.tap(find.text('System & About'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Software update'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('software-update-check')));
      await tester.pumpAndSettle();

      expect(find.text('AVACA 0.8.2'), findsOneWidget);
      expect(find.text('0.8.1 → 0.8.2'), findsOneWidget);
      expect(find.text('Change number 1'), findsOneWidget);
      final notesView = find.byKey(const ValueKey('software-update-notes'));
      expect(notesView, findsOneWidget);
      expect(
        tester.getSize(notesView).height,
        lessThanOrEqualTo(240),
        reason: 'bullet area height must stay bounded',
      );
      // Bullets scroll inside their bounded area.
      await tester.drag(notesView, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Change number 30'), findsOneWidget);

      final closeSize = tester.getSize(
        find.ancestor(
          of: find.text('Later'),
          matching: find.byType(OutlinedButton),
        ),
      );
      final updateSize = tester.getSize(
        find.byKey(const ValueKey('software-update-now')),
      );
      expect(closeSize.width, closeTo(updateSize.width, 0.5));
      expect(closeSize.height, closeTo(updateSize.height, 0.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('update dialog omits notes area for a non-bullet body', (
    tester,
  ) async {
    final controller = await _buildController(
      releaseBody: 'Old style release without bullets.',
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_SettingsHarness(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System & About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Software update'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('software-update-check')));
    await tester.pumpAndSettle();

    expect(find.text('AVACA 0.8.2'), findsOneWidget);
    expect(find.byKey(const ValueKey('software-update-notes')), findsNothing);
    expect(find.text('Old style release without bullets.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('download progress indicator follows intermediate percentages', (
    tester,
  ) async {
    final installer = _FakeInstaller();
    final downloadStarted = Completer<void>();
    final allowDownload = Completer<void>();
    late UpdateProgressCallback emitProgress;
    final controller = await _buildController(
      installer: installer,
      downloadOverride: (result, {onProgress}) async {
        emitProgress = onProgress!;
        downloadStarted.complete();
        onProgress(const DownloadProgress(receivedBytes: 0, totalBytes: 100));
        await allowDownload.future;
        return DownloadedUpdate(
          file: File('update.apk'),
          stagingDirectory: Directory.current,
          release: result.release!,
          asset: result.asset!,
        );
      },
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_SettingsHarness(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System & About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Software update'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('software-update-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('software-update-now')));
    await tester.runAsync(() => downloadStarted.future);
    await tester.pump();

    LinearProgressIndicator modalProgress() {
      return tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('software-update-progress-indicator')).last,
      );
    }

    expect(modalProgress().value, closeTo(0, 0.001));
    expect(find.text('Update available'), findsNothing);
    expect(find.text('Downloading update…'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('software-update-progress-indicator')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Current version'),
      ),
      findsNothing,
    );

    emitProgress(const DownloadProgress(receivedBytes: 25));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump();
    expect(find.text('Downloaded 25 B'), findsOneWidget);
    expect(modalProgress().value, isNull);

    emitProgress(const DownloadProgress(receivedBytes: 25, totalBytes: 100));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('25% (25 B / 100 B)').last, findsOneWidget);
    expect(modalProgress().value, closeTo(0.25, 0.001));

    emitProgress(const DownloadProgress(receivedBytes: 75, totalBytes: 100));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('75% (75 B / 100 B)').last, findsOneWidget);
    expect(modalProgress().value, closeTo(0.75, 0.001));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Downloading update…'), findsOneWidget);
    expect(find.text('75% (75 B / 100 B)'), findsOneWidget);

    emitProgress(const DownloadProgress(receivedBytes: 100, totalBytes: 100));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(modalProgress().value, closeTo(1, 0.001));

    allowDownload.complete();
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 20 && !installer.called; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(installer.called, isTrue);
  });

  testWidgets('automatic glass alert and failure fit a narrow scaled screen', (
    tester,
  ) async {
    const host = ValueKey('update-host');
    tester.view.physicalSize = const Size(320, 500);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = await _buildController(
      downloadOverride: (_, {onProgress}) async {
        throw const SoftwareUpdateException(
          UpdateFailureReason.integrity,
          'Invalid digest',
        );
      },
    );
    addTearDown(controller.dispose);
    final result = await controller.check(automatic: true);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.fromPalette(
          AppPalettes.dark,
          visualTheme: AppVisualTheme.frostedGlass,
        ),
        home: const Scaffold(body: SizedBox.expand(key: host)),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(
      showSoftwareUpdateDialog(
        tester.element(find.byKey(host)),
        controller,
        result,
        automatic: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AVACA 0.8.2'), findsOneWidget);
    final backdrop = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(BackdropFilter),
    );
    expect(tester.widget<BackdropFilter>(backdrop).enabled, isTrue);
    await tester.tap(find.byKey(const ValueKey('software-update-now')));
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(tester.element(find.byType(Dialog)));
    expect(find.text(l10n.updateIntegrityFailed), findsOneWidget);
    expect(find.text(l10n.updateFailed), findsOneWidget);
    expect(find.text(l10n.updateAvailable), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<SoftwareUpdateController> _buildController({
  _FakeInstaller? installer,
  String? releaseBody,
  Future<DownloadedUpdate> Function(
    SoftwareUpdateResult result, {
    UpdateProgressCallback? onProgress,
  })?
  downloadOverride,
}) async {
  final release = const SoftwareRelease(
    tagName: 'v0.8.2',
    version: SemanticVersion(0, 8, 2),
    assets: <ReleaseAsset>[],
  );
  final asset = ReleaseAsset(
    name: 'avaca-0.8.2-arm64-v8a.apk',
    downloadUrl: Uri.parse('https://github.com/william12233/avaca/update.apk'),
    size: 1,
    digest: 'sha256:${sha256.convert([0])}',
  );
  final download = DownloadedUpdate(
    file: File('update.apk'),
    stagingDirectory: Directory.current,
    release: release,
    asset: asset,
  );
  final client = MockClient((request) async {
    if (request.url.path.endsWith('.apk')) {
      return http.Response.bytes([0], 200);
    }
    return http.Response(
      jsonEncode({
        'tag_name': 'v0.8.2',
        'body': ?releaseBody,
        'draft': false,
        'prerelease': false,
        'assets': [
          {
            'name': 'avaca-0.8.2-arm64-v8a.apk',
            'browser_download_url':
                'https://github.com/william12233/avaca/releases/download/v0.8.2/avaca-0.8.2-arm64-v8a.apk',
            'size': 1,
            'digest': 'sha256:${sha256.convert([0])}',
          },
        ],
      }),
      200,
    );
  });
  final service = SoftwareUpdateService(
    client: client,
    versionProvider: _FakeVersionProvider(),
    platformOverride: SoftwareUpdatePlatform.android,
    architectureOverride: 'arm64-v8a',
    downloadOverride:
        downloadOverride ??
        (result, {onProgress}) async {
          onProgress?.call(
            const DownloadProgress(receivedBytes: 1, totalBytes: 1),
          );
          return download;
        },
  );
  final controller = SoftwareUpdateController(
    service: service,
    installer: installer ?? _FakeInstaller(),
  );
  await controller.initialize();
  return controller;
}

class _SettingsHarness extends StatefulWidget {
  const _SettingsHarness({required this.controller});

  final SoftwareUpdateController controller;

  @override
  State<_SettingsHarness> createState() => _SettingsHarnessState();
}

class _SettingsHarnessState extends State<_SettingsHarness> {
  ThemeMode _themeMode = ThemeMode.system;
  Locale? _locale = const Locale('en');
  final _database = _FakeDatabase();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: _locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.fromPalette(AppPalettes.light),
      darkTheme: AppTheme.fromPalette(AppPalettes.dark),
      themeMode: _themeMode,
      home: SettingsView(
        db: _database,
        softwareUpdateController: widget.controller,
        onThemeChanged: (themeMode, _, _) {
          if (_themeMode != themeMode) setState(() => _themeMode = themeMode);
        },
        onLocaleChanged: (locale) {
          if (_locale != locale) setState(() => _locale = locale);
        },
      ),
    );
  }
}
