import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';

import '../feedback_test_support.dart';
import 'year_review_ui_test_support.dart';

final _reveal = find.byKey(const ValueKey('year-review-reveal'));
final _soundButton = find.byKey(const ValueKey('year-review-sound'));
const _volumeCard = 1;

/// Der Schlag beim Akkord ist derselbe wie beim Löschen.
const _hapticHighlight = hapticDelete;

void main() {
  late FakeYearReviewSource source;
  late FakeYearReviewSounds sounds;
  late int exerciseCard;

  setUp(() {
    source = FakeYearReviewSource(fullYearInput());
    sounds = FakeYearReviewSounds();
    exerciseCard = computeYearReview(source.input).cards
        .indexWhere((card) => card is YearExerciseCard);
  });

  Future<List<String>> open(WidgetTester tester, {bool still = false}) async {
    final haptics = recordHaptics(tester);
    await pumpYearReview(
      tester,
      yearReviewFeature(source, sounds: sounds),
      disableAnimations: still,
    );
    return haptics;
  }

  /// Blättert bis Karte [index] und vergisst, was dabei zu hören war.
  Future<void> skipTo(
    WidgetTester tester,
    int index,
    List<String> haptics,
  ) async {
    await goToCard(tester, index);
    await passDoubleTap(tester);
    sounds.calls.clear();
    haptics.clear();
  }

  testWidgets('Öffnen bleibt still, jeder Wechsel ploppt und tickt', (
    tester,
  ) async {
    final haptics = await open(tester);
    expect(sounds.calls, isEmpty);
    expect(haptics, isEmpty);

    // Am Anfang führt Zurück nirgends hin.
    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(sounds.calls, isEmpty);
    expect(haptics, isEmpty);

    await tapNext(tester);
    await tester.pumpAndSettle();
    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step, YearReviewSound.step]);
    expect(haptics, [hapticSelection, hapticSelection]);
  });

  testWidgets('Auflösen tickt, der Schlag kommt mit der fertigen Zahl', (
    tester,
  ) async {
    final haptics = await open(tester);
    await skipTo(tester, _volumeCard, haptics);

    await tester.tap(_reveal);
    await tester.pump(const Duration(milliseconds: 850));
    expect(sounds.takePlayed(), [YearReviewSound.count]);
    // Die Taste selbst gibt wie bisher eine Auswahlhaptik.
    expect(haptics, [hapticSelection]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(haptics, [hapticSelection, hapticHeavy]);
  });

  testWidgets('Weiter während des Hochzählens beendet Ton und Schlag', (
    tester,
  ) async {
    final haptics = await open(tester);
    await skipTo(tester, _volumeCard, haptics);

    await tester.tap(_reveal);
    await tester.pump(const Duration(milliseconds: 500));
    sounds.calls.clear();
    haptics.clear();
    await tapNext(tester);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(sounds.calls, [null, YearReviewSound.step]);
    expect(haptics, [hapticSelection]);
  });

  testWidgets('Übung des Jahres: Akkord nur vorwärts und nach dem Plopp', (
    tester,
  ) async {
    final haptics = await open(tester);
    await skipTo(tester, exerciseCard - 1, haptics);

    await tapNext(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(sounds.takePlayed(), [YearReviewSound.step]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(sounds.takePlayed(), [YearReviewSound.chord]);
    expect(haptics, [hapticSelection, _hapticHighlight]);

    await tapNext(tester);
    await tester.pumpAndSettle();
    sounds.calls.clear();
    haptics.clear();
    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step]);
    expect(haptics, [hapticSelection]);
  });

  testWidgets('schnelles Blättern lässt den Akkord aus', (tester) async {
    final haptics = await open(tester);
    await skipTo(tester, exerciseCard - 1, haptics);

    await tapNext(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step, YearReviewSound.step]);
    expect(haptics, [hapticSelection, hapticSelection]);
  });

  testWidgets('Abschluss: Finale, danach ist Weiter still', (tester) async {
    final haptics = await open(tester);
    await skipTo(tester, 8, haptics);

    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step, YearReviewSound.finale]);
    expect(haptics, [hapticSelection, hapticSuccess]);

    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.calls, isEmpty);

    await tester.tap(find.byKey(const ValueKey('year-review-replay')));
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step]);
  });

  testWidgets('reduzierte Bewegung: nur die Höhepunkte, und zwar sofort', (
    tester,
  ) async {
    final haptics = await open(tester, still: true);
    await tapNext(tester);
    await tester.pump();
    expect(sounds.takePlayed(), isEmpty);
    expect(haptics, [hapticSelection]);

    haptics.clear();
    await passDoubleTap(tester);
    await tester.tap(_reveal);
    await tester.pump();
    expect(sounds.takePlayed(), [YearReviewSound.impact]);
    expect(haptics, [hapticSelection, hapticHeavy]);

    await passDoubleTap(tester);
    await skipTo(tester, exerciseCard - 1 - _volumeCard, haptics);
    await tapNext(tester);
    await tester.pump();
    expect(sounds.takePlayed(), [YearReviewSound.chord]);
    expect(haptics, [hapticSelection, _hapticHighlight]);
  });

  testWidgets('Schließen beendet Ton und Geplantes', (tester) async {
    final haptics = recordHaptics(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => YearReviewScreen(
                  feature: yearReviewFeature(source, sounds: sounds),
                  year: 2026,
                ),
              ),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    await passDoubleTap(tester);
    await skipTo(tester, _volumeCard, haptics);
    await tester.tap(_reveal);
    await tester.pump(const Duration(milliseconds: 300));
    haptics.clear();

    await tester.tap(find.byKey(const ValueKey('year-review-close')));
    await tester.pump();
    expect(sounds.calls, [null, YearReviewSound.count, null]);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(YearReviewScreen), findsNothing);
    // Nur die Auswahlhaptik des ×.
    expect(haptics, [hapticSelection]);
  });

  testWidgets('Ton aus: still mit Haptik, auch beim nächsten Öffnen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final haptics = await open(tester);
    expect(tester.getSize(_soundButton).shortestSide, greaterThanOrEqualTo(44));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ton')),
      isSemantics(label: 'Ton', isToggled: true, hasTapAction: true),
    );

    await tester.tap(_soundButton);
    await tester.pumpAndSettle();
    // Der Knopf blättert nicht und beendet einen laufenden Ton.
    expect(find.text('Dein 2026 begann am 18. März.'), findsOneWidget);
    expect(sounds.calls, [null]);
    expect(source.soundOn, isFalse);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ton')),
      isSemantics(label: 'Ton', isToggled: false),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    sounds.calls.clear();
    haptics.clear();
    await open(tester).then((recorded) async {
      await tapNext(tester);
      await tester.pumpAndSettle();
      expect(sounds.calls, isEmpty);
      expect(recorded, [hapticSelection]);
    });

    await tester.tap(_soundButton);
    await tester.pumpAndSettle();
    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step]);
    semantics.dispose();
  });

  testWidgets('Fehler bei Ton und Merker stören nicht', (tester) async {
    sounds.fails = true;
    await open(tester);
    source.failWrites = true;

    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), [YearReviewSound.step]);
    await tester.tap(_soundButton);
    await tester.pumpAndSettle();
    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(sounds.takePlayed(), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
