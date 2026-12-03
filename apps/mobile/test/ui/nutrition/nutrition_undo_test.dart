import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../core/real_fonts.dart';

const _accountId = '00000000-0000-4000-8000-000000000009';
const _today = '2026-10-12';
const _yesterday = '2026-10-11';
const _bls = NutritionSource(provider: 'BLS 4.0', basisGrams: 100);

/// „Rückgängig“ nach schnellem Hinzufügen (Council R3/R4, Sol): „+“ in
/// „Zuletzt verwendet“, „Wie gestern · Übernehmen“, „Mehrere hinzufügen“ und
/// „+“ bei gespeicherten Gerichten bieten es in der Bestätigung an; es
/// löscht genau die neuen Einträge über den Lösch-Pfad des ViewModels.
void main() {
  setUpAll(loadGainerFonts);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  final undo = find.byKey(gainerConfirmationActionKey);

  List<String> namesIn(NutritionViewModel vm, NutritionMeal meal) => [
    for (final entry in vm.snapshot!.day.entries)
      if (entry.meal == meal) entry.productName,
  ];

  group('„+“ in „Zuletzt verwendet“', () {
    testWidgets('Rückgängig entfernt nur den neuen Skyr, nicht den gleichen '
        'von vorher', (tester) async {
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await _seedHistory(repository);
          await repository.saveEntry(
            _today,
            _entry('Skyr natur', NutritionMeal.snacks, grams: 250, kcal: 63),
          );
        },
      );
      final before = vm.snapshot!.day.entries
          .singleWhere((entry) => entry.productName == 'Skyr natur')
          .entryId;
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(namesIn(vm, NutritionMeal.snacks), ['Skyr natur', 'Skyr natur']);
      expect(undo, findsOneWidget);
      expect(
        find.descendant(of: undo, matching: find.text('Rückgängig')),
        findsOneWidget,
      );

      await tester.tap(undo);
      await tester.pumpAndSettle();

      final snacks = [
        for (final entry in vm.snapshot!.day.entries)
          if (entry.meal == NutritionMeal.snacks) entry.entryId,
      ];
      expect(snacks, [before]);
      expect(vm.statusMessage, 'Eintrag entfernt.');
      expect(vm.errorMessage, isNull);
    });

    testWidgets('Doppeltipp auf Rückgängig entfernt einmal und meldet keinen '
        'Fehler', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final status = vm.statusId;
      await tester.tap(undo);
      await tester.tap(undo, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(namesIn(vm, NutritionMeal.snacks), isEmpty);
      expect(vm.statusId, status + 1, reason: 'Nur eine Löschmeldung.');
      expect(vm.errorMessage, isNull);
      expect(find.byType(GainerErrorText), findsNothing);
    });

    testWidgets('abgewiesen, weil gerade gespeichert wird: Rückgängig bleibt '
        'verfügbar, das Tagebuch nennt den Grund', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(undo, findsOneWidget);

      // Ein anderer Vorgang speichert noch (etwa ein weiteres Hinzufügen).
      vm.isSaving = true;
      await tester.tap(undo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(namesIn(vm, NutritionMeal.snacks), ['Skyr natur']);
      expect(undo.hitTestable(), findsOneWidget);
      expect(find.text(NutritionViewModel.rejectedMessage), findsOneWidget);

      vm.isSaving = false;
      await tester.tap(undo);
      await tester.pumpAndSettle();

      expect(namesIn(vm, NutritionMeal.snacks), isEmpty);
      expect(vm.statusMessage, 'Eintrag entfernt.');
      expect(vm.errorMessage, isNull);
    });

    testWidgets('VoiceOver hört die Aktion in der Ansage', (tester) async {
      await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      tester.takeAnnouncements();
      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.takeAnnouncements().last.message,
        'Skyr natur · 250 g zu den Snacks hinzugefügt. Rückgängig möglich.',
      );
    });
  });

  group('Wie gestern', () {
    testWidgets('Rückgängig entfernt alle übernommenen Einträge; der '
        'Vorschlag kehrt zurück', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('meal-copy-breakfast')),
          matching: find.byKey(const ValueKey('nutrition-copy-meal')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        namesIn(vm, NutritionMeal.breakfast),
        unorderedEquals(['Hühnerei', 'Haferflocken mit Joghurt']),
      );
      expect(vm.statusMessage, 'Frühstück wie gestern übernommen.');

      await tester.tap(undo);
      await tester.pumpAndSettle();

      expect(namesIn(vm, NutritionMeal.breakfast), isEmpty);
      expect(namesIn(vm, NutritionMeal.lunch), ['Nudeln']);
      expect(vm.statusMessage, '2 Einträge entfernt.');
      expect(find.byKey(const ValueKey('meal-copy-breakfast')), findsOneWidget);
    });
  });

  group('Mehrere hinzufügen', () {
    testWidgets('Rückgängig entfernt nur den zuletzt hinzugefügten Eintrag', (
      tester,
    ) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      final several = find.byKey(const ValueKey('nutrition-add-several'));
      await tester.ensureVisible(several);
      await tester.pumpAndSettle();
      await tester.tap(several);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();

      await tester.tap(_quickAdd('Skyr natur'));
      await tester.pumpAndSettle();
      await tester.tap(_quickAdd('Nudeln'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(namesIn(vm, NutritionMeal.snacks), ['Skyr natur', 'Nudeln']);

      await tester.tap(undo);
      await tester.pumpAndSettle();

      expect(namesIn(vm, NutritionMeal.snacks), ['Skyr natur']);
      // Das Sheet bleibt offen für das nächste Lebensmittel.
      expect(
        find.byKey(const ValueKey('nutrition-entry-done')),
        findsOneWidget,
      );
    });

    testWidgets('auch über den Mengenschritt bietet die Bestätigung '
        'Rückgängig an', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      final several = find.byKey(const ValueKey('nutrition-add-several'));
      await tester.ensureVisible(several);
      await tester.pumpAndSettle();
      await tester.tap(several);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('nutrition-recent-Skyr natur'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(undo, findsOneWidget);

      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(namesIn(vm, NutritionMeal.snacks), isEmpty);
    });
  });

  group('einzelnes Hinzufügen', () {
    testWidgets('über den Mengenschritt ohne „Mehrere“ bleibt die '
        'Bestätigung ohne Aktion', (tester) async {
      await _pump(tester, seed: _seedHistory);
      await tester.tap(find.byKey(const ValueKey('meal-add-snacks')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('nutrition-recent-Skyr natur')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nutrition-amount-add')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('„Skyr natur“ hinzugefügt.'), findsOneWidget);
      expect(undo, findsNothing);
      await tester.pumpAndSettle();
    });
  });

  group('ViewModel', () {
    testWidgets('Rückgängig gilt dem Tag des Hinzufügens, auch nach einem '
        'Tageswechsel, und lässt sich nur einmal einlösen', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      vm.selectMeal(NutritionMeal.snacks);
      await vm.addFood(
        const NutritionFood(
          name: 'Apfel',
          brand: null,
          per100Grams: NutritionTotals(kilocalories: 52),
          source: _bls,
        ),
        amountGrams: 150,
        feedback: const NutritionAddFeedback(undoable: true),
      );
      final token = vm.statusUndo!;
      expect(token.localDate, _today);
      expect(token.entryIds, hasLength(1));

      await vm.selectDate(_yesterday);
      expect(await vm.undoAdded(token), isTrue);
      final today = await vm.repository.read(_today);
      expect(
        today.day.entries.where((entry) => entry.productName == 'Apfel'),
        isEmpty,
      );
      final status = vm.statusId;
      expect(await vm.undoAdded(token), isTrue);
      expect(vm.statusId, status, reason: 'Ein zweites Einlösen bleibt still.');
      await tester.pumpAndSettle();
    });

    testWidgets('Rückgängig nach „Wie gestern“ lässt einen Eintrag stehen, '
        'den währenddessen der Sync brachte', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      final synced = _entry(
        'Banane',
        NutritionMeal.breakfast,
        grams: 120,
        kcal: 107,
      );
      _syncDuringNextCommit(vm.repository, synced);

      expect(
        await vm.copyPreviousMeal(
          NutritionMeal.breakfast,
          successMessage: 'Frühstück wie gestern übernommen.',
          emptyMessage: 'Leer.',
        ),
        isTrue,
      );
      expect(
        namesIn(vm, NutritionMeal.breakfast),
        unorderedEquals(['Banane', 'Hühnerei', 'Haferflocken mit Joghurt']),
      );
      final token = vm.statusUndo!;
      expect(token.entryIds, isNot(contains(synced.entryId)));

      expect(await vm.undoAdded(token), isTrue);
      expect(namesIn(vm, NutritionMeal.breakfast), ['Banane']);
      expect(vm.statusMessage, '2 Einträge entfernt.');
      await tester.pumpAndSettle();
    });

    testWidgets('Rückgängig nach einem gespeicherten Gericht lässt einen '
        'Sync-Eintrag derselben Mahlzeit stehen', (tester) async {
      late String mealId;
      final vm = await _pump(
        tester,
        seed: (repository) async {
          await _seedHistory(repository);
          mealId = await repository.saveReusableMeal(
            ReusableMeal(
              name: 'Bowl',
              description: null,
              standardPortion: 1,
              components: [
                ReusableMealComponent(
                  componentId: '00000000-0000-4000-8000-000000000700',
                  position: 0,
                  name: 'Reis',
                  brand: null,
                  amountGrams: 150,
                  per100Grams: const NutritionTotals(kilocalories: 130),
                  source: null,
                ),
              ],
            ),
          );
        },
      );
      final synced = _entry(
        'Banane',
        NutritionMeal.dinner,
        grams: 120,
        kcal: 107,
      );
      _syncDuringNextCommit(vm.repository, synced);

      expect(
        await vm.addReusableMeal(
          mealId,
          NutritionMeal.dinner,
          feedback: const NutritionAddFeedback(undoable: true),
        ),
        isTrue,
      );
      expect(
        namesIn(vm, NutritionMeal.dinner),
        unorderedEquals(['Banane', 'Reis']),
      );

      expect(await vm.undoAdded(vm.statusUndo!), isTrue);
      expect(namesIn(vm, NutritionMeal.dinner), ['Banane']);
      expect(vm.statusMessage, 'Eintrag entfernt.');
      await tester.pumpAndSettle();
    });

    testWidgets('scheitert das Entfernen, lässt sich Rückgängig erneut '
        'einlösen', (tester) async {
      final vm = await _pump(tester, seed: _seedHistory);
      vm.selectMeal(NutritionMeal.snacks);
      await vm.addFood(
        const NutritionFood(
          name: 'Apfel',
          brand: null,
          per100Grams: NutritionTotals(kilocalories: 52),
          source: _bls,
        ),
        amountGrams: 150,
        feedback: const NutritionAddFeedback(undoable: true),
      );
      final token = vm.statusUndo!;
      var failed = false;
      vm.repository.beforeDayCommitForTesting = () async {
        if (failed) return;
        failed = true;
        throw StateError('Speicher nicht verfügbar.');
      };

      expect(await vm.undoAdded(token), isFalse);
      expect(namesIn(vm, NutritionMeal.snacks), ['Apfel']);
      expect(vm.errorOperation, NutritionErrorOperation.diary);

      expect(await vm.undoAdded(token), isTrue);
      expect(namesIn(vm, NutritionMeal.snacks), isEmpty);
      expect(vm.statusMessage, 'Eintrag entfernt.');
      await tester.pumpAndSettle();
    });

    testWidgets('ohne Wunsch nach Rückgängig trägt die Meldung keins', (
      tester,
    ) async {
      final vm = await _pump(tester, seed: _seedHistory);
      await vm.addFood(
        const NutritionFood(
          name: 'Apfel',
          brand: null,
          per100Grams: NutritionTotals(kilocalories: 52),
          source: _bls,
        ),
        amountGrams: 150,
      );
      expect(vm.statusMessage, '„Apfel“ hinzugefügt.');
      expect(vm.statusUndo, isNull);
      await tester.pumpAndSettle();
    });
  });
}

