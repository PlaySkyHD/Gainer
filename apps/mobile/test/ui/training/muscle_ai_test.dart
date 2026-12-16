import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/muscle_suggestion_service.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/training/muscle_ai.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/muscle_ai_sheet.dart';

import 'muscle_map_test_support.dart';
import 'training_plans_test_support.dart';
import 'training_test_support.dart';

class _FakeService implements MuscleSuggestionService {
  _FakeService(this.replies);

  final List<Object> replies;
  final calls = <List<MuscleAiTurn>>[];
  final names = <String>[];

  @override
  Future<MuscleAiReply> suggest({
    required String name,
    required ExerciseKind kind,
    String? notes,
    List<MuscleAiTurn> turns = const [],
  }) async {
    names.add(name);
    calls.add(turns);
    final next = replies.removeAt(0);
    if (next is MuscleAiReply) return next;
    throw next;
  }
}

String _value(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(Text),
      ),
    )
    .last
    .data!;

void main() {
  Future<TrainingHarness> harnessWith(
    WidgetTester tester,
    MuscleSuggestionService service,
  ) async {
    final harness = await tester.runAsync(
      () => TrainingHarness.create(muscleSuggestions: service),
    );
    addTearDown(() => tester.runAsync(harness!.dispose));
    return harness!;
  }

  Future<void> openAi(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('exercise-muscle-ai'));
    await scrollIntoView(tester, button);
    await tester.tap(button);
    await settle(tester);
  }

  testWidgets('KI fragt nach und der Vorschlag wird übernommen', (
    tester,
  ) async {
    final service = _FakeService([
      const MuscleAiQuestion(
        question: 'Welcher Griff?',
        options: ['Eng', 'Weit'],
      ),
      const MuscleAiSuggestion(
        primary: [Muscle.lats],
        secondary: [Muscle.biceps, Muscle.rearDelts],
        explanation: 'Enger Griff betont den Latissimus.',
      ),
    ]);
    final harness = await harnessWith(tester, service);
    final exercise = await tester.runAsync(
      () => seedExercise(harness, name: 'Rudern Maschine'),
    );
    await openEditorFor(tester, harness, exercise!);

    await openAi(tester);
    expect(find.text('Welcher Griff?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('muscle-ai-option-0')));
    await settle(tester);

    expect(service.names, ['Rudern Maschine', 'Rudern Maschine']);
    expect(service.calls.last.single.answer, 'Eng');
    expect(_value(tester, 'muscle-ai-primary'), 'Latissimus');
    expect(find.text('Enger Griff betont den Latissimus.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('muscle-ai-apply')));
    await settle(tester);

    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('exercise-secondary-muscles')),
    );
    expect(_value(tester, 'exercise-primary-muscles'), 'Latissimus');
    expect(
      _value(tester, 'exercise-secondary-muscles'),
      'Bizeps, Hintere Schulter',
    );
  });

  testWidgets('Tageslimit zeigt eine verständliche Meldung', (tester) async {
    final service = _FakeService([
      const ApiException(
        statusCode: 429,
        code: 'daily_budget_exhausted',
        message: 'exhausted',
      ),
      const MuscleAiSuggestion(
        primary: [Muscle.chest],
        secondary: [],
        explanation: 'Brust.',
      ),
    ]);
    final harness = await harnessWith(tester, service);
    final exercise = await tester.runAsync(
      () => seedExercise(harness, name: 'Brustpresse'),
    );
    await openEditorFor(tester, harness, exercise!);

    await openAi(tester);

    expect(
      find.text(
        'Das Tageslimit für KI-Anfragen ist erreicht. Morgen geht es wieder.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('muscle-ai-retry')));
    await settle(tester);
    expect(_value(tester, 'muscle-ai-primary'), 'Brust');
  });

  testWidgets('nur unbekannte Muskeln: Hinweis statt Übernehmen', (
    tester,
  ) async {
    final service = _FakeService([
      const MuscleAiSuggestion(
        primary: [],
        secondary: [],
        explanation: 'Neu.',
        hasUnknownMuscles: true,
      ),
    ]);
    final harness = await harnessWith(tester, service);
    final exercise = await tester.runAsync(
      () => seedExercise(harness, name: 'Neue Übung'),
    );
    await openEditorFor(tester, harness, exercise!);

    await openAi(tester);

    expect(find.byKey(const ValueKey('muscle-ai-unknown')), findsOneWidget);
    expect(find.byKey(const ValueKey('muscle-ai-apply')), findsNothing);
    expect(find.byKey(const ValueKey('muscle-ai-error')), findsNothing);
  });

  testWidgets('ohne KI-Dienst fehlt der Button', (tester) async {
    final harness = await tester.runAsync(TrainingHarness.create);
    addTearDown(() => tester.runAsync(harness!.dispose));
    final exercise = await tester.runAsync(
      () => seedExercise(harness!, name: 'Brustpresse'),
    );
    await openEditorFor(tester, harness!, exercise!);
    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('exercise-primary-muscles')),
    );

    expect(find.byKey(const ValueKey('exercise-muscle-ai')), findsNothing);
  });

  group('eigene Antwort an der Servergrenze (UTF-16 nach Trim)', () {
    // 💪 zählt in Flutter als ein Graphem, auf dem Server als zwei Einheiten.
    const emoji = '💪';
    final over = '${'a' * 299}$emoji';
    final atLimit = '${'a' * 298}$emoji';
    const hintKey = ValueKey('muscle-ai-answer-length');
    const sendKey = ValueKey('muscle-ai-send');
    const answerKey = ValueKey('muscle-ai-answer');

    Future<_FakeService> openQuestion(
      WidgetTester tester, {
      double textScale = 1,
    }) async {
      final service = _FakeService([
        const MuscleAiQuestion(
          question: 'Welcher Griff?',
          options: ['Eng', 'Weit'],
        ),
        const MuscleAiSuggestion(
          primary: [Muscle.lats],
          secondary: [],
          explanation: 'Latissimus.',
        ),
      ]);
      usePhoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: Builder(
            builder: (context) => CupertinoButton(
              key: const ValueKey('open-sheet'),
              onPressed: () => showMuscleAiSheet(
                context,
                service: service,
                name: 'Rudern Maschine',
                kind: ExerciseKind.strength,
              ),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-sheet')));
      await settle(tester);
      expect(find.text('Welcher Griff?'), findsOneWidget);
      return service;
    }

    GainerPillButton send(WidgetTester tester) =>
        tester.widget<GainerPillButton>(find.byKey(sendKey));

    testWidgets('301 Einheiten bleiben stehen, Senden ist gesperrt', (
      tester,
    ) async {
      final service = await openQuestion(tester);

      await tester.enterText(find.byKey(answerKey), over);
      await tester.pump();

      expect(
        tester
            .widget<CupertinoTextField>(find.byKey(answerKey))
            .controller!
            .text,
        over,
      );
      expect(find.text('301 / 300, bitte kürzen'), findsOneWidget);
      await tester.ensureVisible(find.byKey(hintKey));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('301 von 300 Zeichen, bitte kürzen'),
        findsOneWidget,
      );
      final hint = tester.widget<Text>(
        find.descendant(of: find.byKey(hintKey), matching: find.byType(Text)),
      );
      final colors = GainerDesign.colorsOf(tester.element(find.byKey(hintKey)));
      expect(hint.style!.color, colors.destructive);
      expect(send(tester).onPressed, isNull);

      await tester.tap(find.byKey(sendKey), warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await settle(tester);
      expect(service.calls, hasLength(1));
      expect(find.text('Welcher Griff?'), findsOneWidget);
    });

    testWidgets('300 Einheiten lassen sich senden', (tester) async {
      final service = await openQuestion(tester);

      await tester.enterText(find.byKey(answerKey), '  $atLimit  ');
      await tester.pump();
      expect(find.text('300 / 300'), findsOneWidget);
      expect(send(tester).onPressed, isNotNull);

      await tester.testTextInput.receiveAction(TextInputAction.send);
      await settle(tester);
      expect(service.calls, hasLength(2));
      expect(service.calls.last.single.answer, atLimit);
    });

    testWidgets('Zähler erst ab 80 % in Sekundärfarbe', (tester) async {
      await openQuestion(tester);

      await tester.enterText(find.byKey(answerKey), 'a' * 239);
      await tester.pump();
      expect(find.textContaining('/ 300'), findsNothing);

      await tester.enterText(find.byKey(answerKey), 'a' * 240);
      await tester.pump();
      expect(find.text('240 / 300'), findsOneWidget);
      await tester.ensureVisible(find.byKey(hintKey));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('240 von 300 Zeichen'), findsOneWidget);
      final hint = tester.widget<Text>(find.text('240 / 300'));
      final colors = GainerDesign.colorsOf(tester.element(find.byKey(hintKey)));
      expect(hint.style!.color, colors.secondaryText);
      expect(send(tester).onPressed, isNotNull);
    });

    testWidgets('Antwortfeld wächst bis vier Zeilen und sendet per Taste', (
      tester,
    ) async {
      await openQuestion(tester);
      final field = tester.widget<CupertinoTextField>(find.byKey(answerKey));
      expect(field.maxLength, isNull);
      expect(field.minLines, 1);
      expect(field.maxLines, 4);
      expect(field.textInputAction, TextInputAction.send);
    });

    testWidgets('Textgröße 2: Antwort über der Grenze läuft nicht über', (
      tester,
    ) async {
      await openQuestion(tester, textScale: 2);
      await tester.enterText(find.byKey(answerKey), over);
      await tester.pump();
      await tester.ensureVisible(find.byKey(sendKey));
      await tester.pumpAndSettle();
      expect(find.text('301 / 300, bitte kürzen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
