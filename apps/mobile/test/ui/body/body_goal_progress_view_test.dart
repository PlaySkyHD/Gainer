import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';

import '../core/real_fonts.dart';
import '../training/training_test_support.dart';
import 'plain_text_finder.dart';

/// Ziel-Fortschritt im Check-in und in der Übersicht (R5 F.2).
const BodyGoalTarget _cut = (
  kind: BodyGoalKind.cut,
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
  targetDate: '2027-02-01',
);

final BodyGoalTarget _cutNoDate = (
  kind: _cut.kind,
  startWeightKg: _cut.startWeightKg,
  targetWeightKg: _cut.targetWeightKg,
  startDate: _cut.startDate,
  targetDate: null,
);

const BodyGoalTarget _maintain = (
  kind: BodyGoalKind.maintain,
  startWeightKg: 82,
  targetWeightKg: 82,
  startDate: '2026-09-01',
  targetDate: null,
);

const _today = (date: '2026-12-03', weightKg: 82.4);

BodyGoalProgress _open(
  BodyGoalPace status, {
  double? trend = -0.29,
  double? required = -0.51,
  int weighInDays = 8,
}) => BodyGoalProgress(
  status: status,
  current: _today,
  remainingKg: 4.4,
  achievedPercent: 26,
  rate: (trendKgPerWeek: trend, requiredKgPerWeek: required),
  weighInDays: weighInDays,
);

BodyGoalProgress _held(BodyGoalPace status, double offset, {double? trend}) =>
    BodyGoalProgress(
      status: status,
      current: (date: '2026-12-03', weightKg: 82 + offset),
      offsetFromTargetKg: offset,
      rate: (trendKgPerWeek: trend, requiredKgPerWeek: null),
      weighInDays: 8,
    );

