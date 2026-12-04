import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/repositories/training/muscle_suggestion_service.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/training/muscle_ai.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';

import '../../support/fake_ai_consent.dart';
import 'muscle_map_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

const _question = MuscleAiQuestion(
  question: 'Welcher Griff?',
  options: ['Eng', 'Weit'],
);

const _consentMissing = ApiException(
  statusCode: 403,
  code: aiConsentRequiredCode,
  message: 'AI consent is required.',
);

class _FakeService implements MuscleSuggestionService {
  _FakeService(this.replies);

  final List<Object> replies;
  int calls = 0;

  @override
  Future<MuscleAiReply> suggest({
    required String name,
    required ExerciseKind kind,
    String? notes,
    List<MuscleAiTurn> turns = const [],
  }) async {
    calls++;
    final next = replies.removeAt(0);
    if (next is MuscleAiReply) return next;
    throw next;
  }
}

void main() {
  Future<void> openEditor(
    WidgetTester tester,
    MuscleSuggestionService service,
    AiConsentRepository consent,
  ) async {
    final harness = await tester.runAsync(
      () => TrainingHarness.create(
        muscleSuggestions: service,
        aiConsent: consent,
      ),
    );
    addTearDown(() => tester.runAsync(harness!.dispose));
    final exercise = await tester.runAsync(
      () => seedExercise(harness!, name: 'Rudern Maschine'),
    );
    await openEditorFor(tester, harness!, exercise!);
  }

  Future<void> tapAi(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('exercise-muscle-ai'));
    await scrollIntoView(tester, button);
    await tester.tap(button);
    await settle(tester);
  }

  testWidgets('without consent the dialog comes before the sheet', (
    tester,
  ) async {
    final service = _FakeService([_question]);
    final consent = fakeAiConsent();
    await openEditor(tester, service, consent.repository);
    await tapAi(tester);

    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(find.text('Muskeln mit KI'), findsNothing);
    expect(service.calls, 0);

    await tester.tap(find.text('Zustimmen'));
    await settle(tester);
    expect(find.text('Welcher Griff?'), findsOneWidget);
    expect(service.calls, 1);
  });

  testWidgets('„Abbrechen“ opens no sheet and sends nothing', (tester) async {
    final service = _FakeService([_question]);
    final consent = fakeAiConsent();
    await openEditor(tester, service, consent.repository);
    await tapAi(tester);

    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(find.text('Muskeln mit KI'), findsNothing);
    expect(service.calls, 0);
  });

  testWidgets('a revoked consent asks again and retries exactly once', (
    tester,
  ) async {
    final service = _FakeService([_consentMissing, _question]);
    final consent = fakeAiConsent(granted: true);
    await openEditor(tester, service, consent.repository);
    await tapAi(tester);

    expect(find.text(aiConsentTitle), findsOneWidget);
    await tester.tap(find.text('Zustimmen'));
    await settle(tester);

    expect(service.calls, 2);
    expect(find.text('Welcher Griff?'), findsOneWidget);
  });

  testWidgets('declining the renewed consent closes the sheet', (tester) async {
    final service = _FakeService([_consentMissing]);
    final consent = fakeAiConsent(granted: true);
    await openEditor(tester, service, consent.repository);
    await tapAi(tester);

    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    await tester.pumpAndSettle();

    expect(service.calls, 1);
    expect(find.text('Muskeln mit KI'), findsNothing);
  });
}
