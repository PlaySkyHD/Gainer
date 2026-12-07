import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/insights/week_review.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_sheet.dart';
import 'package:gainer_mobile/ui/features/week_review/week_review_view_model.dart';

import '../calendar/calendar_test_support.dart';
import '../core/components/display_harness.dart';
import '../feedback_test_support.dart';
import '../training/training_plans_test_support.dart';
import '../training/training_test_support.dart';
import 'week_review_test_support.dart';

/// Vorwoche 23.–29. November (heute [mondayMorning]); Schritte an drei Tagen,
/// Cardio am Dienstag mit 75 min im Zielbereich (Wochenziel 150 min), in
/// der Woche davor 30 min.
WeekReviewInput _input() => WeekReviewInput(
  weekStart: LocalDay(2026, 11, 23),
  cardioSessions: [
    _session(DateTime.utc(2026, 11, 17, 10), inZone: 30),
    _session(DateTime.utc(2026, 11, 24, 10), inZone: 75),
  ],
  dailySteps: const [
    (date: '2026-11-23', value: 2000),
    (date: '2026-11-25', value: 8000),
    (date: '2026-11-27', value: 12000),
  ],
);

WeekReviewCardioSession _session(DateTime start, {required int inZone}) => (
  startedAtUtc: start,
  endedAtUtc: start.add(const Duration(minutes: 80)),
  timeInZone: Duration(minutes: inZone),
  deleted: false,
);

const _sheetWidth = 390.0;

