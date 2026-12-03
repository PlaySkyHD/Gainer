import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';
import 'package:gainer_mobile/ui/features/body/check_in_today_panel.dart';

import '../training/training_test_support.dart';

/// Bogen der R5-Bausteine im Check-in (Graphit): Ziel-Fortschritt je
/// Zustand und das Panel „Heute“ in beiden Zuständen.
const BodyGoalTarget _cut = (
  kind: BodyGoalKind.cut,
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
  targetDate: '2027-02-01',
);

const BodyGoalTarget _cutNoDate = (
  kind: BodyGoalKind.cut,
  startWeightKg: 84,
  targetWeightKg: 78,
  startDate: '2026-10-01',
  targetDate: null,
);

const BodyGoalTarget _maintain = (
  kind: BodyGoalKind.maintain,
  startWeightKg: 82,
  targetWeightKg: 82,
  startDate: '2026-09-01',
  targetDate: null,
);

const _states = <(BodyGoalTarget, BodyGoalProgress)>[
  (
    _cut,
    BodyGoalProgress(
      status: BodyGoalPace.onTrack,
      current: (date: '2026-12-03', weightKg: 82.4),
      remainingKg: 4.4,
      achievedPercent: 26,
      rate: (trendKgPerWeek: -0.29, requiredKgPerWeek: -0.51),
      weighInDays: 8,
    ),
  ),
  (
    _cutNoDate,
    BodyGoalProgress(
      status: BodyGoalPace.tooSlow,
      current: (date: '2026-12-03', weightKg: 82.45),
      remainingKg: 4.45,
      achievedPercent: 25,
      rate: (trendKgPerWeek: -0.02, requiredKgPerWeek: null),
      weighInDays: 8,
    ),
  ),
  (
    _cut,
    BodyGoalProgress(
      status: BodyGoalPace.reached,
      current: (date: '2026-11-22', weightKg: 77.6),
      remainingKg: 0,
      achievedPercent: 100,
      rate: (trendKgPerWeek: -2.8, requiredKgPerWeek: null),
      weighInDays: 3,
    ),
  ),
  (
    _maintain,
    BodyGoalProgress(
      status: BodyGoalPace.wrongDirection,
      current: (date: '2026-12-03', weightKg: 83.4),
      offsetFromTargetKg: 1.4,
      rate: (trendKgPerWeek: 0.35, requiredKgPerWeek: null),
      weighInDays: 8,
    ),
  ),
];

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Ziel-Fortschritt und Heute-Panel ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        trainingTestApp(
          brightness: brightness,
          home: CupertinoPageScaffold(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CheckInTodayPanel(
                  latest: (date: '2026-12-02', weightKg: 82.5),
                  now: DateTime(2026, 12, 3),
                  unit: WeightUnit.kg,
                  onOpen: () {},
                ),
                const SizedBox(height: 12),
                // Mit Eintrag die Kopfzeile des Gewichtspanels.
                GainerCard(
                  child: CheckInRecordedHeader(
                    weightKg: 82.4,
                    unit: WeightUnit.kg,
                    onEdit: () {},
                  ),
                ),
                for (final (goal, progress) in _states) ...[
                  const SizedBox(height: 12),
                  GainerCard(
                    child: BodyGoalProgressView(
                      progress: progress,
                      goal: goal,
                      unit: WeightUnit.kg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/check_in_r5_${brightness.name}.png'),
      );
    }, tags: ['golden']);
  }
}
