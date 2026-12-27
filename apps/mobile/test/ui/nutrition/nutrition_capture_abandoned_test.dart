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

void main() {
  late _LoadingCapture capture;
  late _CountingOnline online;
  late NutritionViewModel viewModel;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    capture = _LoadingCapture();
    online = _CountingOnline();
    viewModel = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(
          database: database,
          accountId: '00000000-0000-4000-8000-000000000034',
        ),
        clock: () => DateTime.utc(2026, 12, 4, 10),
        capture: capture,
        online: online,
      ),
      localDate: '2026-12-04',
      aiConsent: fakeAiConsent(granted: true).repository,
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();
  }

  /// Feste Schritte: Neben einer laufenden Aufnahme dreht der Schätzknopf.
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

  Future<void> open(WidgetTester tester, String mode) async {
    await tap(tester, find.byKey(const ValueKey('nutrition-add-food')));
    await tap(tester, find.byKey(ValueKey('nutrition-mode-$mode')));
  }

  Future<void> pickPhoto(WidgetTester tester) async {
    await tap(tester, _photo);
    await tap(tester, find.text('Fotomediathek'));
  }

  Future<void> closeTopRoute(WidgetTester tester) async {
    tester
        .state<NavigatorState>(
          find.byType(Navigator, skipOffstage: false).first,
        )
        .pop();
    await settle(tester);
  }

  testWidgets('wer das Sheet schließt, während das Foto lädt, kann gleich '
      'wieder eines schätzen', (tester) async {
    await pump(tester);
    await open(tester, 'estimate');
    await pickPhoto(tester);
    expect(capture.loading, hasLength(1));
    await closeTopRoute(tester);

    await open(tester, 'estimate');
    await pickPhoto(tester);
    expect(capture.loading, hasLength(2));
    capture.answer();
    await settle(tester);
    expect(online.estimates, 1);
    expect(viewModel.mealEstimateDraft, isNotNull);
    expect(viewModel.errorMessage, isNull);
  });

  testWidgets('nach dem Schließen geht auch der Barcode wieder', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, 'estimate');
    await pickPhoto(tester);
    await closeTopRoute(tester);

    expect(await viewModel.scanBarcodeOnly(), '4000000000001');
    expect(await viewModel.lookupBarcode(), isTrue);
  });

  testWidgets('ein Foto, das erst nach dem Schließen kommt, wird nicht '
      'gesendet', (tester) async {
    await pump(tester);
    await open(tester, 'estimate');
    await pickPhoto(tester);
    await closeTopRoute(tester);
    expect(viewModel.isLoading, isFalse);

    capture.answer();
    await settle(tester);
    expect(online.estimates, 0);
    expect(viewModel.mealEstimateDraft, isNull);
    expect(viewModel.statusMessage, isNull);
  });

  testWidgets('eine Schätzung, die beim Schließen schon läuft, läuft weiter', (
    tester,
  ) async {
    await pump(tester);
    online.gate = Completer<void>();
    await open(tester, 'estimate');
    await pickPhoto(tester);
    capture.answer();
    await settle(tester);
    expect(online.estimates, 1);
    await closeTopRoute(tester);
    expect(viewModel.isLoading, isTrue);

    online.gate!.complete();
    await settle(tester);
    expect(viewModel.isLoading, isFalse);
  });

  testWidgets('auch das Formular „Eigenes Lebensmittel“ gibt seine Aufnahme '
      'beim Schließen auf', (tester) async {
    await pump(tester);
    await open(tester, 'saved');
    await tap(tester, find.byKey(const ValueKey('nutrition-saved-new')));
    await tap(tester, find.text('Etikett scannen').last);
    await tap(tester, find.text('Fotomediathek'));
    expect(capture.loading, hasLength(1));
    await closeTopRoute(tester);

    expect(viewModel.isLoading, isFalse);
    // Eine neuere Schätzung behält ihre Meldung.
    await viewModel.estimateMeal('Skyr');
    final status = viewModel.statusMessage;
    expect(status, isNotNull);
    capture.answer();
    await settle(tester);
    expect(viewModel.statusMessage, status);
    expect(online.labels, 0);
    expect(viewModel.errorMessage, isNull);
  });

  testWidgets('das Schließen des Formulars lässt eine Aufnahme laufen, die '
      'schon vorher begann', (tester) async {
    await pump(tester);
    await open(tester, 'saved');
    final before = viewModel.scanLabel(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: false,
    );
    await tap(tester, find.byKey(const ValueKey('nutrition-saved-new')));
    await closeTopRoute(tester);
    expect(viewModel.isLoading, isTrue);
    capture.answer();
    await before;
    expect(online.labels, 1);
  });

  testWidgets('ein zweiter Tipp während der Aufnahme bleibt wirkungslos', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, 'estimate');
    await pickPhoto(tester);
    expect(await viewModel.lookupBarcode(), isFalse);
    capture.answer();
    await settle(tester);
    expect(online.estimates, 1);
  });
}

/// Wie `NativeCapture.swift`: Die Mediathek ist zu, iOS lädt das Foto noch.
/// Ein neuer Aufruf beendet das alte Laden als abgebrochen.
class _LoadingCapture implements CapturePlatform {
  final loading = <Completer<CapturedImage?>>[];

  void _begin() {
    for (final old in loading) {
      if (!old.isCompleted) old.complete(null);
    }
  }

  void answer() => loading.last.complete(
    CapturedImage(bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/jpeg'),
  );

  @override
  Future<CapturedImage?> chooseImage() {
    _begin();
    loading.add(Completer());
    return loading.last.future;
  }

  @override
  Future<CapturedImage?> capturePhoto() => chooseImage();

  @override
  Future<String?> scanBarcode() async {
    _begin();
    return '4000000000001';
  }
}

class _CountingOnline implements NutritionOnlineProvider {
  int estimates = 0;
  int labels = 0;

  static MealEstimateDraft get _draft => MealEstimateDraft(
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

  /// Hält die Schätzung auf dem Server an.
  Completer<void>? gate;

  @override
  Future<MealEstimateDraft> estimateMealImage({
    required Uint8List image,
    required String mimeType,
  }) async {
    estimates++;
    await gate?.future;
    return _draft;
  }

  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async {
    labels++;
    throw UnimplementedError();
  }

  @override
  Future<NutritionFood?> lookupBarcode(String barcode) async => null;

  @override
  Future<List<NutritionFood>> searchFoods(String query) async => const [];

  @override
  Future<MealEstimateDraft> estimateMeal(String description) async => _draft;
}