Future<void> _pumpSheet(
  WidgetTester tester, {
  bool disableAnimations = false,
  double textScale = 1,
  bool settle = true,
  double width = _sheetWidth,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final model = WeekReviewViewModel(
    source: FakeWeekReviewSource(_input()),
    clock: mondayMorning,
  );
  addTearDown(model.dispose);
  await model.load();
  await tester.pumpWidget(
    displayHarness(
      disableAnimations: disableAnimations,
      textScale: textScale,
      padding: EdgeInsets.zero,
      child: SizedBox(height: 800, child: WeekReviewSheet(model: model)),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Zeiger der einzigen Skala (Cardio) relativ zu ihrem linken Rand.
double _needle(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(GainerScale),
    matching: find.byType(CustomPaint),
  );
  final paint = tester.widget<CustomPaint>(finder.first);
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, tester.getSize(finder.first));
  final needle = GainerColors.light.needle.toARGB32();
  for (final call in canvas.invocations) {
    final args = call.invocation.positionalArguments;
    if (call.invocation.memberName != #drawRRect &&
        call.invocation.memberName != #drawRect) {
      continue;
    }
    final paint = args[1] as Paint;
    if (paint.style == PaintingStyle.fill && paint.color.toARGB32() == needle) {
      final shape = args[0];
      return (shape is RRect ? shape.outerRect : shape as Rect).center.dx;
    }
  }
  throw StateError('Kein Zeiger gezeichnet');
}

double _scaleWidth(WidgetTester tester) =>
    tester.getSize(find.byType(GainerScale).first).width;

Finder _day(int index) => find.byKey(ValueKey('week-review-day-$index'));

final _detail = find.byKey(const ValueKey('week-review-day-detail'));

void main() {
  testWidgets('Sheet: Streifen nur mit Zeilen der Bereiche mit Daten', (
    tester,
  ) async {
    await _pumpSheet(tester);

    expect(find.byKey(const ValueKey('week-review-summary')), findsNothing);
    expect(find.byKey(const ValueKey('week-review-strip')), findsOneWidget);
    for (final area in ['training', 'calories', 'protein']) {
      expect(find.byKey(ValueKey('week-review-strip-$area')), findsNothing);
    }
    final steps = find.byKey(const ValueKey('week-review-strip-steps'));
    Finder cells(String key) =>
        find.descendant(of: steps, matching: find.byKey(ValueKey(key)));
    expect(cells('week-review-cell-filled-1'), findsOneWidget);
    expect(cells('week-review-cell-filled-3'), findsOneWidget);
    expect(cells('week-review-cell-filled-4'), findsOneWidget);
    expect(cells('week-review-cell-empty-0'), findsNWidgets(4));
    expect(
      find.byKey(const ValueKey('week-review-strip-cardio')),
      findsOneWidget,
    );
    expect(find.text('75 / 150 min'), findsOneWidget);
    expect(find.text('im Zielbereich'), findsOneWidget);
  });

  testWidgets('Tagesauswahl: Detail, Haptik, Abwahl, Wochenwechsel', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    final semantics = tester.ensureSemantics();
    await _pumpSheet(tester);
    expect(_detail, findsNothing);
    expect(tester.getSize(_day(0)).width, greaterThanOrEqualTo(44));

    await tester.tap(_day(0));
    await tester.pump();
    expect(find.text('Mo., 23. Nov. · 2.000 Schritte'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    expect(
      tester.getSemantics(_day(0)),
      isSemantics(
        label: 'Montag, 23. November: 2.000 Schritte',
        isButton: true,
        isSelected: true,
      ),
    );
    expect(
      tester.getSemantics(_day(1)),
      isSemantics(isButton: true, isSelected: false),
    );

    await tester.tap(_day(0));
    await tester.pump();
    expect(_detail, findsNothing);

    await tester.tap(_day(5));
    await tester.pump();
    expect(find.text('Sa., 28. Nov. · Keine Einträge'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('week-review-previous')));
    await tester.pumpAndSettle();
    expect(find.text('16.–22. November'), findsOneWidget);
    expect(_detail, findsNothing);
    semantics.dispose();
  });

  testWidgets('Skalen füllen beim ersten Aufbau einmal von 0', (tester) async {
    await _pumpSheet(tester, settle: false);
    final width = _scaleWidth(tester);
    expect(_needle(tester), lessThan(2));

    await tester.pump(GainerScale.fillFromZero);
    await tester.pump(const Duration(milliseconds: 16));
    expect(_needle(tester), moreOrLessEquals(width * 0.5, epsilon: 1));
  });

  testWidgets('Wochenwechsel: Skala läuft vom aktuellen Wert, nicht von 0', (
    tester,
  ) async {
    await _pumpSheet(tester);
    final width = _scaleWidth(tester);
    expect(_needle(tester), moreOrLessEquals(width * 0.5, epsilon: 1));

    await tester.tap(find.byKey(const ValueKey('week-review-previous')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_needle(tester), greaterThan(width * 0.4));

    await tester.pumpAndSettle();
    expect(_needle(tester), moreOrLessEquals(width * 0.2, epsilon: 1));
  });

  testWidgets('reduzierte Bewegung: Skala steht nach dem ersten Frame', (
    tester,
  ) async {
    await _pumpSheet(tester, disableAnimations: true, settle: false);

    expect(
      _needle(tester),
      moreOrLessEquals(_scaleWidth(tester) * 0.5, epsilon: 1),
    );
  });

  testWidgets('390-pt-Telefon mit Geist: Beschriftung links, Spalten 44 pt', (
    tester,
  ) async {
    // Die Testschrift ist breiter als Geist; hier zählt die echte Breite.
    final geist = File('assets/fonts/geist/Geist-Regular.ttf');
    await tester.runAsync(
      () =>
          (FontLoader(GainerFonts.sans)..addFont(
                Future.value(ByteData.sublistView(geist.readAsBytesSync())),
              ))
              .load(),
    );
    // Sheet-Inhalt bei 390 pt Bildschirm: 2 × 8 pt Sheet-Rand.
    await _pumpSheet(tester, width: 390 - 16);

    final strip = find.byKey(const ValueKey('week-review-strip'));
    final labelText = find.descendant(
      of: strip,
      matching: find.text('Schritte'),
    );
    final label = tester.getTopLeft(labelText);
    final cells = find.descendant(
      of: find.byKey(const ValueKey('week-review-strip-steps')),
      matching: find.byKey(const ValueKey('week-review-cell-filled-1')),
    );
    expect(
      tester.getCenter(cells).dy,
      closeTo(tester.getCenter(labelText).dy, 2),
    );
    expect(label.dx, lessThan(tester.getTopLeft(cells).dx));
    expect(tester.getSize(_day(0)).width, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('Sheet bei Textgröße $scale ohne Überlauf', (tester) async {
      await _pumpSheet(tester, textScale: scale);

      expect(tester.takeException(), isNull);
      await tester.tap(_day(2));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Mi., 25. Nov. · 8.000 Schritte'), findsOneWidget);
    });
  }

  group('Karte', () {
    final card = find.byKey(const ValueKey('week-review-card'));
    LocalDay oct(int day) => LocalDay(2026, 10, day);
    Finder tile(String area) => find.byKey(ValueKey('week-review-tile-$area'));
    final strip = find.byKey(const ValueKey('week-review-strip-training'));

    /// Vorwoche 12.–18. Oktober mit Training, Ernährung mit Ziel und
    /// Gewicht mit Vorwoche.
    Future<void> seedFull(CalendarHarness harness) async {
      await harness.target(from: '2026-10-01', kcal: 2400, protein: 160);
      await harness.finishedEmpty('Pull', oct(13));
      await harness.finishedEmpty('Beine', oct(15));
      await harness.food(oct(13), kcal: 2400, protein: 150);
      await harness.food(oct(14), kcal: 3000, protein: 100);
      await harness.checkIn(oct(8), weightKg: 82.9);
      await harness.checkIn(oct(14), weightKg: 82.4);
    }

    testWidgets('volle Woche: vier Kacheln, Trainingsstreifen, kein Satz', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() => seedFull(harness));
      await pumpCalendar(tester, harness, weekReview: harness.weekReview());

      for (final area in ['training', 'volume', 'nutrition', 'weight']) {
        expect(tile(area), findsOneWidget, reason: area);
      }
      expect(strip, findsOneWidget);
      expect(find.textContaining('Trainingstage.'), findsNothing);
      expect(
        find.descendant(of: tile('nutrition'), matching: find.text('1/2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile('weight'), matching: find.text('↓ −0,5 kg')),
        findsOneWidget,
      );
      final label = tester.widget<GainerPressable>(card).semanticLabel;
      expect(label, endsWith('Training am Dienstag und Donnerstag.'));
      expect(label, contains('2 Trainingstage.'));

      await tester.tap(strip);
      await settle(tester);
      expect(find.byType(WeekReviewSheet), findsOneWidget);
    });

    testWidgets('Tippen auf eine Kachel öffnet das Sheet', (tester) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() => seedFull(harness));
      await pumpCalendar(tester, harness, weekReview: harness.weekReview());

      await tester.tap(tile('weight'));
      await settle(tester);
      expect(find.byType(WeekReviewSheet), findsOneWidget);
    });

    testWidgets('nur Gewicht: eine Kachel, kein Streifen', (tester) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() => harness.checkIn(oct(14), weightKg: 80));
      await pumpCalendar(tester, harness, weekReview: harness.weekReview());

      expect(tile('weight'), findsOneWidget);
      expect(tile('training'), findsNothing);
      expect(strip, findsNothing);
    });

    testWidgets('nur Cardio: Hinweistext statt Kacheln und Streifen', (
      tester,
    ) async {
      usePhoneSize(tester);
      final harness = await createCalendarHarness(tester);
      await tester.runAsync(() => harness.cardioOn(oct(15)));
      await pumpCalendar(tester, harness, weekReview: harness.weekReview());

      expect(
        find.byKey(const ValueKey('week-review-card-fallback')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('week-review-tiles')), findsNothing);
      expect(strip, findsNothing);
    });

    for (final scale in [1.3, 1.5, 2.0]) {
      testWidgets('Textgröße $scale: kein Überlauf, ab > 1,5 einspaltig', (
        tester,
      ) async {
        usePhoneSize(tester);
        final harness = await createCalendarHarness(tester);
        await tester.runAsync(() => seedFull(harness));
        await pumpCalendar(
          tester,
          harness,
          textScale: scale,
          weekReview: harness.weekReview(),
        );

        expect(tester.takeException(), isNull);
        final training = tester.getTopLeft(tile('training'));
        final volume = tester.getTopLeft(tile('volume'));
        if (scale > 1.5) {
          expect(volume.dx, training.dx);
          expect(volume.dy, greaterThan(training.dy));
        } else {
          expect(volume.dy, training.dy);
          expect(volume.dx, greaterThan(training.dx));
        }
      });
    }
  });
}
