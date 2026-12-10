import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/nutrition/saved_food_repository.dart'
    show savedFoodAggregateType;
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

const _accountId = '00000000-0000-4000-8000-000000000829';
const _date = '2026-12-10';
const _skyrBarcode = '4012345678901';

SavedFood _food(String name, {List<String> barcodes = const []}) => SavedFood(
  name: name,
  per100Grams: const NutritionTotals(kilocalories: 63, proteinGrams: 11),
  barcodes: barcodes,
);

void main() {
  late LocalDatabase database;
  late _Capture capture;
  var next = 0;

  setUp(() {
    next = 0;
    database = LocalDatabase(NativeDatabase.memory());
    capture = _Capture();
  });
  tearDown(() => database.close());

  Future<NutritionViewModel> viewModel({
    NutritionOnlineProvider? online,
  }) async {
    final repository = NutritionRepository(
      store: LocalSyncStore(database: database, accountId: _accountId),
      online: online,
      capture: capture,
      ids: () =>
          '00000000-0000-4000-8000-${(++next).toString().padLeft(12, '0')}',
      clock: () => DateTime.utc(2026, 12, 10, 12),
    );
    final vm = NutritionViewModel(repository: repository, localDate: _date);
    addTearDown(vm.dispose);
    await vm.load();
    return vm;
  }

  test(
    'save, archive and restore refresh the lists without a status',
    () async {
      final vm = await viewModel();

      final id = await vm.saveSavedFood(_food('Skyr natur'));

      expect(id, isNotNull);
      expect(vm.savedFoods.map((food) => food.value.name), ['Skyr natur']);
      expect(vm.savedFoodAmount(id!).grams, 100);
      expect(vm.statusMessage, isNull);

      expect(await vm.archiveSavedFood(id), isTrue);
      expect(vm.savedFoods, isEmpty);
      expect(vm.archivedSavedFoods.map((food) => food.id), [id]);

      expect(await vm.restoreSavedFood(id), isTrue);
      expect(vm.savedFoods.map((food) => food.id), [id]);
      expect(vm.statusMessage, isNull);
    },
  );

  test(
    'a taken barcode names the other food and keeps the rejection',
    () async {
      final vm = await viewModel();
      final skyr = await vm.saveSavedFood(
        _food('Skyr natur', barcodes: [_skyrBarcode]),
      );

      final other = await vm.saveSavedFood(
        _food('Skyr Vanille', barcodes: [_skyrBarcode]),
      );

      expect(other, isNull);
      expect(vm.errorOperation, NutritionErrorOperation.savedFood);
      expect(vm.errorMessage, 'Dieser Barcode gehört schon zu „Skyr natur“');
      expect(vm.savedFoodRejection?.otherSavedFoodId, skyr);
      expect(vm.savedFoods, hasLength(1));
    },
  );

  test('restoring with a barcode now taken stays archived', () async {
    final vm = await viewModel();
    final old = await vm.saveSavedFood(
      _food('Skyr alt', barcodes: [_skyrBarcode]),
    );
    await vm.archiveSavedFood(old!);
    await vm.saveSavedFood(_food('Skyr neu', barcodes: [_skyrBarcode]));

    expect(await vm.restoreSavedFood(old), isFalse);

    expect(vm.errorMessage, 'Dieser Barcode gehört schon zu „Skyr neu“');
    expect(vm.archivedSavedFoods.map((food) => food.id), [old]);
  });

  test('a saved barcode is found first, also with a failing network', () async {
    final online = _FailingOnline();
    final vm = await viewModel(online: online);
    final id = await vm.saveSavedFood(
      _food('Skyr natur', barcodes: [_skyrBarcode]),
    );
    capture.barcode = _skyrBarcode;

    expect(await vm.lookupBarcode(), isTrue);

    expect(vm.barcodeSavedFood?.id, id);
    expect(vm.barcodeFood, isNull);
    expect(vm.barcodeMissed, isFalse);
    expect(vm.scannedBarcode, _skyrBarcode);
    expect(online.calls, 0);
  });

  test(
    'offline without a saved food ends with „Offline nicht gefunden“',
    () async {
      final vm = await viewModel();
      capture.barcode = '4000000000017';

      expect(await vm.lookupBarcode(), isTrue);

      expect(vm.barcodeMissed, isTrue);
      expect(vm.barcodeMissedOffline, isTrue);
      expect(vm.barcodeSavedFood, isNull);
      expect(vm.scannedBarcode, '4000000000017');
      expect(vm.errorMessage, isNull);

      vm.clearBarcode();
      expect(vm.barcodeMissed, isFalse);
      expect(vm.barcodeMissedOffline, isFalse);
    },
  );

  test('online without a saved food asks Open Food Facts', () async {
    final online = _MissingOnline();
    final vm = await viewModel(online: online);
    capture.barcode = '4000000000017';

    expect(await vm.lookupBarcode(), isTrue);

    expect(online.lookups, ['4000000000017']);
    expect(vm.barcodeMissed, isTrue);
    expect(vm.barcodeMissedOffline, isFalse);
  });

  test('the thousandth-and-first food names the limit', () async {
    for (var index = 0; index < SavedFoodLimits.maxActiveFoods; index++) {
      final foodId =
          '00000000-0000-4000-9000-${index.toString().padLeft(12, '0')}';
      await database
          .into(database.localResources)
          .insert(
            LocalResourcesCompanion.insert(
              aggregateType: savedFoodAggregateType,
              aggregateId: foodId,
              envelopeJson: serverEnvelope(
                aggregateId: foodId,
                snapshot: _food('Food $index').toJson(),
                version: 1,
              ).encode(),
              updatedAtEpochMs: 0,
            ),
          );
    }
    final vm = await viewModel();

    expect(await vm.saveSavedFood(_food('Noch eins')), isNull);

    expect(vm.errorOperation, NutritionErrorOperation.savedFood);
    expect(
      vm.errorMessage,
      'Du hast die Höchstzahl von 1.000 gespeicherten Lebensmitteln erreicht. '
      'Entferne eines, um ein neues anzulegen.',
    );
  });

  test('the label draft goes to the form without a status', () async {
    final vm = await viewModel(online: _LabelOnline());

    await vm.scanLabel(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: false,
    );
    final draft = vm.takeLabelDraft();

    expect(draft?.confirmedPer100Grams?.kilocalories, 400);
    expect(vm.labelDraft, isNull);
    expect(vm.statusMessage, isNull);
  });
}

