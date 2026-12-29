import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../../support/fake_ai_consent.dart';

final _photo = find.byKey(const ValueKey('nutrition-estimate-photo'));
final _labelButton = find.text('Etikett fotografieren');

/// Berührungen aus der Kamera, die iOS an die App darunter weiterreicht
/// (#1355).
final _strayTouches = <String, Future<void> Function(WidgetTester)>{
  'Tipp über dem Sheet': (tester) => tester.tapAt(const Offset(195, 50)),
  'Tipp in die Ecke': (tester) => tester.tapAt(Offset.zero),
  'Wischen an der Kopfzeile': (tester) => tester.flingFrom(
    Offset(
      195,
      tester.getCenter(find.byIcon(CupertinoIcons.chevron_left).last).dy,
    ),
    const Offset(0, 300),
    1500,
  ),
  'Tipp auf „Zurück“': (tester) => tester.tapAt(
    tester.getCenter(find.byIcon(CupertinoIcons.chevron_left).last),
  ),
};

void main() {
  late _Camera camera;
  late _Online online;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Öffnet im Sheet „Hinzufügen“ den Weg [mode].
  Future<void> openMode(WidgetTester tester, String mode) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    camera = _Camera();
    online = _Online();
    final viewModel = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(
          database: database,
          accountId: '00000000-0000-4000-8000-000000000034',
        ),
        clock: () => DateTime.utc(2026, 12, 4, 10),
        capture: camera,
        online: online,
      ),
      localDate: '2026-12-04',
      aiConsent: fakeAiConsent(granted: true).repository,
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await settle(tester);
    await tap(tester, find.byKey(const ValueKey('nutrition-add-food')));
    await tap(tester, find.byKey(ValueKey('nutrition-mode-$mode')));
  }

  /// Öffnet im Weg [mode] über [button] die Kamera.
  Future<void> openCamera(
    WidgetTester tester,
    String mode,
    Finder button,
  ) async {
    await openMode(tester, mode);
    await tap(tester, button);
    await tap(tester, find.text('Kamera'));
    // Die Kamera im Vollbild meldet Flutter den Hintergrund.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> closeCamera(WidgetTester tester, CapturedImage? image) async {
    camera.result.complete(image);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  for (final MapEntry(key: name, value: touch) in _strayTouches.entries) {
    testWidgets('$name bei offener Kamera lässt die Schätzung offen', (
      tester,
    ) async {
      await openCamera(tester, 'estimate', _photo);
      await touch(tester);
      await closeCamera(tester, _image());

      expect(online.estimates, 1);
      expect(find.text('Skyr'), findsOneWidget);
    });

    testWidgets('$name bei offener Kamera führt zur Etikett-Prüfung', (
      tester,
    ) async {
      await openCamera(tester, 'label', _labelButton);
      await touch(tester);
      await closeCamera(tester, _image());

      expect(
        find.byKey(const ValueKey('nutrition-label-close')).hitTestable(),
        findsOneWidget,
      );
    });
  }

  testWidgets('ein Tipp bei offenem Barcode-Scanner lässt das Sheet offen', (
    tester,
  ) async {
    await openMode(tester, 'barcode');
    await tester.tapAt(const Offset(195, 50));
    await settle(tester);
    camera.barcode.complete('40012345678901');
    await settle(tester);

    expect(find.text('Produkt nicht gefunden'), findsOneWidget);
  });

  testWidgets('nach dem Abbruch der Kamera schließt ein Tipp auf den '
      'Hintergrund das Sheet wieder', (tester) async {
    await openCamera(tester, 'label', _labelButton);
    await tester.tapAt(const Offset(195, 50));
    await closeCamera(tester, null);
    expect(_labelButton, findsOneWidget);

    await tester.tapAt(const Offset(195, 50));
    await settle(tester);
    expect(_labelButton, findsNothing);
  });
}

CapturedImage _image() =>
    CapturedImage(bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/jpeg');

class _Camera implements CapturePlatform {
  final result = Completer<CapturedImage?>();
  final barcode = Completer<String?>();

  @override
  Future<CapturedImage?> capturePhoto() => result.future;

  @override
  Future<CapturedImage?> chooseImage() => throw UnimplementedError();

  @override
  Future<String?> scanBarcode() => barcode.future;
}

class _Online implements NutritionOnlineProvider {
  int estimates = 0;

  @override
  Future<MealEstimateDraft> estimateMealImage({
    required Uint8List image,
    required String mimeType,
  }) async {
    estimates++;
    return MealEstimateDraft(
      components: const [
        NutritionEstimateComponent(
          name: 'Skyr',
          amountGrams: 250,
          totals: NutritionTotals(kilocalories: 160),
          confidence: 'medium',
          dataGaps: [],
        ),
      ],
      provider: 'OpenAI',
      schemaVersion: 'meal-estimate-v2',
      estimatedAtUtc: DateTime.utc(2026, 12, 4, 10),
    );
  }

  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async {
    const field = NutritionLabelFieldDraft(
      originalValue: 10,
      per100Grams: 10,
      status: 'Converted',
      evidence: null,
    );
    return NutritionLabelScanDraft(
      basis: 'Per100Grams',
      servingMassGrams: null,
      kilocalories: field,
      proteinGrams: field,
      carbohydrateGrams: field,
      fatGrams: field,
      saltGrams: field,
      fiberGrams: field,
      canConfirm: true,
      provider: 'OpenAI',
      providerModelVersion: 'model',
      parserVersion: 'nutrition-label-v1',
      scannedAtUtc: DateTime.utc(2026, 12, 4, 10),
    );
  }

  @override
  Future<NutritionFood?> lookupBarcode(String barcode) async => null;

  @override
  Future<List<NutritionFood>> searchFoods(String query) async => const [];

  @override
  Future<MealEstimateDraft> estimateMeal(String description) =>
      throw UnimplementedError();
}