Future<void> _pump(
  WidgetTester tester,
  BodyGoalProgress progress, {
  BodyGoalTarget goal = _cut,
  WeightUnit unit = WeightUnit.kg,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home: CupertinoPageScaffold(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: BodyGoalProgressView(
              progress: progress,
              goal: goal,
              unit: unit,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Was VoiceOver liest: das Panel ist ein Element.
String _spoken(WidgetTester tester) =>
    tester.getSemantics(find.byKey(BodyGoalProgressView.panelKey)).label;

Finder get _warning => find.byWidgetPredicate(
  (widget) => widget is GainerGlyphIcon && widget.glyph == GainerGlyph.warning,
);

void main() {
  group('Abnehmen offen', () {
    testWidgets('auf Kurs: Rest, Anteil, Häkchen und Erklärung mit Rate', (
      tester,
    ) async {
      await _pump(tester, _open(BodyGoalPace.onTrack));

      expect(findPlainText('noch 4,4 kg bis 78 kg'), findsOneWidget);
      expect(findPlainText('26 % geschafft'), findsOneWidget);
      expect(find.text('auf Kurs'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);
      expect(
        findPlainText(
          'Trend seit Zielbeginn −0,29 kg/Woche · nötig −0,51 kg/Woche',
        ),
        findsOneWidget,
      );
      final scale = tester.widget<GainerScale>(find.byType(GainerScale));
      expect(scale.emphasis, GainerScaleEmphasis.secondary);
      expect(scale.progress, closeTo(.26, 1e-9));
      expect(find.byType(GainerSignalSurface), findsNothing);
      expect(
        _spoken(tester),
        'Körperziel: noch 4,4 Kilogramm bis 78 Kilogramm, '
        '26 Prozent geschafft, auf Kurs',
      );
    });

    testWidgets('zu langsam mit Zieldatum: Warndreieck und nötige Rate', (
      tester,
    ) async {
      await _pump(
        tester,
        _open(BodyGoalPace.tooSlow, trend: -0.06, required: -0.55),
      );

      expect(find.text('zu langsam'), findsOneWidget);
      expect(_warning, findsOneWidget);
      expect(
        findPlainText(
          'Trend seit Zielbeginn −0,06 kg/Woche · nötig −0,55 kg/Woche',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ohne Zieldatum: „kaum Bewegung“ und nur der Trend', (
      tester,
    ) async {
      await _pump(
        tester,
        _open(BodyGoalPace.tooSlow, trend: -0.02, required: null),
        goal: _cutNoDate,
      );

      expect(find.text('kaum Bewegung'), findsOneWidget);
      expect(find.text('zu langsam'), findsNothing);
      expect(_warning, findsOneWidget);
      expect(
        findPlainText('Trend seit Zielbeginn −0,02 kg/Woche'),
        findsOneWidget,
      );
    });

    testWidgets('ohne Zieldatum auf Kurs: Erklärung nur mit Trend', (
      tester,
    ) async {
      await _pump(
        tester,
        _open(BodyGoalPace.onTrack, required: null),
        goal: _cutNoDate,
      );

      expect(find.text('auf Kurs'), findsOneWidget);
      expect(
        findPlainText('Trend seit Zielbeginn −0,29 kg/Woche'),
        findsOneWidget,
      );
    });

    testWidgets('falsche Richtung: Warndreieck, keine Erklärung', (
      tester,
    ) async {
      await _pump(
        tester,
        _open(BodyGoalPace.wrongDirection, trend: 0.35, required: -0.63),
      );

      expect(find.text('falsche Richtung'), findsOneWidget);
      expect(_warning, findsOneWidget);
      expect(find.textContaining('Trend seit Zielbeginn'), findsNothing);
    });

    testWidgets('zu wenig Messungen: ohne Symbol, Bewertung ab 3 Messungen', (
      tester,
    ) async {
      await _pump(
        tester,
        _open(
          BodyGoalPace.insufficientData,
          trend: null,
          required: -0.58,
          weighInDays: 2,
        ),
      );

      expect(find.text('zu wenig Messungen'), findsOneWidget);
      expect(_warning, findsNothing);
      expect(find.byIcon(CupertinoIcons.checkmark_alt), findsNothing);
      expect(
        find.text('Bewertung ab 3 Messungen seit Zielbeginn'),
        findsOneWidget,
      );
      expect(findPlainText('noch 4,4 kg bis 78 kg'), findsOneWidget);
    });
  });

  testWidgets('Ziel erreicht: volle Skala ohne Signal und Haken-Quadrat', (
    tester,
  ) async {
    await _pump(
      tester,
      const BodyGoalProgress(
        status: BodyGoalPace.reached,
        current: (date: '2026-11-22', weightKg: 77.6),
        remainingKg: 0,
        achievedPercent: 100,
        rate: (trendKgPerWeek: -2.8, requiredKgPerWeek: null),
        weighInDays: 3,
      ),
    );

    expect(findPlainText('Ziel 78 kg erreicht'), findsOneWidget);
    expect(findPlainText('100 % geschafft'), findsOneWidget);
    expect(find.text('Ziel erreicht'), findsOneWidget);
    expect(find.byKey(BodyGoalProgressView.doneMarkKey), findsOneWidget);
    final scale = tester.widget<GainerScale>(find.byType(GainerScale));
    expect(scale.emphasis, GainerScaleEmphasis.secondary);
    expect(scale.progress, 1);
    expect(find.byType(GainerSignalSurface), findsNothing);
    expect(find.textContaining('Trend seit Zielbeginn'), findsNothing);
  });

  group('Halten', () {
    testWidgets('über dem Ziel und stabil', (tester) async {
      await _pump(
        tester,
        _held(BodyGoalPace.onTrack, 0.4, trend: 0.04),
        goal: _maintain,
      );

      expect(findPlainText('0,4 kg über 82 kg'), findsOneWidget);
      expect(find.text('stabil'), findsOneWidget);
      expect(find.byType(GainerScale), findsNothing);
      expect(find.textContaining('geschafft'), findsNothing);
      expect(
        findPlainText('Trend seit Zielbeginn +0,04 kg/Woche'),
        findsOneWidget,
      );
      expect(
        _spoken(tester),
        'Körperziel: 0,4 Kilogramm über 82 Kilogramm, stabil',
      );
    });

    testWidgets('unter dem Ziel', (tester) async {
      await _pump(
        tester,
        _held(BodyGoalPace.onTrack, -0.3, trend: 0),
        goal: _maintain,
      );

      expect(findPlainText('0,3 kg unter 82 kg'), findsOneWidget);
    });

    testWidgets('genau beim Ziel', (tester) async {
      await _pump(
        tester,
        _held(BodyGoalPace.onTrack, 0, trend: 0),
        goal: _maintain,
      );

      expect(findPlainText('genau bei 82 kg'), findsOneWidget);
    });

    testWidgets('entfernt sich: Warndreieck', (tester) async {
      await _pump(
        tester,
        _held(BodyGoalPace.wrongDirection, 1.4, trend: 0.35),
        goal: _maintain,
      );

      expect(find.text('entfernt sich'), findsOneWidget);
      expect(_warning, findsOneWidget);
    });

    testWidgets('zu wenig Messungen', (tester) async {
      await _pump(
        tester,
        _held(BodyGoalPace.insufficientData, 0.4),
        goal: _maintain,
      );

      expect(find.text('zu wenig Messungen'), findsOneWidget);
      expect(
        find.text('Bewertung ab 3 Messungen seit Zielbeginn'),
        findsOneWidget,
      );
    });
  });

  testWidgets('kein Gewicht in 30 Tagen: nur der Hinweis', (tester) async {
    await _pump(
      tester,
      const BodyGoalProgress(
        status: BodyGoalPace.insufficientData,
        current: null,
        weighInDays: 0,
      ),
    );

    expect(find.text('Kein Gewicht in den letzten 30 Tagen'), findsOneWidget);
    expect(find.byType(GainerScale), findsNothing);
    expect(find.text('zu wenig Messungen'), findsNothing);
    expect(_spoken(tester), 'Körperziel: Kein Gewicht in den letzten 30 Tagen');
  });

  // Council R4 Nit 8: Bei großer Schrift stand „kg“ allein in der Zeile.
  group('Einheit bricht nicht vom Wert ab', () {
    setUpAll(loadGainerFonts);

    testWidgets('geschütztes Leerzeichen vor jeder Einheit', (tester) async {
      await _pump(tester, _open(BodyGoalPace.onTrack));

      expect(find.text('noch 4,4\u00A0kg bis 78\u00A0kg'), findsOneWidget);
      expect(find.text('26\u00A0% geschafft'), findsOneWidget);
    });

    // Breite des Gewichtspanels: 320 bis 393 pt abzüglich Seitenrand und
    // Panelabstand; jede Breite, an der sonst eine Zeile umbrechen könnte.
    testWidgets('Textgröße 2,0: Wert und „kg“ stehen in einer Zeile', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      for (var width = 240.0; width <= 393; width += 3) {
        tester.view.physicalSize = Size(width, 844);
        await _pump(tester, _open(BodyGoalPace.onTrack), textScale: 2);

        final headline = findPlainText('noch 4,4 kg bis 78 kg');
        expect(headline, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: headline, matching: find.byType(RichText)),
        );
        final text = paragraph.text.toPlainText();
        for (final value in ['4,4', '78']) {
          final start = text.indexOf(value);
          final end = start + value.length;
          final number = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: end),
          );
          final unit = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: end + 1, extentOffset: end + 3),
          );
          expect(
            unit.single.top,
            number.last.top,
            reason: '„$value kg“ bei $width pt',
          );
        }
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('Kontoeinheit lbs: Rest, Ziel und Rate in Pfund', (tester) async {
    await _pump(tester, _open(BodyGoalPace.onTrack), unit: WeightUnit.lbs);

    expect(findPlainText('noch 9,7 lbs bis 172 lbs'), findsOneWidget);
    expect(
      findPlainText(
        'Trend seit Zielbeginn −0,64 lbs/Woche · nötig −1,12 lbs/Woche',
      ),
      findsOneWidget,
    );
    expect(
      _spoken(tester),
      'Körperziel: noch 9,7 Pfund bis 172 Pfund, 26 Prozent geschafft, '
      'auf Kurs',
    );
  });
}
