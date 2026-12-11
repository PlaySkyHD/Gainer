/// Declarations in apps/mobile/lib that had more than 7 parameters when the
/// S107 check was introduced, as `<path> <declaration>` to their count.
///
/// Sonar reports S107 only for new code, so these stay until someone touches
/// them; they must not grow. New declarations get no entry: bundle related
/// values as a record or a small parameter object instead. When a count drops,
/// lower or delete its entry; the check reports stale entries.
const parameterBaseline = <String, int>{
  'lib/data/models/api/api_models.dart ApiDashboardInsights': 13,
  'lib/data/models/api/api_models.dart ApiExerciseCatalogItem': 16,
  'lib/data/models/api/api_models.dart ApiExerciseProgress': 10,
  'lib/data/models/api/api_models.dart ApiFoodProduct': 16,
  'lib/data/models/api/api_models.dart ApiMealEstimateComponent': 13,
  'lib/data/models/api/api_models.dart ApiNutritionInsights': 9,
  'lib/data/models/api/api_models.dart ApiNutritionLabelScanResponse': 13,
  'lib/data/models/api/feedback_api_models.dart ApiFeedbackDetail': 10,
  'lib/data/models/api/feedback_api_models.dart ApiFeedbackSummary': 9,
  'lib/data/models/local/local_mutation.dart LocalMutation': 15,
  'lib/data/repositories/cardio/cardio_preferences.dart CardioPreferenceValues':
      14,
  'lib/data/repositories/cardio/cardio_preferences.dart CardioPreferenceValues.copyWith':
      14,
  'lib/data/repositories/health/check_in_health_coordinator.dart CheckInHealthSnapshot':
      12,
  'lib/data/repositories/health/health_activity_importer.dart HealthActivityImportResult':
      8,
  'lib/data/repositories/health/health_workout_auto_exporter.dart HealthWorkoutAutoExporter':
      8,
  'lib/data/repositories/nutrition/nutrition_repository.dart NutritionEstimateComponent':
      8,
  'lib/data/repositories/nutrition/nutrition_repository.dart NutritionLabelScanDraft':
      13,
  'lib/data/repositories/nutrition/nutrition_repository.dart NutritionSnapshot':
      13,
  'lib/data/repositories/sync/local_conflict_recovery.dart ConflictResourceInfo':
      9,
  'lib/data/repositories/sync/local_sync_store.dart MutationDraft': 15,
  'lib/data/repositories/sync/native_handover_repository.dart NativeHandoverRepository':
      8,
  'lib/data/repositories/training/training_log_repository.dart TrainingLogRepository':
      10,
  'lib/data/repositories/training/training_preferences.dart TrainingPreferenceValues':
      8,
  'lib/data/repositories/training/training_preferences.dart TrainingPreferenceValues.copyWith':
      8,
  'lib/data/services/auth/mobile_auth_controller.dart AccountScope': 29,
  'lib/data/services/auth/mobile_auth_controller.dart MobileAuthController': 19,
  'lib/data/services/local/pending_handover_secret_store.dart PendingHandoverRecord':
      10,
  'lib/data/services/native/watch_session_coordinator.dart WatchSessionCoordinator':
      10,
  'lib/data/services/platform/health_activity_platform.dart HealthWorkout': 13,
  'lib/data/services/platform/platform_ports.dart CardioHealthExport': 12,
  'lib/data/services/platform/platform_ports.dart CompletedWorkoutHealthExport':
      8,
  'lib/data/services/platform/platform_ports.dart HeartRateMonitoringConfig':
      16,
  'lib/data/services/platform/platform_ports.dart HeartRateStatus': 13,
  'lib/data/services/platform/platform_ports.dart LiveActivityState': 8,
  'lib/data/services/platform/watch_platform.dart WatchSetState': 11,
  'lib/data/services/platform/watch_platform.dart WatchState': 13,
  'lib/domain/models/body/body_tracking.dart DailyCheckIn': 14,
  'lib/domain/models/body/body_tracking.dart DailyCheckInInput': 14,
  'lib/domain/models/cardio/cardio_draft.dart CardioDraft': 19,
  'lib/domain/models/cardio/cardio_draft.dart CardioDraft.copyWith': 12,
  'lib/domain/models/cardio/cardio_session.dart CardioSession': 27,
  'lib/domain/models/cardio/cardio_session.dart CardioSession.copyWith': 18,
  'lib/domain/models/insights/week_review.dart WeekReview': 8,
  'lib/domain/models/insights/week_review.dart WeekReviewInput': 14,
  'lib/domain/models/insights/week_review.dart WeekReviewTraining': 8,
  'lib/domain/models/nutrition/energy_derivation_record.dart EnergyDerivationRecord._':
      9,
  'lib/domain/models/nutrition/nutrition.dart NutritionDayTarget': 8,
  'lib/domain/models/nutrition/nutrition.dart NutritionEntry': 11,
  'lib/domain/models/nutrition/nutrition.dart NutritionEntry.copyWith': 14,
  'lib/domain/models/nutrition/nutrition.dart NutritionTargetVersion': 22,
  'lib/domain/models/nutrition/nutrition.dart NutritionTargetVersion.copyWith':
      15,
  'lib/domain/models/nutrition/nutrition.dart ReusableMeal': 8,
  'lib/domain/models/nutrition/nutrition.dart ReusableMealComponent': 9,
  'lib/domain/models/nutrition/nutrition_averages.dart NutritionAverages._': 13,
  'lib/domain/models/nutrition/observed_expenditure.dart ObservedExpenditureWindow':
      13,
  'lib/domain/models/nutrition/recalculation_hint.dart RecalculationHint': 10,
  'lib/domain/models/nutrition/recalculation_hint.dart RecalculationState': 8,
  'lib/domain/models/nutrition/recent_foods.dart RecentFood': 8,
  'lib/domain/models/training/exercise_alternatives.dart ExerciseAlternative':
      10,
  'lib/domain/models/training/exercise_catalog_model.dart CatalogExercise': 17,
  'lib/domain/models/training/exercise_catalog_model.dart CatalogExercise.copyWith':
      17,
  'lib/domain/models/training/exercise_context.dart ExerciseContext': 9,
  'lib/domain/models/training/mobility_exercise.dart MobilityExercise': 10,
  'lib/domain/models/training/training_analysis.dart AnalysisCause': 10,
  'lib/domain/models/training/training_analysis.dart AnalysisSession': 12,
  'lib/domain/models/training/training_analysis.dart ExerciseAnalysis': 18,
  'lib/domain/models/training/training_analysis.dart FatigueSignal': 9,
  'lib/domain/models/training/training_analysis.dart TrainingRecommendation':
      10,
  'lib/domain/models/training/training_plan_model.dart TrainingPlanModel': 8,
  'lib/domain/models/training/training_plan_model.dart TrainingPlanModel.copyWith':
      8,
  'lib/domain/models/training/training_schedule.dart ScheduledTraining': 8,
  'lib/domain/models/training/training_schedule.dart TrainingSchedule': 12,
  'lib/domain/models/training/training_schedule.dart TrainingSchedule.copyWith':
      9,
  'lib/domain/models/training/training_schedule.dart TrainingSchedule.create':
      8,
  'lib/domain/models/training/training_trends.dart TrainingTrends': 14,
  'lib/domain/models/training/workout_model.dart Workout': 14,
  'lib/domain/models/training/workout_model.dart Workout.copyWith': 14,
  'lib/ui/core/components/gainer_date_row.dart GainerDateRow': 12,
  'lib/ui/core/components/gainer_list_row.dart GainerListRow': 17,
  'lib/ui/core/components/gainer_nutrition_summary.dart GainerNutritionSummary':
      12,
  'lib/ui/core/components/gainer_pill_button.dart GainerPillButton': 8,
  'lib/ui/core/components/gainer_pressable.dart GainerPressable': 14,
  'lib/ui/core/components/gainer_readout.dart GainerReadout': 10,
  'lib/ui/core/components/gainer_scaffold.dart GainerScaffold': 8,
  'lib/ui/core/components/gainer_scaffold.dart _ListTitle': 8,
  'lib/ui/core/components/gainer_scale.dart GainerScale': 9,
  'lib/ui/core/components/gainer_scale.dart _ScalePainter': 10,
  'lib/ui/core/components/gainer_segmented_control.dart _Segment': 8,
  'lib/ui/core/components/gainer_text_field_row.dart GainerTextFieldRow': 14,
  'lib/ui/core/components/gainer_time_picker.dart GainerDurationPicker': 9,
  'lib/ui/core/components/gainer_time_picker.dart GainerStepperButton': 8,
  'lib/ui/core/theme/gainer_colors.dart GainerColors': 32,
  'lib/ui/features/access/auth_screen.dart _AuthField': 9,
  'lib/ui/features/body/body_screen.dart BodyScreen': 8,
  'lib/ui/features/body/check_in_tiles.dart CheckInTile': 8,
  'lib/ui/features/body/check_in_weight_panel.dart CheckInWeightField': 8,
  'lib/ui/features/body/check_in_weight_panel.dart CheckInWeightPanel': 8,
  'lib/ui/features/calendar/calendar_day_view.dart CalendarDayView': 21,
  'lib/ui/features/calendar/calendar_month_grid.dart CalendarMonthGrid': 9,
  'lib/ui/features/calendar/calendar_screen.dart CalendarScreen': 23,
  'lib/ui/features/calendar/calendar_view_model.dart CalendarNutrition': 10,
  'lib/ui/features/calendar/calendar_view_model.dart CalendarNutritionTarget':
      10,
  'lib/ui/features/cardio/cardio_heart_rate_chart.dart CardioChartPainter': 9,
  'lib/ui/features/cardio/cardio_metric_grid.dart CardioMetric': 9,
  'lib/ui/features/cardio/cardio_progress_charts.dart CardioWeeklyBars': 10,
  'lib/ui/features/cardio/cardio_session_controller.dart CardioSessionController':
      12,
  'lib/ui/features/cardio/gainer_track_map.dart GainerTrackMap': 11,
  'lib/ui/features/cardio/hrv_measurement_controller.dart HrvMeasurementController':
      11,
  'lib/ui/features/nutrition/nutrition_entry_composer.dart _AmountStep': 10,
  'lib/ui/features/nutrition/nutrition_entry_composer.dart _FoodSearchField': 8,
  'lib/ui/features/nutrition/nutrition_screen_cupertino.dart _FormPage': 10,
  'lib/ui/features/nutrition/nutrition_screen_cupertino.dart _MealSection': 12,
  'lib/ui/features/nutrition/nutrition_screen_cupertino.dart _RecipeEditorState':
      10,
  'lib/ui/features/progress/today_overview.dart TodayWeightOverview': 11,
  'lib/ui/features/progress/today_overview.dart _WeightCard': 10,
  'lib/ui/features/sync/sync_screen.dart SyncScreen': 10,
  'lib/ui/features/training/rest_timer_controller.dart RestTimerController': 9,
  'lib/ui/features/training/set_row.dart SetRow': 23,
  'lib/ui/features/training/set_row.dart _NumberInput': 13,
  'lib/ui/features/training/training_diary_section.dart TrainingDiarySection':
      9,
  'lib/ui/features/training/training_today_card.dart TrainingTodayCard': 11,
  'lib/ui/features/training/training_today_card.dart _OpenToday': 8,
  'lib/ui/features/training/training_window_keys.dart TrainingWindowKey': 9,
  'lib/ui/features/week_review/week_review_sheet.dart _WeekContent': 8,
};
