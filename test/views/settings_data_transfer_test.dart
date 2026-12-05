import 'dart:io';

import 'package:avaca/components/actress_card.dart';
import 'package:avaca/components/frame_image.dart';
import 'package:avaca/controllers/data_transfer_controller.dart';
import 'package:avaca/models/data_transfer_models.dart';
import 'package:avaca/services/data_transfer_service.dart';
import 'package:avaca/views/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ui_test_harness.dart';

void main() {
  testWidgets('data management offers three ZIP exports', (tester) async {
    final database = GoldenFixtureDatabase();
    final avatar = File('assets/icon.png').absolute;
    final controller = _RecordingTransferController(
      service: DataTransferService(db: database),
      avatarPath: avatar.path,
    );
    addTearDown(controller.dispose);
    await pumpGoldenApp(
      tester,
      SettingsView(
        db: database,
        transferController: controller,
        onThemeChanged: (_, _, _) {},
        onLocaleChanged: (_) {},
      ),
      size: const Size(360, 800),
      textScale: 1.25,
    );

    expect(find.text('資料管理'), findsOneWidget);
    expect(find.text('介面'), findsOneWidget);
    await tester.tap(find.text('資料管理'));
    await tester.pumpAndSettle();

    expect(find.text('匯出資料'), findsOneWidget);
    expect(find.text('匯入資料'), findsOneWidget);
    expect(find.text('單女優圖'), findsNothing);
    await tester.tap(find.text('匯出資料'));
    await tester.pumpAndSettle();
    expect(find.text('單女優圖'), findsOneWidget);
    expect(find.text('完整收藏資料'), findsOneWidget);
    expect(find.text('全部女優圖'), findsOneWidget);

    await tester.tap(find.text('單女優圖'));
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(ActressCard), findsNWidgets(2));
    expect(
      tester.widget<FrameImage>(find.byType(FrameImage)).source,
      FileImage(avatar),
    );
    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();
    expect(controller.exports, isEmpty);

    await tester.tap(find.text('單女優圖'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'second');
    await tester.pumpAndSettle();
    expect(find.text('First actress'), findsNothing);
    await tester.tap(find.text('Second actress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完整收藏資料'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部女優圖'));
    await tester.pumpAndSettle();
    expect(controller.exports, [
      (DataTransferExportScope.singleActressImages, 2),
      (DataTransferExportScope.collection, null),
      (DataTransferExportScope.allActressImages, null),
    ]);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.arrow_back).last);
    await tester.pumpAndSettle();
  });
}

class _RecordingTransferController extends DataTransferController {
  _RecordingTransferController({
    required super.service,
    required this.avatarPath,
  });

  final String avatarPath;

  final exports = <(DataTransferExportScope, int?)>[];

  @override
  Future<List<DataTransferActressChoice>> listExportActresses() async => [
    (id: 1, name: 'First actress', imagePath: null),
    (id: 2, name: 'Second actress', imagePath: avatarPath),
  ];

  @override
  Future<DataTransferOperationResult> exportData({
    DataTransferExportScope scope = DataTransferExportScope.collection,
    int? actressId,
  }) async {
    exports.add((scope, actressId));
    return const DataTransferOperationResult(cancelled: true);
  }
}
