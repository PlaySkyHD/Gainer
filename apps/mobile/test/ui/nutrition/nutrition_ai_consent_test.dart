import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/api_nutrition_online_provider.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';

import '../../support/fake_ai_consent.dart';

const _accountId = '00000000-0000-4000-8000-000000000034';

/// Während der Dialog offen ist, dreht der Schätzknopf dahinter; daher
/// feste Schritte statt `pumpAndSettle`.
Future<void> settleBehindDialog(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  Future<NutritionViewModel> pump(
    WidgetTester tester, {
    required _ScriptedOnline online,
    required AiConsentRepository consent,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    var nextId = 500;
    final repository = NutritionRepository(
      store: LocalSyncStore(database: database, accountId: _accountId),
      ids: () =>
          '00000000-0000-4000-8000-${(nextId++).toString().padLeft(12, '0')}',
      clock: () => DateTime.utc(2026, 12, 4, 10),
      capture: _FakeCapture(),
      online: online,
    );
    final viewModel = NutritionViewModel(
      repository: repository,
      localDate: '2026-12-04',
      aiConsent: consent,
    );
    await tester.pumpWidget(
      CupertinoApp(home: NutritionScreen(viewModel: viewModel)),
    );
    await tester.pumpAndSettle();
    return viewModel;
  }

  Future<void> openEstimate(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-estimate')));
    await tester.pumpAndSettle();
  }

  Future<void> runTextEstimate(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const ValueKey('nutrition-estimate-text')),
      'Skyr mit Banane',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-run')));
    await settleBehindDialog(tester);
  }

  testWidgets('text estimate asks first and sends nothing on „Abbrechen“', (
    tester,
  ) async {
    final online = _ScriptedOnline();
    final consent = fakeAiConsent();
    await pump(tester, online: online, consent: consent.repository);
    await openEstimate(tester);
    await runTextEstimate(tester);

    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(online.texts, isEmpty);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(online.texts, isEmpty);
    expect(consent.service.grants, isEmpty);
  });

  testWidgets('„Zustimmen“ runs the estimate and later ones ask no more', (
    tester,
  ) async {
    final online = _ScriptedOnline();
    final consent = fakeAiConsent();
    await pump(tester, online: online, consent: consent.repository);
    await openEstimate(tester);
    await runTextEstimate(tester);

    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(online.texts, ['Skyr mit Banane']);
    expect(consent.service.grants, [1]);

    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-run')));
    await settleBehindDialog(tester);
    expect(find.text(aiConsentTitle), findsNothing);
    expect(online.texts, hasLength(2));
  });

  testWidgets('with consent the photo opens the image source directly', (
    tester,
  ) async {
    final online = _ScriptedOnline();
    final consent = fakeAiConsent(granted: true);
    await pump(tester, online: online, consent: consent.repository);
    await openEstimate(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-photo')));
    await tester.pumpAndSettle();

    expect(find.text(aiConsentTitle), findsNothing);
    expect(find.text('Fotomediathek'), findsOneWidget);
  });

  testWidgets('label without consent asks before the image source', (
    tester,
  ) async {
    final online = _ScriptedOnline();
    final consent = fakeAiConsent();
    await pump(tester, online: online, consent: consent.repository);
    await tester.tap(find.byKey(const ValueKey('nutrition-add-food')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('nutrition-mode-label')),
    );
    await tester.tap(find.byKey(const ValueKey('nutrition-mode-label')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Etikett fotografieren'));
    await tester.pumpAndSettle();

    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(find.text('Fotomediathek'), findsNothing);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.text('Fotomediathek'), findsNothing);
    expect(online.labels, isEmpty);
    expect(consent.service.grants, isEmpty);
  });

  testWidgets('photo without consent asks before the image source', (
    tester,
  ) async {
    final online = _ScriptedOnline();
    final consent = fakeAiConsent();
    await pump(tester, online: online, consent: consent.repository);
    await openEstimate(tester);
    await tester.tap(find.byKey(const ValueKey('nutrition-estimate-photo')));
    await tester.pumpAndSettle();

    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(find.text('Fotomediathek'), findsNothing);
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(find.text('Fotomediathek'), findsOneWidget);
    expect(consent.service.grants, [1]);
  });

  testWidgets('a revoked consent asks again and retries exactly once', (
    tester,
  ) async {
    final online = _ScriptedOnline()..consentMissing = 1;
    final consent = fakeAiConsent(granted: true);
    await pump(tester, online: online, consent: consent.repository);
    await openEstimate(tester);
    await runTextEstimate(tester);

    // Die App kannte eine Zustimmung, der Server nicht mehr.
    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(online.texts, hasLength(1));
    consent.service.granted = false;
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(online.texts, hasLength(2));
    expect(find.text(aiConsentTitle), findsNothing);
  });

  testWidgets('a second refusal after renewing shows an error, no loop', (
    tester,
  ) async {
    final online = _ScriptedOnline()..consentMissing = 2;
    final consent = fakeAiConsent(granted: true);
    final viewModel = await pump(
      tester,
      online: online,
      consent: consent.repository,
    );
    await openEstimate(tester);
    await runTextEstimate(tester);
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();

    expect(online.texts, hasLength(2));
    expect(find.text(aiConsentTitle), findsNothing);
    expect(viewModel.errorMessage, contains('Mehr → Datenschutz'));
  });

  test('a photo retry after renewing sends the image again', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final online = _ScriptedOnline()..consentMissing = 1;
    final viewModel = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(database: database, accountId: _accountId),
        capture: _FakeCapture(),
        online: online,
      ),
      localDate: '2026-12-04',
    );
    var renewals = 0;
    await viewModel.estimateMealFromImage(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: false,
      renewConsent: () async {
        renewals++;
        return true;
      },
    );

    expect(renewals, 1);
    expect(online.images, [
      [1, 2, 3],
      [1, 2, 3],
    ]);
    expect(viewModel.mealEstimateDraft, isNotNull);
    expect(viewModel.errorMessage, isNull);
  });

  test('a label retry after renewing sends the image again', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final online = _ScriptedOnline()..consentMissing = 1;
    final viewModel = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(database: database, accountId: _accountId),
        capture: _FakeCapture(),
        online: online,
      ),
      localDate: '2026-12-04',
    );
    var renewals = 0;
    await viewModel.scanLabel(
      photoConsentConfirmed: true,
      uploadConsentConfirmed: true,
      useCamera: false,
      renewConsent: () async {
        renewals++;
        return true;
      },
    );

    expect(renewals, 1);
    expect(online.labels, [
      [1, 2, 3],
      [1, 2, 3],
    ]);
    expect(viewModel.labelDraft, isNotNull);
    expect(viewModel.errorMessage, isNull);
  });

  test('declining the renewed consent ends the action silently', () async {
    final database = LocalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final online = _ScriptedOnline()..consentMissing = 1;
    final viewModel = NutritionViewModel(
      repository: NutritionRepository(
        store: LocalSyncStore(database: database, accountId: _accountId),
        online: online,
      ),
      localDate: '2026-12-04',
    );
    await viewModel.estimateMeal('Skyr', renewConsent: () async => false);

    expect(online.texts, ['Skyr']);
    expect(viewModel.errorMessage, isNull);
    expect(viewModel.mealEstimateDraft, isNull);
  });
}

