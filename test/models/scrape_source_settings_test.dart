import 'package:avaca/models/scrape_source_settings.dart';
import 'package:avaca/services/scrape/scrape_source_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('retires StashDB without reinterpreting its historical jobs', () {
    const raw =
        '{"groupedWorksSources":true,"worksSources":["stashdb"],'
        '"confirmedPerformers":{"stashdb":"11111111-0000-0000-0000-000000000001"}}';
    final job = ScrapeSourceSettings.decode(raw);
    expect(job.onlyRetiredWorksSource, isTrue);
    expect(job.confirmedPerformers.keys.single, ScrapeSourceId.stashdb);
    expect(ScrapeSourceRegistry.resolveWorksSources(job.worksSources), isEmpty);
    expect(ScrapeSourceSettings.decodePreferences(raw).worksSources, [
      ScrapeSourceId.perverzija,
    ]);
  });
  test(
    'upgrades source preferences without changing historical job snapshots',
    () {
      const raw = '{"worksSources":["avbase","javbus"]}';
      expect(ScrapeSourceSettings.decode(raw).worksSources, [
        ScrapeSourceId.avbase,
        ScrapeSourceId.javbus,
      ]);
      final preferences = ScrapeSourceSettings.decodePreferences(raw);
      expect(preferences.worksSources, [
        ScrapeSourceId.avbase,
        ScrapeSourceId.javbus,
        ScrapeSourceId.fc2db,
        ScrapeSourceId.perverzija,
      ]);
      final disabled = preferences.copyWith(worksSources: []);
      expect(
        ScrapeSourceSettings.decodePreferences(
          disabled.encode(asPreferences: true),
        ).worksSources,
        isEmpty,
      );
    },
  );

  test('applies only enabled sources for each existing localized card tag', () {
    final preferences = ScrapeSourceSettings.decodePreferences(null).copyWith(
      worksSources: [
        ScrapeSourceId.avbase,
        ScrapeSourceId.javbus,
        ScrapeSourceId.fc2cmadb,
        ScrapeSourceId.fc2db,
        ScrapeSourceId.perverzija,
      ],
    );
    expect(
      preferences.worksForLabels(' 無修正,FC2, 欧美 '),
      preferences.worksSources,
    );
    expect(preferences.worksForLabels('Western'), [ScrapeSourceId.perverzija]);
    expect(preferences.worksForLabels(' , '), isEmpty);
    expect(preferences.worksForLabels('國產'), isEmpty);
    expect(
      preferences
          .copyWith(worksSources: [ScrapeSourceId.javbus])
          .worksForLabels('FC2'),
      isEmpty,
    );
  });

  test('a new FC2 job keeps both catalogs without a saved profile', () {
    const config = ScrapeSourceSettings(
      worksSources: [ScrapeSourceId.fc2db, ScrapeSourceId.fc2cmadb],
    );
    final decoded = ScrapeSourceSettings.decode(config.encode());
    expect(decoded.worksSources, config.worksSources);
    expect(decoded.confirmedPerformers, isEmpty);
  });

  test('defaults to AV-Wiki details and JavBus works source', () {
    const settings = ScrapeSourceSettings();

    expect(settings.actressDetailsSource, ScrapeSourceId.avwiki);
    expect(settings.worksSources, [ScrapeSourceId.javbus]);
    expect(settings.aliasSource, ScrapeSourceId.avwiki);
  });

  test('round trips selections and tolerates malformed values', () {
    const settings = ScrapeSourceSettings(
      actressDetailsSource: ScrapeSourceId.avwiki,
      worksSources: [ScrapeSourceId.avbase, ScrapeSourceId.javbus],
      aliasSource: ScrapeSourceId.avbase,
    );

    expect(
      ScrapeSourceSettings.decode(settings.encode()).actressDetailsSource,
      ScrapeSourceId.avwiki,
    );
    expect(ScrapeSourceSettings.decode(settings.encode()).worksSources, [
      ScrapeSourceId.avbase,
      ScrapeSourceId.javbus,
    ]);
    expect(
      ScrapeSourceSettings.decode(settings.encode()).aliasSource,
      ScrapeSourceId.avbase,
    );
    expect(
      ScrapeSourceSettings.decode('{"worksSource":"unknown"}').worksSources,
      [ScrapeSourceId.javbus],
    );
    expect(
      ScrapeSourceSettings.decode('not-json').actressDetailsSource,
      ScrapeSourceId.avwiki,
    );
    expect(
      ScrapeSourceSettings.decode(
        '{"actressDetailsSource":"minnanoAv","aliasSource":"minnanoAv"}',
      ).actressDetailsSource,
      ScrapeSourceId.avwiki,
    );
    expect(
      ScrapeSourceSettings.decode(
        '{"actressDetailsSource":"javbus","aliasSource":"javbus"}',
      ).aliasSource,
      ScrapeSourceId.avwiki,
    );
  });

  test('round trips AV-Wiki in the ordered works catalog', () {
    const settings = ScrapeSourceSettings(
      worksSources: [ScrapeSourceId.avwiki, ScrapeSourceId.javbus],
    );

    expect(ScrapeSourceSettings.decode(settings.encode()).worksSources, [
      ScrapeSourceId.avwiki,
      ScrapeSourceId.javbus,
    ]);
    expect(ScrapeSourceRegistry.worksSources, contains(ScrapeSourceId.avwiki));
    expect(
      ScrapeSourceSettings.decode(
        '{"worksSources":["javbus","avwiki","javbus"]}',
      ).worksSources,
      [ScrapeSourceId.javbus, ScrapeSourceId.avwiki],
    );
  });
}
