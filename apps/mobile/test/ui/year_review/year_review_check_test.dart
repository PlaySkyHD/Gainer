import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/year_review.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_check_page.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_deck.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_feature.dart';
import 'package:gainer_mobile/ui/features/year_review/year_review_screen.dart';

import '../core/components/display_harness.dart';
import 'year_review_ui_test_support.dart';

Finder _set(int index) => find.byKey(ValueKey('year-review-set-odd-$index'));

Finder _button(int index, String label) =>
    find.descendant(of: _set(index), matching: find.text(label));

final _continue = find.byKey(const ValueKey('year-review-continue'));

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Lässt die Bestätigung mit „Rückgängig“ ablaufen.
Future<void> _finishConfirmation(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

/// Öffnet den Rückblick über einer Seite, damit er sich schließen lässt.
Future<void> _openOnRoute(
  WidgetTester tester,
  FakeYearReviewSource source,
) async {
  await tester.pumpWidget(
    displayHarness(
      child: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () => openYearReview(context, yearReviewFeature(source)),
          child: const Text('Öffnen'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('„Stimmt so“ entfernt den Satz, „Rückgängig“ holt ihn zurück', (
    tester,
  ) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    final source = FakeYearReviewSource(
      fullYearInput(oddRepetitions: [101, 95]),
    );
    await pumpYearReview(tester, yearReviewFeature(source));
    expect(_set(0), findsOneWidget);
    expect(_set(1), findsOneWidget);

    await _tapVisible(tester, _button(0, 'Stimmt so'));
    expect(_set(0), findsNothing);
    expect(haptics, ['HapticFeedbackType.selectionClick']);

    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();
    expect(_set(0), findsOneWidget);
    expect(source.confirmed, isEmpty);
    await _finishConfirmation(tester);
  });

  testWidgets('sind alle Sätze geklärt, bleibt nur der Weg zum Rückblick', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(
        FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
      ),
    );

    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await _finishConfirmation(tester);
    expect(find.text('Alles geklärt.'), findsOneWidget);

    await _tapVisible(tester, _continue);
    expect(find.byType(YearReviewDeck), findsOneWidget);
  });

  testWidgets('„Korrigieren“ öffnet das Training und liest danach neu', (
    tester,
  ) async {
    final source = FakeYearReviewSource(
      fullYearInput(oddRepetitions: [101, 95]),
    );
    final opened = <String>[];
    final target = source.input.workouts[5].workoutId;
    await pumpYearReview(
      tester,
      yearReviewFeature(
        source,
        openWorkout: (workoutId) async {
          opened.add(workoutId);
          source.input = fullYearInput(oddRepetitions: [10, 95]);
        },
      ),
    );

    await _tapVisible(tester, _button(0, 'Korrigieren'));

    expect(opened, [target]);
    expect(_set(0), findsNothing);
    expect(_set(1), findsOneWidget);
  });

  testWidgets('lässt sich die Bestätigung nicht speichern, bleibt er offen', (
    tester,
  ) async {
    final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]))
      ..failWrites = true;
    await pumpYearReview(tester, yearReviewFeature(source));

    await _tapVisible(tester, _button(0, 'Stimmt so'));
    expect(_set(0), findsOneWidget);
    expect(find.text(yearReviewConfirmError), findsOneWidget);

    source.failWrites = false;
    await _tapVisible(tester, _button(0, 'Stimmt so'));
    expect(_set(0), findsNothing);
    expect(find.text(yearReviewConfirmError), findsNothing);
    await _finishConfirmation(tester);
  });

  testWidgets('in einer langen Liste steht der Fehler am Satz', (tester) async {
    final semantics = tester.ensureSemantics();
    final source = FakeYearReviewSource(
      fullYearInput(oddRepetitions: [for (var i = 0; i < 10; i++) 101 + i]),
    )..failWrites = true;
    await pumpYearReview(tester, yearReviewFeature(source));
    tester.takeAnnouncements();

    await _tapVisible(tester, _button(0, 'Stimmt so'));

    final error = find.descendant(
      of: _set(0),
      matching: find.text(yearReviewConfirmError),
    );
    expect(error.hitTestable(), findsOneWidget);
    expect(find.text(yearReviewConfirmError), findsOneWidget);
    expect(
      tester.takeAnnouncements().map((a) => a.message),
      contains(yearReviewConfirmError),
    );
    semantics.dispose();
  });

  testWidgets('„Rückgängig“ erreicht einen neu geöffneten Rückblick', (
    tester,
  ) async {
    final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]));
    await _openOnRoute(tester, source);
    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await tester.tap(find.byKey(const ValueKey('year-review-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
    double volume() => tester
        .widget<YearReviewDeck>(find.byType(YearReviewDeck))
        .review
        .cards
        .whereType<YearVolumeCard>()
        .single
        .volumeKg;
    final confirmed = volume();

    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();

    expect(volume(), closeTo(confirmed - 101 * 45, 1e-6));
    await _finishConfirmation(tester);
  });

  testWidgets('ein Fehler nach dem Weitergehen wird gemeldet', (tester) async {
    final gate = Completer<void>();
    final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]))
      ..writeGate = gate.future
      ..failWrites = true;
    await pumpYearReview(tester, yearReviewFeature(source));

    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await _tapVisible(tester, _continue);
    gate.complete();
    await tester.pump();
    await tester.pump();

    expect(find.text('Satz nicht gespeichert'), findsOneWidget);
    await _finishConfirmation(tester);
  });

  testWidgets('scheitert „Rückgängig“, bleibt es für einen neuen Versuch', (
    tester,
  ) async {
    final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]));
    await pumpYearReview(tester, yearReviewFeature(source));
    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await _tapVisible(tester, _continue);

    source.failWrites = true;
    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();
    expect(find.text('Satz bleibt bestätigt'), findsOneWidget);
    expect(source.confirmed, hasLength(1));

    source.failWrites = false;
    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();
    expect(source.confirmed, isEmpty);
    await _finishConfirmation(tester);
  });

  testWidgets('nach dem Schließen meldet „Rückgängig“ seinen Fehler', (
    tester,
  ) async {
    final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]));
    await _openOnRoute(tester, source);
    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await tester.tap(find.byKey(const ValueKey('year-review-close')));
    await tester.pumpAndSettle();
    expect(find.byType(YearReviewScreen), findsNothing);

    source.failWrites = true;
    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();
    expect(find.text('Satz bleibt bestätigt'), findsOneWidget);

    source.failWrites = false;
    await tester.tap(find.byKey(gainerConfirmationActionKey));
    await tester.pumpAndSettle();
    expect(source.confirmed, isEmpty);
    await _finishConfirmation(tester);
  });

  for (final (moment, closing) in [
    ('nach dem Schließen', Duration.zero),
    ('während des Schließens', const Duration(milliseconds: 50)),
  ]) {
    testWidgets('scheitert „Stimmt so“ $moment, wird es gemeldet', (
      tester,
    ) async {
      final gate = Completer<void>();
      final source = FakeYearReviewSource(fullYearInput(oddRepetitions: [101]))
        ..writeGate = gate.future
        ..failWrites = true;
      await _openOnRoute(tester, source);
      await _tapVisible(tester, _button(0, 'Stimmt so'));
      await tester.tap(find.byKey(const ValueKey('year-review-close')));
      if (closing == Duration.zero) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
        await tester.pump(closing);
        expect(find.byType(YearReviewScreen), findsOneWidget);
      }

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(YearReviewScreen), findsNothing);
      expect(find.text('Satz nicht gespeichert'), findsOneWidget);
      await _finishConfirmation(tester);
    });
  }

  testWidgets('ein Doppeltipp auf „Rückgängig“ blättert nicht', (tester) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(
        FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
      ),
    );
    await _tapVisible(tester, _button(0, 'Stimmt so'));
    await _tapVisible(tester, _continue);
    await passDoubleTap(tester);
    final position = tester.getCenter(find.byKey(gainerConfirmationActionKey));

    await tester.tapAt(position);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 55));
    }
    expect(find.byKey(gainerConfirmationActionKey), findsNothing);
    await tester.tapAt(position);
    await tester.pumpAndSettle();

    expect(find.text('Dein 2026 begann am 18. März.'), findsOneWidget);
  });

  testWidgets('ein Doppeltipp auf „Weiter“ überspringt keine Karte', (
    tester,
  ) async {
    await pumpYearReview(
      tester,
      yearReviewFeature(
        FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
      ),
    );
    await tester.ensureVisible(_continue);
    final position = tester.getCenter(_continue);

    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(position);
    await tester.pumpAndSettle();

    expect(find.text('Dein 2026 begann am 18. März.'), findsOneWidget);
  });

  testWidgets('offene Sätze fragen beim nächsten Öffnen erneut', (
    tester,
  ) async {
    final feature = yearReviewFeature(
      FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
    );
    await pumpYearReview(tester, feature);
    await _tapVisible(tester, _continue);
    expect(find.byType(YearReviewDeck), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpYearReview(tester, feature);

    expect(find.byType(YearReviewCheckPage), findsOneWidget);
  });

  for (final scale in [1.2, 1.3, 1.5, 2.0]) {
    testWidgets('320 pt mit Textgröße $scale: nichts läuft über', (
      tester,
    ) async {
      await pumpYearReview(
        tester,
        yearReviewFeature(
          FakeYearReviewSource(fullYearInput(oddRepetitions: [101])),
        ),
        size: const Size(320, 568),
        textScale: scale,
      );

      await tester.scrollUntilVisible(
        _continue,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