class _FakeCapture implements CapturePlatform {
  @override
  Future<CapturedImage?> capturePhoto() => chooseImage();

  @override
  Future<CapturedImage?> chooseImage() async => CapturedImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mimeType: 'image/jpeg',
  );

  @override
  Future<String?> scanBarcode() async => null;
}

/// Schätzt immer einen Bestandteil; die ersten [consentMissing] Anfragen
/// lehnt es wie der Server ohne Zustimmung ab.
class _ScriptedOnline implements NutritionOnlineProvider {
  int consentMissing = 0;
  final texts = <String>[];
  final images = <List<int>>[];
  final labels = <List<int>>[];

  MealEstimateDraft _answer() {
    if (consentMissing > 0) {
      consentMissing--;
      throw mapNutritionApiException(
        const ApiException(
          statusCode: 403,
          code: aiConsentRequiredCode,
          message: 'AI consent is required.',
        ),
        operation: 'Mahlzeitenschätzung',
      );
    }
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
  Future<MealEstimateDraft> estimateMeal(String description) async {
    texts.add(description);
    return _answer();
  }

  @override
  Future<MealEstimateDraft> estimateMealImage({
    required Uint8List image,
    required String mimeType,
  }) async {
    images.add(List.of(image));
    return _answer();
  }

  @override
  Future<NutritionLabelScanDraft> scanLabel({
    required Uint8List image,
    required String mimeType,
  }) async {
    labels.add(List.of(image));
    if (consentMissing > 0) {
      consentMissing--;
      throw mapNutritionApiException(
        const ApiException(
          statusCode: 403,
          code: aiConsentRequiredCode,
          message: 'AI consent is required.',
        ),
        operation: 'Etikettenanalyse',
      );
    }
    return NutritionLabelScanDraft(
      basis: 'Per100Grams',
      servingMassGrams: null,
      kilocalories: const NutritionLabelFieldDraft(
        originalValue: 377,
        per100Grams: 377,
        status: 'Confirmed',
        evidence: null,
      ),
      proteinGrams: const NutritionLabelFieldDraft(
        originalValue: 13,
        per100Grams: 13,
        status: 'Confirmed',
        evidence: null,
      ),
      carbohydrateGrams: const NutritionLabelFieldDraft(
        originalValue: 60,
        per100Grams: 60,
        status: 'Confirmed',
        evidence: null,
      ),
      fatGrams: const NutritionLabelFieldDraft(
        originalValue: 7,
        per100Grams: 7,
        status: 'Confirmed',
        evidence: null,
      ),
      canConfirm: true,
      provider: 'OpenAI',
      providerModelVersion: 'model',
      parserVersion: 'nutrition-label-v1',
      scannedAtUtc: DateTime.utc(2026, 12, 4, 10),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