Finder _quickAdd(String name) =>
    find.byKey(ValueKey('nutrition-recent-add-$name'));

/// Gestern Frühstück (Hühnerei, Haferflocken) und Snacks (Skyr); heute
/// Nudeln zu Mittag.
Future<void> _seedHistory(NutritionRepository repository) async {
  await repository.saveEntry(
    _yesterday,
    _entry('Skyr natur', NutritionMeal.snacks, grams: 250, kcal: 63),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Hühnerei',
      NutritionMeal.breakfast,
      grams: 120,
      kcal: 137,
      pieces: 2,
      pieceGrams: 60,
    ),
  );
  await repository.saveEntry(
    _yesterday,
    _entry(
      'Haferflocken mit Joghurt',
      NutritionMeal.breakfast,
      grams: 80,
      kcal: 152,
      source: null,
    ),
  );
  await repository.saveEntry(
    _today,
    _entry('Nudeln', NutritionMeal.lunch, grams: 200, kcal: 150),
  );
}

/// Stellt einmalig einen Pull nach, der zwischen Lesen und Schreiben des
/// heutigen Tages [entry] von einem anderen Gerät bringt. Ein Aufruf des
/// Repositorys ginge hier nicht: Es hält die Tagessperre.
void _syncDuringNextCommit(
  NutritionRepository repository,
  NutritionEntry entry,
) {
  var pulled = false;
  repository.beforeDayCommitForTesting = () async {
    if (pulled) return;
    pulled = true;
    final store = repository.store;
    final row = (await store.readAggregates('nutrition-day'))
        .singleWhere((row) => (row.workingCopy! as Map)['localDate'] == _today);
    final day = Map<String, Object?>.from(row.workingCopy! as Map);
    day['entries'] = [...(day['entries']! as List), entry.toJson()];
    final database = store.database;
    await database
        .into(database.localResources)
        .insertOnConflictUpdate(
          LocalResourcesCompanion.insert(
            aggregateType: 'nutrition-day',
            aggregateId: row.aggregateId,
            envelopeJson: serverEnvelope(
              aggregateId: row.aggregateId,
              snapshot: day,
              version: 1,
            ).encode(),
            updatedAtEpochMs: 0,
          ),
        );
    await database.delete(database.localOutbox).go();
  };
}

