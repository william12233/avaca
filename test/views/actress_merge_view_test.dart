import 'dart:io';

import 'package:avaca/core/app_appearance.dart';
import 'package:avaca/core/config.dart';
import 'package:avaca/core/database.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/models/work.dart';
import 'package:avaca/views/actress_merge_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  for (final theme in AppVisualTheme.values) {
    testWidgets('duplicate list merges after survivor choice in $theme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late Directory directory;
      late AppDatabase database;
      late int primaryId; // ignore: unused_local_variable
      await tester.runAsync(() async {
        directory = await Directory.systemTemp.createTemp(
          'avaca_merge_view_test_',
        );
        database = AppDatabase.forTesting(
          baseDir: directory.path,
          databaseFactory: databaseFactoryFfi,
        );
        await database.init();
        await database.addActress(name: '涼森れむ');
        await database.addActress(name: 'れむ');
        final sqlite = await database.database;
        final rows = await sqlite.query(
          'actresses',
          columns: ['id', 'name'],
          orderBy: 'id ASC',
        );
        primaryId = rows.first['id'] as int;
        final secondaryId = rows.last['id'] as int;
        await database.replaceActressAliases(
          actressId: primaryId,
          aliases: const ['Remu'],
        );
        await database.replaceActressAliases(
          actressId: secondaryId,
          aliases: const ['涼森れむ'],
        );
        await sqlite.update(
          'actresses',
          {'tracking_enabled': 0},
          where: 'id = ?',
          whereArgs: [secondaryId],
        );
        for (final code in ['AAA-001', 'AAA-002', 'AAA-003']) {
          await database.upsertActressWork(
            actressId: primaryId,
            work: Work(code: code, title: '作品 $code'),
          );
          await database.upsertActressWork(
            actressId: secondaryId,
            work: Work(code: code, title: '作品 $code'),
          );
        }
      });
      addTearDown(() async {
        await database.close();
        if (directory.existsSync()) {
          await directory.delete(recursive: true);
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fromPalette(AppPalettes.light, visualTheme: theme),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh', 'TW'),
          home: DuplicateActressesView(db: database),
        ),
      );
      // Real database futures complete outside fake async.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('涼森れむ'), findsWidgets);
      expect(find.text('名稱與別名相同'), findsOneWidget);
      expect(find.text('共同作品 3 部'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final mergeButton = find.byType(FilledButton);
      await tester.ensureVisible(mergeButton);
      await tester.tap(mergeButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const Key('actress-merge-dialog')), findsOneWidget);
      // Tracking switches differ, so the dialog notes the primary wins.
      expect(find.textContaining('新作檢查開關不同'), findsOneWidget);
      await tester.tap(find.byKey(const Key('actress-merge-confirm')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('沒有疑似重複的女優'), findsOneWidget);
      await tester.runAsync(() async {
        final remaining = await database.getAllActresses();
        expect(remaining, hasLength(1));
        expect(
          await database.getWorkCountForActress(remaining.single['id'] as int),
          3,
        );
      });
      expect(tester.takeException(), isNull);
    });
  }
}
