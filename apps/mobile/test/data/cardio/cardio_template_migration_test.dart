import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_template_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';

import '../../support/cardio_templates.dart';

const _accountA = '00000000-0000-4000-8000-0000000000a1';
const _accountB = '00000000-0000-4000-8000-0000000000b2';

/// Einmalige Übernahme der Gerätevorlagen (Spec `cardio`, „Übernahme der
/// Gerätevorlagen“, #837).
void main() {
  // Zwei Konten auf einem Gerät: je eine eigene Datenbank.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final databases = <LocalDatabase>[];
  var counter = 0;

  setUp(() => counter = 0x100);

  tearDown(() async {
    for (final database in databases) {
      await database.close();
    }
    databases.clear();
  });

  CardioPreferences open(String account) {
    final database = LocalDatabase(NativeDatabase.memory());
    databases.add(database);
    return CardioPreferences(
      store: LocalSyncStore(database: database, accountId: account),
      templateIds: () => templateUuid(counter++),
      clock: () => DateTime.utc(2026, 12, 10, 9),
    );
  }

  CardioTemplate legacy(String id, String name, {int seconds = 600}) =>
      CardioTemplate(
        id: id,
        name: name,
        phases: [
          CardioTemplatePhase(
            name: 'Block',
            durationSeconds: seconds,
            target: const CardioZoneTarget(4),
          ),
        ],
      );

  Future<Map<String, dynamic>> storedPreferences(CardioPreferences p) async =>
      await p.store.readSyncMetadata(cardioPreferencesKey)
          as Map<String, dynamic>;

  test(
    'online übernommen: Reihenfolge, letzte Vorlage, Schlüssel weg',
    () async {
      final preferences = open(_accountA);
      await seedLegacyCardioTemplates(preferences, [
        legacy('tpl-1', 'A'),
        legacy('tpl-2', 'B'),
        legacy('tpl-3', 'C'),
      ], lastTemplateId: 'tpl-2');
      await preferences.update(
        (current) => current.copyWith(weeklyTargetMinutes: 180),
      );

      await preferences.templates.onSyncFinished(pullCompleted: true);

      final own = preferences.templates.own.value;
      expect(own.map((t) => t.name), ['A', 'B', 'C']);
      // Vorlagen- und Mutations-IDs kommen aus derselben Quelle.
      expect(own.map((t) => t.id), [
        templateUuid(0x100),
        templateUuid(0x102),
        templateUuid(0x104),
      ]);
      final stored = await storedPreferences(preferences);
      expect(stored.containsKey('templates'), isFalse);
      expect(stored['lastTemplateId'], templateUuid(0x102));
      expect(stored['weeklyTargetMinutes'], 180);
      expect(preferences.values.value.lastTemplateId, templateUuid(0x102));
      expect(
        await preferences.store.readSyncMetadata(cardioTemplatesMigratedKey),
        isTrue,
      );
      final outbox = await preferences.store.readOutbox();
      expect(
        outbox.map((m) => m.operation),
        everyElement(LocalMutationOperation.create),
      );
      expect(outbox.map((m) => (m.body! as Map)['name']), ['A', 'B', 'C']);
      // Je 1 µs später angelegt, damit die alte Reihenfolge bleibt.
      expect(outbox.map((m) => (m.body! as Map)['createdAtUtc']), [
        '2026-12-10T09:00:00.000Z',
        '2026-12-10T09:00:00.000001Z',
        '2026-12-10T09:00:00.000002Z',
      ]);
    },
  );

  test('ohne vollständigen Pull bleibt der alte Speicher', () async {
    final preferences = open(_accountA);
    await seedLegacyCardioTemplates(preferences, [legacy('tpl-1', 'A')]);

    await preferences.templates.onSyncFinished(pullCompleted: false);

    expect(preferences.templates.own.value.single.id, 'tpl-1');
    expect(await preferences.store.readOutbox(), isEmpty);
    expect((await storedPreferences(preferences))['templates'], hasLength(1));
  });

  test('erster Start offline: Änderungen gehen in die Übernahme ein', () async {
    final preferences = open(_accountA);
    await seedLegacyCardioTemplates(preferences, [legacy('tpl-1', 'A')]);
    await preferences.templates.save(legacy('tpl-1', 'A geändert'));
    await preferences.update(
      (current) => current.copyWith(weeklyTargetMinutes: 240),
    );

    await preferences.templates.migrateDeviceTemplates();

    expect(preferences.templates.own.value.single.name, 'A geändert');
    expect((await storedPreferences(preferences))['weeklyTargetMinutes'], 240);
  });

  test('inhaltsgleich auf zwei Geräten: keine Kopie', () async {
    final preferences = open(_accountA);
    final fromDeviceA = legacy(templateUuid(7), 'Schwelle');
    final snapshot = {
      ...fromDeviceA.toSyncJson(),
      'createdAtUtc': '2026-12-09T08:00:00Z',
      'updatedAtUtc': '2026-12-09T08:00:00Z',
    };
    final database = databases.single;
    await database
        .into(database.localResources)
        .insert(
          LocalResourcesCompanion.insert(
            aggregateType: cardioTemplateAggregateType,
            aggregateId: fromDeviceA.id,
            envelopeJson: LocalAggregateEnvelope<Object?>(
              aggregateId: fromDeviceA.id,
              serverSnapshot: snapshot,
              workingCopy: snapshot,
              serverVersion: 1,
              optimisticVersion: 1,
              syncState: LocalSyncState.clean,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
    await seedLegacyCardioTemplates(preferences, [
      legacy('tpl-1', 'schwelle '),
      legacy('tpl-2', 'Schwelle', seconds: 900),
    ], lastTemplateId: 'tpl-1');

    await preferences.templates.migrateDeviceTemplates();

    final own = preferences.templates.own.value;
    expect(own.map((t) => t.name), ['Schwelle', 'Schwelle']);
    expect(own.first.id, fromDeviceA.id);
    expect(own.last.phases.single.durationSeconds, 900);
    expect(
      (await storedPreferences(preferences))['lastTemplateId'],
      fromDeviceA.id,
    );
    expect(
      (await preferences.store.readOutbox()).single.aggregateId,
      own.last.id,
    );
  });

  test('Abbruch und neuer Lauf: jede Vorlage genau einmal', () async {
    final preferences = open(_accountA);
    final old = [
      legacy('tpl-1', 'A'),
      legacy('tpl-2', 'B'),
      legacy('tpl-3', 'C'),
    ];
    await seedLegacyCardioTemplates(preferences, old);
    // Stand nach einem Abbruch: Die ersten zwei sind schon angelegt, der
    // alte Speicher und der fehlende Marker bleiben.
    await preferences.store.writeSyncMetadata(cardioTemplatesMigratedKey, true);
    await preferences.templates.save(old[0].copyWith(id: templateUuid(1)));
    await preferences.templates.save(old[1].copyWith(id: templateUuid(2)));
    await preferences.store.deleteSyncMetadata(cardioTemplatesMigratedKey);

    await preferences.templates.migrateDeviceTemplates();

    expect(preferences.templates.own.value.map((t) => t.name), ['A', 'B', 'C']);
    expect(await preferences.store.readOutbox(), hasLength(3));

    // Ein weiterer Lauf ändert nichts mehr.
    await preferences.templates.migrateDeviceTemplates();
    expect(await preferences.store.readOutbox(), hasLength(3));
  });

  test('Kontowechsel: Konto B erhält keine Vorlagen von Konto A', () async {
    final a = open(_accountA);
    final b = open(_accountB);
    await seedLegacyCardioTemplates(a, [legacy('tpl-1', 'A')]);

    await b.templates.onSyncFinished(pullCompleted: true);
    await a.templates.onSyncFinished(pullCompleted: true);

    expect(b.templates.own.value, isEmpty);
    expect(await b.store.readOutbox(), isEmpty);
    expect(await b.store.readSyncMetadata(cardioTemplatesMigratedKey), isTrue);
    expect(a.templates.own.value.single.name, 'A');
  });

  test('die Grenze gilt bei der Übernahme nicht', () async {
    final preferences = open(_accountA);
    await seedLegacyCardioTemplates(preferences, [
      for (var i = 0; i < CardioTemplateRepository.maxTemplates; i++)
        legacy('tpl-$i', 'V $i'),
    ]);
    await preferences.store.writeSyncMetadata(cardioTemplatesMigratedKey, true);
    await preferences.templates.save(
      legacy(templateUuid(1), 'Vom Assistenten'),
    );
    await preferences.store.deleteSyncMetadata(cardioTemplatesMigratedKey);

    await preferences.templates.migrateDeviceTemplates();

    // Der Server lehnt die Überzählige ab; sie steht dann in der Konfliktliste.
    expect(
      preferences.templates.own.value,
      hasLength(CardioTemplateRepository.maxTemplates + 1),
    );
  });

  test('eine freie UUID aus dem alten Speicher bleibt erhalten', () async {
    final preferences = open(_accountA);
    await seedLegacyCardioTemplates(preferences, [
      legacy(templateUuid(5), 'Offline angelegt'),
    ], lastTemplateId: templateUuid(5));

    await preferences.templates.migrateDeviceTemplates();

    expect(preferences.templates.own.value.single.id, templateUuid(5));
    expect(preferences.values.value.lastTemplateId, templateUuid(5));
    expect(
      (await storedPreferences(preferences))['lastTemplateId'],
      templateUuid(5),
    );
  });

  test('eine mitgelieferte letzte Vorlage bleibt', () async {
    final preferences = open(_accountA);
    await seedLegacyCardioTemplates(preferences, [
      legacy('tpl-1', 'A'),
    ], lastTemplateId: CardioTemplate.norwegianId);

    await preferences.templates.migrateDeviceTemplates();

    expect(
      (await storedPreferences(preferences))['lastTemplateId'],
      CardioTemplate.norwegianId,
    );
  });

  test(
    'eine vor der Übernahme geöffnete Vorlage trifft die übernommene',
    () async {
      final preferences = open(_accountA);
      final templates = preferences.templates;
      await seedLegacyCardioTemplates(preferences, [
        legacy('tpl-1', 'A'),
        legacy('tpl-2', 'B'),
      ]);
      // Ein Editor hält „A“ mit der alten ID, während die Übernahme läuft.
      final open1 = templates.templateById('tpl-1')!;

      await templates.migrateDeviceTemplates();
      final adopted = templateUuid(0x100);
      expect(templates.templateById('tpl-1')?.id, adopted);

      await templates.save(open1.copyWith(name: 'A geändert'));
      expect(templates.own.value.map((t) => t.name), ['A geändert', 'B']);
      expect(templates.own.value.first.id, adopted);
      // Anlegen und Ändern ungesendet fassen sich zusammen.
      final outbox = await preferences.store.readOutbox();
      expect(outbox.map((m) => m.aggregateId), [adopted, templateUuid(0x102)]);

      await templates.delete('tpl-2');
      expect(templates.own.value.map((t) => t.name), ['A geändert']);
    },
  );
}
