import 'package:avaca/models/software_update_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SoftwareRelease.parseReleaseNotes', () {
    test('parses -, *, and • bullets', () {
      expect(SoftwareRelease.parseReleaseNotes('- 新增全域搜尋\n* 修正更新彈窗\n• 其他改進'), [
        '新增全域搜尋',
        '修正更新彈窗',
        '其他改進',
      ]);
    });

    test('strips markdown bold, links, code, and headings', () {
      expect(
        SoftwareRelease.parseReleaseNotes(
          '- **全域搜尋**：見 [說明](https://example.com)\n'
          '- 使用 `ABC-123` 也能搜尋\n'
          '- ## 標題式條列',
        ),
        ['全域搜尋：見 說明', '使用 ABC-123 也能搜尋', '標題式條列'],
      );
    });

    test('ignores headings and prose around bullets', () {
      expect(
        SoftwareRelease.parseReleaseNotes(
          '## 更新內容\n\n這版改了很多。\n\n- 第一項\n- 第二項\n\n謝謝使用。',
        ),
        ['第一項', '第二項'],
      );
    });

    test('joins indented continuation lines to the bullet above', () {
      expect(SoftwareRelease.parseReleaseNotes('- 第一項\n  補充說明\n- 第二項'), [
        '第一項 補充說明',
        '第二項',
      ]);
    });

    test('empty, missing, and non-bullet bodies yield no notes', () {
      expect(SoftwareRelease.parseReleaseNotes(null), isEmpty);
      expect(SoftwareRelease.parseReleaseNotes(''), isEmpty);
      expect(SoftwareRelease.parseReleaseNotes('  \n\n'), isEmpty);
      expect(
        SoftwareRelease.parseReleaseNotes('## What\'s Changed\nFull changelog'),
        isEmpty,
      );
    });

    test('fromJson reads the GitHub body and tolerates a missing body', () {
      final withBody = SoftwareRelease.fromJson({
        'tag_name': 'v1.8.0',
        'draft': false,
        'prerelease': false,
        'body': '- 新增搜尋\n- 修正問題',
        'assets': <Object?>[],
      });
      expect(withBody.notes, ['新增搜尋', '修正問題']);

      final withoutBody = SoftwareRelease.fromJson({
        'tag_name': 'v1.7.14',
        'draft': false,
        'prerelease': false,
        'assets': <Object?>[],
      });
      expect(withoutBody.notes, isEmpty);
    });
  });
}
