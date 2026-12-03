import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';

import '../core/real_fonts.dart';
import '../training/training_test_support.dart';

/// Ziel-Fortschritt mit echten Schriften auf 320 pt: bei Textgröße 2,0 und
/// knapp unter der Stapelschwelle (1,29) läuft nichts über. Eigene Datei,
/// weil `loadGainerFonts` für die ganze Datei gilt (Goldens nicht hier).
const BodyGoalTarget _cut = (
  kind: BodyGoalKind.cut,
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
  targetDate: '2027-02-01',
);

void main() {
  setUpAll(loadGainerFonts);

  for (final scale in [1.29, 2.0]) {
    for (final unit in WeightUnit.values) {
      testWidgets('Textgröße $scale, ${unit.label}: kein Überlauf', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: CupertinoPageScaffold(
              child: SingleChildScrollView(
                // Seitenrand und Panelinnenabstand wie in der Übersicht.
                padding: const EdgeInsets.all(32),
                child: BodyGoalProgressView(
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
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('zu langsam'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
