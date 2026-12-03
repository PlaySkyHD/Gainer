import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/body/body_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/body_goal_progress.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/ui/features/body/body_goal_progress_view.dart';
import 'package:gainer_mobile/ui/features/body/body_screen.dart';
import 'package:gainer_mobile/ui/features/body/body_view_model.dart';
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
      testWidgets('Textgröße $scale, heute leer: kein Überlauf', (
        tester,
      ) async {
        await _pump(
          tester,
          scale,
          CheckInTodayPanel(
            latest: (date: '2026-11-25', weightKg: 182.5),
            now: DateTime(2026, 12, 3),
            unit: WeightUnit.lbs,
            onOpen: () {},
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('body-today-empty')), findsOneWidget);
      });

      // Kopfzeile des Gewichtspanels; bis 1,29 steht „Bearbeiten“ rechts
      // daneben, ab 1,3 darunter.
      testWidgets('Textgröße $scale, heute erfasst: kein Überlauf', (
        tester,
      ) async {
        await _pump(
          tester,
          scale,
          CheckInRecordedHeader(
            weightKg: 182.4,
            unit: WeightUnit.lbs,
            onEdit: () {},
          ),
        );

        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.text('Heute erfasst'));
        final edit = tester.getRect(find.byKey(CheckInRecordedHeader.editKey));
        if (scale < CheckInRecordedHeader.stackFrom) {
          expect(edit.left, greaterThanOrEqualTo(title.right));
        } else {
          expect(edit.top, greaterThanOrEqualTo(title.bottom));
        }
      });
    }
  });

  group('Tab Check-in mit Ziel und Check-in von heute', () {
    final now = DateTime(2026, 12, 3, 7, 30);
    String day(int back) {
      final date = DateTime(now.year, now.month, now.day - back);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }

    for (final scale in _scales) {
      testWidgets('Textgröße $scale auf 320 pt: kein Überlauf', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final database = LocalDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        var id = 700;
        final repository = BodyRepository(
          store: LocalSyncStore(
            database: database,
            accountId: '00000000-0000-4000-8000-000000000534',
          ),
          clock: () => now,
          ids: () =>
              '00000000-0000-4000-8000-${(id++).toString().padLeft(12, '0')}',
        );
        await tester.runAsync(() async {
          for (final (back, kg) in [(8, 82.8), (4, 82.6), (0, 82.4)]) {
            await repository.saveCheckIn(
              DailyCheckInInput(
                localDate: day(back),
                weightKg: kg,
                steps: 8460,
              ),
            );
          }
          await repository.activateGoal(
            kind: BodyGoalKind.cut,
            startWeightKg: 84,
            targetWeightKg: 78,
            startDate: '2026-10-01',
            targetDate: '2027-02-01',
          );
        });
        final model = BodyViewModel(repository);
        addTearDown(model.dispose);
        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: BodyScreen(viewModel: model, clock: () => now),
          ),
        );
        await tester.runAsync(model.load);
        await tester.pumpAndSettle();

        final scroll = find.byType(Scrollable).first;
        for (final target in [
          find.byKey(const ValueKey('body-today-edit')),
          find.byKey(const ValueKey('body-open-goal')),
          find.byKey(BodyGoalProgressView.panelKey),
          find.text('auf Kurs'),
        ]) {
          await tester.scrollUntilVisible(target, 80, scrollable: scroll);
          expect(target, findsOneWidget);
          final error = tester.takeException();
          expect(error, isNull, reason: error?.toString());
        }
      });
    }
  });
}
