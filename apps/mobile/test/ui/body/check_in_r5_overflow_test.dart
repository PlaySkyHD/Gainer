import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';
import 'package:gainer_mobile/ui/features/body/check_in_today_panel.dart';

import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

/// Neue Check-in-Bausteine aus R5 mit echten Schriften auf 320 pt: bei
/// Textgröße 2,0 und knapp unter der Stapelschwelle (1,29) läuft nichts
/// über. Eigene Datei, weil `loadGainerFonts` für die ganze Datei gilt
/// (Goldens nicht hier).
const BodyGoalTarget _cut = (
  kind: BodyGoalKind.cut,
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
  targetDate: '2027-02-01',
);

const _scales = [1.29, 2.0];

Future<void> _pump(WidgetTester tester, double scale, Widget child) async {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    trainingTestApp(
      textScale: scale,
      home: CupertinoPageScaffold(
        // Seitenrand und Panelinnenabstand wie im Tab.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadGainerFonts);

  group('Ziel-Fortschritt', () {
    for (final scale in _scales) {
      for (final unit in WeightUnit.values) {
        testWidgets('Textgröße $scale, ${unit.label}: kein Überlauf', (
          tester,
        ) async {
          await _pump(
            tester,
            scale,
            BodyGoalProgressView(
              progress: const BodyGoalProgress(
                status: BodyGoalPace.tooSlow,
                current: (date: '2026-12-03', weightKg: 82.75),
                remainingKg: 4.75,
                achievedPercent: 20,
                rate: (trendKgPerWeek: -0.06, requiredKgPerWeek: -0.55),
                weighInDays: 8,
              ),
              goal: _cut,
              unit: unit,
            ),
          );

          expect(find.text('zu langsam'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('Zustand von heute', () {
    for (final scale in _scales) {
      for (final today in [null, 182.4]) {
        testWidgets('Textgröße $scale, heute ${today ?? 'leer'}: kein '
            'Überlauf', (tester) async {
          await _pump(
            tester,
            scale,
            CheckInTodayPanel(
              todayWeightKg: today,
              latest: (date: '2026-11-25', weightKg: 182.5),
              now: DateTime(2026, 12, 3),
              unit: WeightUnit.lbs,
              onOpen: () {},
            ),
          );

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(
              ValueKey(today == null ? 'body-today-empty' : 'body-today-edit'),
            ),
            findsOneWidget,
          );
        });
      }
    }
  });
}
