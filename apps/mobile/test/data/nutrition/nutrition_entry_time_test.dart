import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000071';
const _today = '2026-12-06';
const _yesterday = '2026-12-05';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

NutritionEntry _entry(
  int id, {
  NutritionMeal meal = NutritionMeal.breakfast,
  NutritionTime? localTime,
}) => NutritionEntry(
  entryId: _id(id),
  meal: meal,
  position: 0,
  productName: 'Skyr $id',
  brand: null,
  amountGrams: 150,
  per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
  source: null,
  localTime: localTime,
);

void main() {
  late LocalDatabase database;
  late NutritionRepository repository;
  var nextId = 1000;
  // Heute 14:37:42 lokal; Sekunden fallen weg.
  var now = DateTime(2026, 12, 6, 14, 37, 42);

  setUp(() {
    now = DateTime(2026, 12, 6, 14, 37, 42);
    database = LocalDatabase(NativeDatabase.memory());
    repository = NutritionRepository(
      store: LocalSyncStore(database: database, accountId: _accountId),
      ids: () => _id(nextId++),
      clock: () => now,
    );
  });

  tearDown(() => database.close());

  Future<List<NutritionEntry>> entriesOf(String date) async =>
      (await repository.read(date)).day.entries;

  group('Repository', () {
    test('ein neuer Eintrag für heute erhält die aktuelle Uhrzeit', () async {
      await repository.saveEntry(_today, _entry(1));
      expect((await entriesOf(_today)).single.localTime?.format(), '14:37');
    });

    test('ein neuer Eintrag für gestern erhält die Standardzeit', () async {
      await repository.saveEntry(
        _yesterday,
        _entry(1, meal: NutritionMeal.dinner),
      );
      expect((await entriesOf(_yesterday)).single.localTime?.format(), '19:00');
    });

    test('eine gewählte Uhrzeit bleibt und wird synchronisiert', () async {
      await repository.saveEntry(
        _yesterday,
        _entry(1, localTime: const NutritionTime(6, 45)),
      );
      expect((await entriesOf(_yesterday)).single.localTime?.format(), '06:45');
      final outbox = await repository.store.readOutbox(
        aggregateType: 'nutrition-day',
      );
      final sent =
          ((outbox.single.body! as Map)['entries'] as List).single as Map;
      expect(sent['localTime'], '06:45');
    });

    test('Bearbeiten und Verschieben ändern die Uhrzeit nicht', () async {
      await repository.saveEntry(_today, _entry(1));
      await repository.saveEntry(_today, _entry(2));
      now = DateTime(2026, 12, 6, 18, 5);
      final first = (await entriesOf(_today)).first;
      await repository.saveEntry(_today, first.copyWith(amountGrams: 200));
      await repository.moveEntry(
        _today,
        first.entryId,
        NutritionMeal.snacks,
        0,
      );
      final moved = (await entriesOf(_today))
          .singleWhere((item) => item.entryId == first.entryId);
      expect(moved.meal, NutritionMeal.snacks);
      expect(moved.amountGrams, 200);
      expect(moved.localTime?.format(), '14:37');
    });

    test('ein Eintrag aus einem Stand ohne Uhrzeit bleibt beim Bearbeiten '
        'ohne, damit der Server seine Uhrzeit behält', () async {
      await repository.saveEntry(
        _today,
        _entry(1, localTime: const NutritionTime(8, 0)),
      );
      final stored = (await entriesOf(_today)).single;
      final legacy = stored.copyWith(clearLocalTime: true);
      // Eine bestehende ID ohne Uhrzeit ist kein neuer Eintrag.
      await repository.saveEntry(_today, legacy.copyWith(amountGrams: 90));
      expect((await entriesOf(_today)).single.localTime, isNull);
    });

    test('ein Gericht erhält heute die aktuelle Uhrzeit, sonst die '
        'Standardzeit der Mahlzeit', () async {
      final mealId = await repository.saveReusableMeal(
        ReusableMeal(
          name: 'Bowl',
          description: null,
          standardPortion: 1,
          components: [
            ReusableMealComponent(
              componentId: _id(60),
              position: 0,
              name: 'Reis',
              brand: null,
              amountGrams: 100,
              per100Grams: const NutritionTotals(kilocalories: 130),
              source: null,
            ),
            ReusableMealComponent(
              componentId: _id(61),
              position: 1,
              name: 'Huhn',
              brand: null,
              amountGrams: 100,
              per100Grams: const NutritionTotals(kilocalories: 165),
              source: null,
            ),
          ],
        ),
      );
      await repository.copyReusableMealToDay(
        mealId: mealId,
        localDate: _today,
        meal: NutritionMeal.lunch,
      );
      await repository.copyReusableMealToDay(
        mealId: mealId,
        localDate: _yesterday,
        meal: NutritionMeal.lunch,
      );
      expect((await entriesOf(_today)).map((e) => e.localTime?.format()), [
        '14:37',
        '14:37',
      ]);
      expect((await entriesOf(_yesterday)).map((e) => e.localTime?.format()), [
        '12:00',
        '12:00',
      ]);
    });

    test(
      '„Wie gestern“ übernimmt Einträge mit der aktuellen Uhrzeit',
      () async {
        await repository.saveEntry(
          _yesterday,
          _entry(1, localTime: const NutritionTime(7, 10)),
        );
        await repository.copyMealFromDay(
          fromDate: _yesterday,
          toDate: _today,
          meal: NutritionMeal.breakfast,
        );
        expect((await entriesOf(_today)).single.localTime?.format(), '14:37');
      },
    );

    test('eine Vorlage speichert keine Uhrzeit, Anwenden setzt die '
        'Standardzeiten', () async {
      await repository.saveEntry(
        _yesterday,
        _entry(1, localTime: const NutritionTime(7, 10)),
      );
      await repository.saveEntry(
        _yesterday,
        _entry(2, meal: NutritionMeal.dinner),
      );
      final templateId = await repository.saveDayAsTemplate(
        _yesterday,
        name: 'Trainingstag',
      );
      final template = (await repository.readTemplates()).single;
      expect(template.entries.map((e) => e.localTime), [null, null]);
      final row = await repository.store.readAggregate(
        'nutrition-day-template',
        templateId,
      );
      final stored = (row!.workingCopy! as Map)['entries'] as List;
      expect(stored.any((e) => (e as Map).containsKey('localTime')), isFalse);

      await repository.applyTemplate(templateId, _today);
      expect(
        (await entriesOf(_today)).map((e) => (e.meal, e.localTime?.format())),
        [(NutritionMeal.breakfast, '08:00'), (NutritionMeal.dinner, '19:00')],
      );
    });
  });

  group('ViewModel', () {
    Future<NutritionViewModel> viewModelFor(String date) async {
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: date,
      );
      addTearDown(viewModel.dispose);
      await viewModel.load();
      return viewModel;
    }

    Future<bool> addSkyr(NutritionViewModel viewModel, {NutritionTime? time}) =>
        viewModel.addManualEntry(
          productName: 'Skyr',
          amountGrams: 150,
          per100Grams: const NutritionTotals(kilocalories: 63),
          localTime: time,
        );

    test(
      'heute ist die aktuelle Uhrzeit vorbelegt und gilt unverändert',
      () async {
        final viewModel = await viewModelFor(_today);
        viewModel.selectMeal(NutritionMeal.breakfast);
        expect(viewModel.newEntryTime.format(), '14:37');

        expect(await addSkyr(viewModel), isTrue);
        final entry = (await entriesOf(_today)).single;
        expect(entry.meal, NutritionMeal.breakfast);
        expect(entry.localTime?.format(), '14:37');
      },
    );

    test('für gestern ist die Standardzeit der gewählten Mahlzeit '
        'vorbelegt', () async {
      final viewModel = await viewModelFor(_yesterday);
      viewModel.selectMeal(NutritionMeal.dinner);
      expect(viewModel.newEntryTime.format(), '19:00');
      viewModel.selectMeal(NutritionMeal.snacks);
      expect(viewModel.newEntryTime.format(), '15:00');

      expect(await addSkyr(viewModel), isTrue);
      expect((await entriesOf(_yesterday)).single.localTime?.format(), '15:00');
    });

    test('eine beim Erfassen gewählte Uhrzeit wird gespeichert', () async {
      final viewModel = await viewModelFor(_yesterday);
      expect(
        await addSkyr(viewModel, time: const NutritionTime(21, 30)),
        isTrue,
      );
      expect((await entriesOf(_yesterday)).single.localTime?.format(), '21:30');
    });

    test('Bearbeiten ändert die Uhrzeit', () async {
      final viewModel = await viewModelFor(_today);
      await addSkyr(viewModel);
      final entry = (await entriesOf(_today)).single;
      expect(
        await viewModel.updateEntry(
          entry.copyWith(localTime: const NutritionTime(9, 15)),
        ),
        isTrue,
      );
      expect((await entriesOf(_today)).single.localTime?.format(), '09:15');
    });
  });
}
