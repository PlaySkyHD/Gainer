import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_card_view.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_deck.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';

import 'year_review_ui_test_support.dart';

const _question = 'Wie viel hast du bewegt?';
final _reveal = find.byKey(const ValueKey('year-review-reveal'));
final _slider = find.byKey(const ValueKey('year-review-slider'));
final _share = find.byKey(const ValueKey('year-review-share'));

void main() {
  testWidgets('blättert vor und zurück und bleibt an den Enden stehen', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );
    final first = find.text('Dein 2026 begann am 18. März.');
    expect(first, findsOneWidget);

    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);

    await goToCard(tester, 9);
    expect(find.text('Bis nächstes Jahr.'), findsOneWidget);

    await tapNext(tester);
    await tester.pumpAndSettle();
    expect(find.text('Bis nächstes Jahr.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('year-review-replay')));
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);
  });

  testWidgets('ein Tipp während des Wechsels startet sofort den nächsten', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );

    await tapNext(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(YearReviewCardView), findsNWidgets(2));
    await tapNext(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Unten liegt schon die zweite Karte, die erste ist weg.
    expect(find.text('Dein 2026 begann am 18. März.'), findsNothing);
    expect(find.text(_question), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(YearReviewCardView), findsOneWidget);
    expect(find.text(_question), findsNothing);
  });

  testWidgets('mit reduzierter Bewegung steht jede Karte sofort', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
      disableAnimations: true,
    );

    for (var i = 0; i < 9; i++) {
      await tapNext(tester);
      await tester.pump();
      expect(find.byType(YearReviewCardView), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      if (i == 0) {
        await tester.tap(_reveal);
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse);
        await passDoubleTap(tester);
      }
    }
  });

  testWidgets('Schätzung und Auflösung bleiben bis zum Schließen', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );
    await goToCard(tester, 1);
    final before = tester.widget<CupertinoSlider>(_slider).value;

    // Ein Tipp auf den Regler blättert nicht.
    await tester.tapAt(tester.getTopRight(_slider) - const Offset(20, -20));
    await tester.pumpAndSettle();
    expect(find.text(_question), findsOneWidget);
    await tester.drag(_slider, const Offset(-60, 0));
    await tester.pumpAndSettle();
    final guessed = tester.widget<CupertinoSlider>(_slider).value;
    expect(guessed, isNot(before));

    await tapNext(tester);
    await tester.pumpAndSettle();
    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSlider>(_slider).value, guessed);

    await tester.tap(_reveal);
    await tester.pumpAndSettle();
    expect(_slider, findsNothing);
    expect(find.textContaining('getippt'), findsOneWidget);

    await tapNext(tester);
    await tester.pumpAndSettle();
    await tapBack(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('getippt'), findsOneWidget);
  });

  testWidgets('VoiceOver: Karte als ein Element, Tasten und Ansage', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );
    expect(
      find.semantics.byLabel(
        'Dein 2026 begann am 18. März. 50 Trainingstage. '
        'Je länger der Strahl, desto länger das Training.',
      ),
      findsOne,
    );
    expect(find.semantics.byLabel('Schließen'), findsOne);
    expect(
      find.semantics.byLabel('Zurück').evaluate().single,
      isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
    );

    tester.takeAnnouncements();
    tester.semantics.tap(find.semantics.byLabel('Weiter'));
    await tester.pumpAndSettle();
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains('Karte 2 von 10'),
    );

    final slider = find.semantics.byLabel('Schätzung');
    final value = slider.evaluate().single.value;
    final guess = tester.widget<CupertinoSlider>(_slider).value;
    tester.semantics.customAction(
      slider,
      const CustomSemanticsAction(label: 'Einen Schritt mehr'),
    );
    await tester.pumpAndSettle();
    // 400 t in 160 Schritten.
    expect(tester.widget<CupertinoSlider>(_slider).value, guess + 25);
    expect(value, endsWith('Tonnen'));
    tester.semantics.increase(slider);
    await tester.pumpAndSettle();
    expect(slider.evaluate().single.value, isNot(value));
    expect(
      find.semantics
          .byAction(SemanticsAction.tap)
          .evaluate()
          .map((n) => n.label),
      containsAll(['Schließen', 'Auflösen', 'Zurück', 'Weiter']),
    );
    semantics.dispose();
  });

  testWidgets('teilt ein PNG mit 1080 × 1920 Pixeln, bei Doppeltipp einmal', (
    tester,
  ) async {
    final share = FakeYearReviewShare();
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(smallYearInput()), share: share),
    );
    await goToCard(tester, 1);

    await tester.tap(_share);
    await tester.tap(_share);
    await _untilShared(tester, share);

    final image = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(share.images.single);
      return (await codec.getNextFrame()).image;
    });
    expect((image!.width, image.height), (1080, 1920));
    // Ungedreht: Alle vier Ecken zeigen die Limettenfläche.
    final pixels = await tester.runAsync(image.toByteData);
    int at(int x, int y) => pixels!.getUint32((y * 1080 + x) * 4);
    expect({at(0, 0), at(1079, 0), at(0, 1919), at(1079, 1919)}, {0xCCF82FFF});
    image.dispose();
  });

  testWidgets('ein Doppeltipp auf eine Taste blättert nicht', (tester) async {
    Future<void> doubleTapAt(Offset position) async {
      await tester.tapAt(position);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(position);
      await tester.pumpAndSettle();
      await passDoubleTap(tester);
    }

    final share = FakeYearReviewShare();
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput()), share: share),
    );
    await goToCard(tester, 1);
    await doubleTapAt(tester.getCenter(_reveal));
    expect(find.textContaining('getippt'), findsOneWidget);

    await goToCard(tester, 8);
    final left = tester.getRect(_share).centerLeft + const Offset(20, 0);
    await tester.tapAt(left);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(left);
    await _untilShared(tester, share);
    expect(find.text('Bis nächstes Jahr.'), findsOneWidget);

    await doubleTapAt(
      tester.getCenter(find.byKey(const ValueKey('year-review-replay'))),
    );
    expect(find.text('Dein 2026 begann am 18. März.'), findsOneWidget);
  });

  testWidgets('nach „Noch mal ansehen“ zählt ein schneller Tipp anderswo', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
    );
    await goToCard(tester, 9);
    await tester.tap(find.byKey(const ValueKey('year-review-replay')));
    await tester.pump(const Duration(milliseconds: 100));
    await tapNext(tester);
    await tester.pump(const Duration(milliseconds: 100));
    // Auch zwei schnelle Tipps auf dieselbe Stelle der Karte zählen beide.
    await tapNext(tester);
    await tester.pumpAndSettle();

    // Weder die erste noch die zweite Karte.
    expect(find.text('Dein 2026 begann am 18. März.'), findsNothing);
    expect(find.text(_question), findsNothing);
    expect(find.byType(YearReviewCardView), findsOneWidget);
  });

  testWidgets('direkt nach dem Scrollen zählt ein Tipp', (tester) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(fullYearInput())),
      size: const Size(320, 568),
      textScale: 2,
    );
    const start = Offset(290, 300);
    const offset = Offset(0, -50);
    await tester.dragFrom(start, offset);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(start + offset);
    await tester.pumpAndSettle();

    expect(find.text(_question), findsOneWidget);
  });

  testWidgets('ein Fehler beim Teilen lässt den Rückblick offen', (
    tester,
  ) async {
    final share = FakeYearReviewShare()..fails = true;
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(smallYearInput()), share: share),
    );
    await goToCard(tester, 1);

    await tester.tap(_share);
    await _untilShared(tester, share);
    expect(find.text(yearReviewShareError), findsOneWidget);

    share.fails = false;
    await tester.tap(_share);
    await _untilShared(tester, share, count: 2);
    expect(find.text(yearReviewShareError), findsNothing);
  });

  testWidgets('× schließt den Rückblick', (tester) async {
    final feature = yearReviewFeature(FakeYearReviewSource(smallYearInput()));
    await pumpYearReview(tester, feature);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      CupertinoPageRoute<void>(
        builder: (_) => YearReviewScreen(feature: feature, year: 2026),
      ),
    );
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isTrue);

    await tester.tap(find.byKey(const ValueKey('year-review-close')));
    await tester.pumpAndSettle();

    expect(navigator.canPop(), isFalse);
  });

  for (final scale in [1.0, 1.3, 1.5, 2.0]) {
    testWidgets('320 pt mit Textgröße $scale: nichts läuft über', (
      tester,
    ) async {
      await pumpYearReview(
        tester,
        yearReviewFeature(FakeYearReviewSource(fullYearInput())),
        size: const Size(320, 568),
        textScale: scale,
      );
      for (var i = 0; i < 10; i++) {
        expect(tester.takeException(), isNull, reason: 'Karte ${i + 1}');
        if (i == 1) {
          await tester.ensureVisible(_reveal);
          await tester.pumpAndSettle();
          await tester.tap(_reveal);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'aufgelöst');
          expect(_graphicHeights(tester).reduce(math.max), greaterThan(159));
          await passDoubleTap(tester);
        }
        if (i == 6 || i == 8) {
          expect(_graphicHeights(tester).reduce(math.max), greaterThan(159));
        }
        if (i == 9) {
          await tester.ensureVisible(_share);
          expect(tester.getSize(_share).height, greaterThanOrEqualTo(44));
          break;
        }
        await tapNext(tester);
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('Fehler beim Laden lässt sich wiederholen', (tester) async {
    final source = FakeYearReviewSource(smallYearInput())..failReads = true;
    await pumpYearReview(tester, yearReviewFeature(source));
    expect(find.text(yearReviewLoadError), findsOneWidget);
    expect(find.byKey(const ValueKey('year-review-close')), findsOneWidget);

    source.failReads = false;
    await tester.tap(find.byKey(const ValueKey('year-review-retry')));
    await tester.pumpAndSettle();

    expect(find.byType(YearReviewDeck), findsOneWidget);
  });

  testWidgets('mit vier Trainingstagen fehlen noch Trainings', (tester) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(FakeYearReviewSource(smallYearInput(days: 4))),
    );

    expect(find.text(yearReviewTooLittle), findsOneWidget);
    expect(find.byKey(const ValueKey('year-review-close')), findsOneWidget);
  });
}

/// Höhen der gezeichneten Grafiken der aktuellen Karte.
Iterable<double> _graphicHeights(WidgetTester tester) => tester
    .renderObjectList<RenderCustomPaint>(
      find.descendant(
        of: find.byType(YearReviewCardView),
        matching: find.byType(CustomPaint),
      ),
    )
    .map((box) => box.size.height);

/// `toImage` läuft außerhalb der Testuhr.
Future<void> _untilShared(
  WidgetTester tester,
  FakeYearReviewShare share, {
  int count = 1,
}) async {
  for (var i = 0; i < 100 && share.images.length < count; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(share.images, hasLength(count));
}
