import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';

import '../../support/cardio_templates.dart';

const _account = '00000000-0000-4000-8000-0000000000a1';

void main() {
  test('zwei schnelle Änderungen verwerfen sich nicht gegenseitig', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final preferences = CardioPreferences(
      store: LocalSyncStore(database: database, accountId: _account),
    );

    await Future.wait([
      preferences.update((values) => values.copyWith(warmupSeconds: 240)),
      preferences.update((values) => values.copyWith(alertsEnabled: false)),
    ]);

    final stored = await preferences.read();
    expect(stored.warmupSeconds, 240);
    expect(stored.alertsEnabled, isFalse);
  });

  test('die zuletzt genutzte Sportart bleibt gespeichert', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: _account);
    final preferences = CardioPreferences(store: store);

    expect(
      (await preferences.read()).lastActivityType,
      CardioActivityType.indoorCycling,
    );
    await preferences.update(
      (values) => values.copyWith(lastActivityType: CardioActivityType.rowing),
    );
    expect(
      (await CardioPreferences(store: store).read()).lastActivityType,
      CardioActivityType.rowing,
    );

    // Ein unbekannter Wert (neuere App) fällt auf das Rad-Ergometer zurück
    // und verwirft die übrigen Einstellungen nicht.
    await store.writeSyncMetadata(cardioPreferencesKey, {
      'lastActivityType': 'Swimming',
      'warmupSeconds': 240,
    });
    final fallback = await preferences.read();
    expect(fallback.lastActivityType, CardioActivityType.indoorCycling);
    expect(fallback.warmupSeconds, 240);
  });

  test('Einstellungen und alte Vorlagen teilen eine Warteschlange', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = LocalSyncStore(database: database, accountId: _account);
    final preferences = CardioPreferences(store: store);
    const old = CardioTemplate(
      id: 'tpl-1',
      name: 'Alt',
      phases: [CardioTemplatePhase(name: 'Block', durationSeconds: 600)],
    );
    await seedLegacyCardioTemplates(preferences, [old]);

    // Bis zur Übernahme bleibt der alte Schlüssel bei jeder Änderung.
    await Future.wait([
      preferences.update((values) => values.copyWith(warmupSeconds: 240)),
      preferences.templates.save(old.copyWith(name: 'Alt geändert')),
      preferences.update((values) => values.copyWith(alertsEnabled: false)),
    ]);

    final stored = await store.readSyncMetadata(
      cardioPreferencesKey,
    ) as Map<String, dynamic>;
    expect(stored['warmupSeconds'], 240);
    expect(stored['alertsEnabled'], isFalse);
    expect(
      (stored['templates'] as List).single,
      containsPair('name', 'Alt geändert'),
    );
    expect(preferences.values.value.toJson().containsKey('templates'), isFalse);
  });

  group('draußen (#823)', () {
    test('Auto-Pause ist aus, Strecke für GPS-Sportarten an', () async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final preferences = CardioPreferences(
        store: LocalSyncStore(database: database, accountId: _account),
      );

      final outdoor = await preferences.readOutdoor();
      expect(outdoor.autoPauseEnabled, isFalse);
      for (final type in CardioActivityType.values) {
        expect(outdoor.recordsTrack(type), type.supportsGps, reason: '$type');
      }
      expect(preferences.outdoor.value, outdoor);
    });

    test('Schalter je Sportart und Auto-Pause bleiben gespeichert', () async {
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(database: database, accountId: _account);
      final preferences = CardioPreferences(store: store);

      await Future.wait([
        preferences.writeTrackRecording(CardioActivityType.running, false),
        preferences.updateOutdoor(
          (current) => current.copyWith(autoPauseEnabled: true),
        ),
      ]);
      expect(preferences.outdoor.value.autoPauseEnabled, isTrue);

      final reloaded = await CardioPreferences(store: store).readOutdoor();
      expect(reloaded.autoPauseEnabled, isTrue);
      expect(reloaded.recordsTrack(CardioActivityType.running), isFalse);
      expect(reloaded.recordsTrack(CardioActivityType.hiking), isTrue);

      await preferences.writeTrackRecording(CardioActivityType.running, true);
      expect(
        (await preferences.readOutdoor()).recordsTrack(
          CardioActivityType.running,
        ),
        isTrue,
      );
    });

    test('unbekannte Sportarten und kaputte Werte fallen weg', () {
      final parsed = CardioOutdoorPreferences.fromJson({
        'autoPauseEnabled': 'ja',
        'trackRecordingOff': ['Swimming', 'Walking', 7],
      });
      expect(parsed.autoPauseEnabled, isFalse);
      expect(parsed.trackRecordingOff, {CardioActivityType.walking});
      expect(
        CardioOutdoorPreferences.fromJson('kaputt'),
        const CardioOutdoorPreferences(),
      );
      expect(CardioOutdoorPreferences.fromJson(parsed.toJson()), parsed);
    });
  });
}