var _nextId = 400;

NutritionEntry _entry(
  String name,
  NutritionMeal meal, {
  required double grams,
  required double kcal,
  double? pieces,
  double? pieceGrams,
  NutritionSource? source = _bls,
}) => NutritionEntry(
  entryId: '00000000-0000-4000-8000-${(_nextId++).toString().padLeft(12, '0')}',
  meal: meal,
  position: 0,
  productName: name,
  brand: null,
  amountGrams: grams,
  per100Grams: NutritionTotals(kilocalories: kcal),
  source: source,
  pieceGrams: pieceGrams,
  pieceCount: pieces,
);

Future<NutritionViewModel> _pump(
  WidgetTester tester, {
  Future<void> Function(NutritionRepository repository)? seed,
  double scale = 1,
  Size size = const Size(390, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final database = LocalDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  var nextId = 800;
  final repository = NutritionRepository(
    store: LocalSyncStore(database: database, accountId: _accountId),
    ids: () =>
        '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
    clock: () => DateTime.utc(2026, 10, 12, 10),
  );
  await seed?.call(repository);
  final viewModel = NutritionViewModel(
    repository: repository,
    localDate: _today,
  );
  addTearDown(viewModel.dispose);
  await tester.pumpWidget(
    CupertinoApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: GainerDesign(child: child!),
      ),
      home: NutritionScreen(viewModel: viewModel),
    ),
  );
  await viewModel.load();
  await tester.pumpAndSettle();
  return viewModel;
}
