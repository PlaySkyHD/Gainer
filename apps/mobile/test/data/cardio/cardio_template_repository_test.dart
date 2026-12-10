import 'dart:convert';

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

const _account = '00000000-0000-4000-8000-0000000000a1';

/// Eigene Intervall-Vorlagen als Sync-Ressource (#837).
void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late CardioPreferences preferences;
  late CardioTemplateRepository templates;
  late DateTime now;
  var counter = 0;

  setUp(() {
    counter = 0x100;
    now = DateTime.utc(2026, 12, 10, 9);
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _account);
    preferences = CardioPreferences(
      store: store,
      templateIds: () => templateUuid(counter++),
      clock: () => now,
    );
    templates = preferences.templates;
  });

  tearDown(() => database.close());

  CardioTemplate template(int id, String name, {int seconds = 600}) =>
      CardioTemplate(
        id: templateUuid(id),
        name: name,
        phases: [
          CardioTemplatePhase(
            name: 'Block',
            durationSeconds: seconds,
            target: const CardioZoneTarget(2),
          ),
        ],
      );

  /// Ein vom Server bestätigter Stand, wie ihn ein Pull ablegt.
  Future<void> confirmed(
    CardioTemplate value, {
    required String createdAtUtc,
    int version = 1,
  }) async {
    final snapshot = {
      ...value.toSyncJson(),
      'createdAtUtc': createdAtUtc,
      'updatedAtUtc': createdAtUtc,
    };
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: cardioTemplateAggregateType,
            aggregateId: value.id,
            envelopeJson: LocalAggregateEnvelope<Object?>(
              aggregateId: value.id,
              serverSnapshot: snapshot,
              workingCopy: snapshot,
              serverVersion: version,
              optimisticVersion: version,
              syncState: LocalSyncState.clean,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
  }

  test('Anlegen schreibt den ganzen Stand getrimmt in die Outbox', () async {
    final saved = await templates.save(
      template(1, '  Schwelle  ').copyWith(
        phases: const [
          CardioTemplatePhase(
            name: ' Block ',
            durationSeconds: 600,
            target: CardioBpmTarget(150, 165),
          ),
        ],
      ),
    );

    expect(saved.name, 'Schwelle');
    expect(templates.own.value, [saved]);
    final mutation = (await store.readOutbox()).single;
    expect(mutation.aggregateType, cardioTemplateAggregateType);
    expect(mutation.operation, LocalMutationOperation.create);
    expect(mutation.body, {
      'templateId': templateUuid(1),
      'name': 'Schwelle',
      'phases': [
        {
          'name': 'Block',
          'durationSeconds': 600,
          'target': {'type': 'bpm', 'lowBpm': 150, 'highBpm': 165},
        },
      ],
      'createdAtUtc': '2026-12-10T09:00:00.000Z',
      'updatedAtUtc': '2026-12-10T09:00:00.000Z',
    });
  });

  test('Ändern behält die Anlagezeit und nutzt die Basisversion', () async {
    await confirmed(
      template(1, 'Schwelle'),
      createdAtUtc: '2026-12-01T08:00:00Z',
      version: 3,
    );
    now = DateTime.utc(2026, 12, 10, 10);

    await templates.save(template(1, 'Schwelle lang', seconds: 900));

    final mutation = (await store.readOutbox()).single;
    expect(mutation.operation, LocalMutationOperation.update);
    expect(mutation.baseVersion, 3);
    final body = mutation.body! as Map<String, dynamic>;
    expect(body['createdAtUtc'], '2026-12-01T08:00:00Z');
    expect(body['updatedAtUtc'], '2026-12-10T10:00:00.000Z');
    expect(templates.own.value.single.name, 'Schwelle lang');
  });

  test('Reihenfolge: bestätigte nach Anlage, Name und ID, dann neue', () async {
    await confirmed(template(3, 'B'), createdAtUtc: '2026-12-02T08:00:00Z');
    await confirmed(template(2, 'A'), createdAtUtc: '2026-12-02T08:00:00Z');
    await confirmed(template(1, 'Z'), createdAtUtc: '2026-12-03T08:00:00Z');
    await confirmed(template(4, 'Alt'), createdAtUtc: '2026-12-01T08:00:00Z');
    await templates.save(template(5, 'Neu 1'));
    now = now.add(const Duration(seconds: 1));
    await templates.save(template(6, 'Neu 0'));

    expect(templates.own.value.map((t) => t.name), [
      'Alt',
      'A',
      'B',
      'Z',
      'Neu 1',
      'Neu 0',
    ]);
    expect(
      templates.allTemplates.take(2),
      CardioTemplate.builtIns,
      reason: 'Mitgelieferte zuerst',
    );
    expect(templates.templateById(templateUuid(4))!.name, 'Alt');
    expect(
      templates.templateById(CardioTemplate.zone2Id),
      CardioTemplate.zone2,
    );
    expect(templates.templateById(null), isNull);
    expect(templates.templateById('unbekannt'), isNull);
  });

  test('am Limit lehnt Anlegen ab, Ändern bleibt möglich', () async {
    for (var i = 0; i < CardioTemplateRepository.maxTemplates; i++) {
      await confirmed(
        template(i, 'V $i'),
        createdAtUtc: '2026-12-01T08:00:00Z',
      );
    }
    await templates.load();
    expect(templates.canAdd, isFalse);

    await expectLater(
      templates.save(template(99, 'Zu viel')),
      throwsA(
        isA<CardioTemplateSaveException>().having(
          (error) => error.message,
          'message',
          contains('Höchstens 50 eigene'),
        ),
      ),
    );
    await templates.save(template(0, 'V 0 geändert'));
    expect(
      templates.own.value,
      hasLength(CardioTemplateRepository.maxTemplates),
    );
    expect((await store.readOutbox()).single.aggregateId, templateUuid(0));
  });

  test('ungültige Inhalte und mitgelieferte IDs lehnt es ab', () async {
    await expectLater(
      templates.save(template(1, '   ')),
      throwsA(isA<CardioTemplateSaveException>()),
    );
    expect(() => templates.save(CardioTemplate.zone2), throwsArgumentError);
    expect(
      () => templates.delete(CardioTemplate.norwegianId),
      throwsArgumentError,
    );
    expect(await store.readOutbox(), isEmpty);
  });

  test('Löschen einer ungesendeten Vorlage entfernt sie ganz', () async {
    await templates.save(template(1, 'Kurz'));
    await templates.delete(templateUuid(1));

    expect(templates.own.value, isEmpty);
    expect(await store.readOutbox(), isEmpty);
    expect(
      await store.readAggregate(cardioTemplateAggregateType, templateUuid(1)),
      isNull,
    );
  });

  test('Löschen einer bestätigten Vorlage sendet die Löschung', () async {
    await confirmed(template(1, 'Alt'), createdAtUtc: '2026-12-01T08:00:00Z');
    await templates.load();

    await templates.delete(templateUuid(1));
    // Ein zweites Löschen derselben Vorlage bleibt still.
    await templates.delete(templateUuid(1));

    expect(templates.own.value, isEmpty);
    final mutation = (await store.readOutbox()).single;
    expect(mutation.operation, LocalMutationOperation.delete);
    expect(mutation.baseVersion, 1);
    expect(
      (mutation.body! as Map<String, dynamic>)['deletedAtUtc'],
      '2026-12-10T09:00:00.000Z',
    );
  });

  test('eine inzwischen gelöschte Vorlage lässt sich nicht sichern', () async {
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: cardioTemplateAggregateType,
            aggregateId: templateUuid(1),
            envelopeJson: LocalAggregateEnvelope<Object?>(
              aggregateId: templateUuid(1),
              serverSnapshot: null,
              workingCopy: const {'deletedAtUtc': '2026-12-10T08:00:00Z'},
              serverVersion: 4,
              optimisticVersion: 4,
              syncState: LocalSyncState.clean,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );

    await expectLater(
      templates.save(template(1, 'Wieder da')),
      throwsA(
        isA<CardioTemplateSaveException>().having(
          (error) => error.message,
          'message',
          'Die Vorlage wurde inzwischen gelöscht.',
        ),
      ),
    );
    expect(await store.readOutbox(), isEmpty);
  });

  test('eine alte Geräte-ID wird beim Anlegen zur UUID', () async {
    final saved = await templates.save(
      template(1, 'Aus altem Editor').copyWith(id: 'tpl-123'),
    );
    expect(saved.id, templateUuid(0x100));
    expect((await store.readOutbox()).single.aggregateId, saved.id);
  });

  test(
    'ein unlesbarer Stand fehlt in der Liste, statt sie zu sperren',
    () async {
      await confirmed(template(1, 'Gut'), createdAtUtc: '2026-12-01T08:00:00Z');
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: cardioTemplateAggregateType,
              aggregateId: templateUuid(2),
              envelopeJson: jsonEncode(
                LocalAggregateEnvelope<Object?>(
                  aggregateId: templateUuid(2),
                  serverSnapshot: null,
                  workingCopy: {
                    'templateId': templateUuid(2),
                    'name': 'Kaputt',
                    'phases': [
                      {
                        'name': 'X',
                        'durationSeconds': 600,
                        'target': {'type': 'pace'},
                      },
                    ],
                  },
                  serverVersion: 1,
                  optimisticVersion: 1,
                  syncState: LocalSyncState.clean,
                ).toJson(),
              ),
              updatedAtEpochMs: 0,
            ),
          );

      expect((await templates.load()).map((t) => t.name), ['Gut']);
    },
  );

  test('vor der Übernahme gilt der alte Gerätespeicher', () async {
    await seedLegacyCardioTemplates(preferences, [
      template(1, 'Alt').copyWith(id: 'tpl-1'),
    ]);

    await templates.save(template(2, 'Offline neu'));
    await templates.save(template(1, 'Alt geändert').copyWith(id: 'tpl-1'));
    // Eine Einstellungsänderung überschreibt die alten Vorlagen nicht.
    await preferences.update(
      (current) => current.copyWith(weeklyTargetMinutes: 200),
    );

    expect(await store.readOutbox(), isEmpty);
    expect(templates.own.value.map((t) => t.name), [
      'Alt geändert',
      'Offline neu',
    ]);
    final stored =
        await store.readSyncMetadata(cardioPreferencesKey)!
            as Map<String, dynamic>;
    expect(stored['weeklyTargetMinutes'], 200);
    expect((stored['templates'] as List).map((t) => (t as Map)['name']), [
      'Alt geändert',
      'Offline neu',
    ]);

    await templates.delete('tpl-1');
    expect(templates.own.value.map((t) => t.name), ['Offline neu']);
  });

  test('am Limit des alten Speichers lehnt Anlegen ab', () async {
    await seedLegacyCardioTemplates(preferences, [
      for (var i = 0; i < CardioTemplateRepository.maxTemplates; i++)
        template(i, 'V $i'),
    ]);
    await expectLater(
      templates.save(template(99, 'Zu viel')),
      throwsA(isA<CardioTemplateSaveException>()),
    );
    expect(
      templates.own.value,
      hasLength(CardioTemplateRepository.maxTemplates),
    );
  });

  test('find lädt beim ersten Aufruf', () async {
    await confirmed(
      template(1, 'Gemerkt'),
      createdAtUtc: '2026-12-01T08:00:00Z',
    );
    expect(templates.own.value, isEmpty);
    expect((await templates.find(templateUuid(1)))!.name, 'Gemerkt');
  });
}