class _Capture implements CapturePlatform {
  String? barcode;

  @override
  Future<String?> scanBarcode() async => barcode;

  @override
  Future<CapturedImage?> capturePhoto() => chooseImage();

  @override
  Future<CapturedImage?> chooseImage() async => CapturedImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mimeType: 'image/jpeg',
  );
}

/// Jeder Aufruf ins Netz ist ein Fehler.
class _FailingOnline implements NutritionOnlineProvider {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    throw StateError('Kein Netzaufruf erwartet: ${invocation.memberName}');
  }
}

class _MissingOnline implements NutritionOnlineProvider {
  final lookups = <String>[];

  @override
  Future<NutritionFood?> lookupBarcode(String barcode) async {
    lookups.add(barcode);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _LabelOnline implements NutritionOnlineProvider {
  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async => NutritionLabelScanDraft(
    basis: 'Per100Grams',
    servingMassGrams: null,
    kilocalories: const NutritionLabelFieldDraft(
      originalValue: 400,
      per100Grams: 400,
      status: 'Read',
      evidence: '400 kcal',
    ),
    proteinGrams: _missing,
    carbohydrateGrams: _missing,
    fatGrams: _missing,
    canConfirm: true,
    provider: 'OpenAI',
    providerModelVersion: 'model',
    parserVersion: 'nutrition-label-v1',
    scannedAtUtc: DateTime.utc(2026, 12, 10, 10),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

const _missing = NutritionLabelFieldDraft(
  originalValue: null,
  per100Grams: null,
  status: 'Missing',
  evidence: null,
);
