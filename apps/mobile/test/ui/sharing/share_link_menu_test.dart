import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/nutrition/nutrition_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_screen.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_view_model.dart';
import 'package:gainer_mobile/ui/features/sharing/share_link_sheet.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';

import '../training/training_test_support.dart';
import '../training/workout_flow_test_support.dart';
import 'share_link_test_support.dart';

const _nutritionAccountId = '00000000-0000-4000-8000-000000000824';

/// Einstiege „Als Link teilen“ (Training, nur beendet) und „Tag als Link
/// teilen“ (Ernährungstag) unter „Weitere Aktionen“.
void main() {
  group('Training', () {
    late TrainingHarness harness;
    late ActiveWorkoutController active;
    late ShareLinkTestBed bed;

    setUp(() async {
      harness = await TrainingHarness.create();
      active = ActiveWorkoutController(harness.repository);
      bed = ShareLinkTestBed();
      active.shareLinks = bed.feature;
    });

    tearDown(() async {
      active.dispose();
      await harness.dispose();
    });

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(labelled('Weitere Aktionen'));
      await settle(tester);
    }

    testWidgets('laufendes Training bietet „Als Link teilen“ nicht an', (
      tester,
    ) async {
      final id = await startActiveWorkout(tester, harness, active);
      await pumpWorkoutFromHost(tester, harness, active, id);

      await openMenu(tester);
      expect(find.text('Titel ändern'), findsOneWidget);
      expect(find.text('Als Link teilen'), findsNothing);
    });

    testWidgets('beendetes Training öffnet das Teilen-Sheet', (tester) async {
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 16, 12),
          end: DateTime.utc(2026, 10, 16, 13),
        ),
      );
      await pumpWorkoutFromHost(tester, harness, active, workout!.workoutId);

      await openMenu(tester);
      expect(find.text('Als Link teilen'), findsOneWidget);
      await tester.tap(find.text('Als Link teilen'));
      await settle(tester);

      expect(find.byType(ShareLinkSheet), findsOneWidget);
      expect(find.text('Krafttraining · Push · Fr., 16. Okt.'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('share-link-create')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-link-create')));
      await settle(tester);
      final draft = bed.repository.drafts.single;
      expect(draft.target.kind, ShareLinkKind.workout);
      expect(draft.target.workoutId, workout.workoutId);
    });

    testWidgets('ohne Teilen-Links fehlt der Eintrag', (tester) async {
      active.shareLinks = null;
      final workout = await tester.runAsync(
        () => harness.seedWorkout(
          title: 'Push',
          start: DateTime.utc(2026, 10, 16, 12),
          end: DateTime.utc(2026, 10, 16, 13),
        ),
      );
      await pumpWorkoutFromHost(tester, harness, active, workout!.workoutId);

      await openMenu(tester);
      expect(find.text('Training wiederholen'), findsOneWidget);
      expect(find.text('Als Link teilen'), findsNothing);
    });
  });

  group('Ernährungstag', () {
    Future<void> pumpNutrition(
      WidgetTester tester, {
      ShareLinkTestBed? bed,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final database = LocalDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final store = LocalSyncStore(
        database: database,
        accountId: _nutritionAccountId,
      );
      final repository = NutritionRepository(
        store: store,
        clock: () => DateTime.utc(2026, 10, 12, 10),
        scheduleProjection: () async => TrainingScheduleProjection(
          schedule: null,
          plans: const [],
          workouts: const [],
          today: LocalDay(2026, 10, 12),
        ),
      );
      final viewModel = NutritionViewModel(
        repository: repository,
        localDate: '2026-10-12',
      );
      await tester.pumpWidget(
        trainingTestApp(
          home: NutritionScreen(viewModel: viewModel, shareLinks: bed?.feature),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('„Tag als Link teilen“ öffnet das Teilen-Sheet des Tags', (
      tester,
    ) async {
      final bed = ShareLinkTestBed();
      await pumpNutrition(tester, bed: bed);

      await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Tag als Link teilen'), findsOneWidget);
      await tester.tap(find.text('Tag als Link teilen'));
      await tester.pumpAndSettle();

      expect(find.byType(ShareLinkSheet), findsOneWidget);
      expect(find.text('Tag · Mo., 12. Okt.'), findsOneWidget);
      expect(find.byKey(const ValueKey('share-link-meals')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('share-link-create')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-link-create')));
      await tester.pumpAndSettle();
      final draft = bed.repository.drafts.single;
      expect(draft.target.kind, ShareLinkKind.day);
      expect(draft.target.localDate, '2026-10-12');
    });

    testWidgets('ohne Teilen-Links fehlt der Eintrag', (tester) async {
      await pumpNutrition(tester);

      await tester.tap(find.byKey(const ValueKey('nutrition-more-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Ziele'), findsOneWidget);
      expect(find.text('Tag als Link teilen'), findsNothing);
    });
  });
}
