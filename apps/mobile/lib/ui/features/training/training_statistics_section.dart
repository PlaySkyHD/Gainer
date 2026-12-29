import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/cardio/cardio_repository.dart';
import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../cardio/cardio_statistics_area.dart';
import '../sharing/share_link_feature.dart';
import '../week_review/week_review_row.dart';
import '../year_review/year_review_feature.dart';
import '../year_review/year_review_row.dart';
import 'exercise_statistics_screen.dart';
import 'muscle_map_screen.dart';
import 'timed_values_format.dart';
import 'training_analysis_screen.dart';
import 'training_heatmap_card.dart';
import 'training_statistics_view_model.dart';
import 'training_trend_tiles.dart';
import 'warmup_sets_row.dart';

/// Statistik-Segment: alle trainierten Übungen mit aktuellem Rekord. Die
/// Reihenfolge ist „zuletzt trainiert“ zuerst, damit die Übungen des letzten
/// Trainings oben stehen. Die Suche filtert nach Name.
class TrainingStatisticsSection extends StatefulWidget {
  const TrainingStatisticsSection({
    required this.repository,
    this.cardio,
    this.onOpenCalendarDay,
    this.reviews = noGainerReviews,
    this.shareLinks,
    this.revision = 0,
    super.key,
  });

  final TrainingLogRepository repository;

  /// Cardio-Einheiten für den Bereich „Cardio“; ohne Wert entfällt er.
  final CardioRepository? cardio;

  /// Öffnet einen in der Heatmap gewählten Tag im Kalender; ohne Wert fehlt
  /// die Schaltfläche „Im Kalender öffnen“.
  final ValueChanged<LocalDay>? onOpenCalendarDay;

  /// „Deine Woche“ und „Dein Jahr“; fehlt eine, fehlt ihr Einstieg.
  final GainerReviews reviews;

  /// Teilen-Links des Kontos für „Woche als Link teilen“.
  final ShareLinkFeature? shareLinks;

  /// Ein neuer Wert lädt neu, wenn sich Trainings anderswo geändert haben
  /// können.
  final int revision;

  @override
  State<TrainingStatisticsSection> createState() =>
      _TrainingStatisticsSectionState();
}

class _TrainingStatisticsSectionState extends State<TrainingStatisticsSection> {
  late final TrainingStatisticsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = TrainingStatisticsViewModel(
      repository: widget.repository,
      cardio: widget.cardio,
    )..load();
  }

  @override
  void didUpdateWidget(TrainingStatisticsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _open(String exerciseId) async {
    await openExerciseStatistics(
      context,
      repository: widget.repository,
      exerciseId: exerciseId,
    );
    if (mounted) await _viewModel.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final colors = GainerDesign.colorsOf(context);
        final model = _viewModel;
        // Krafttraining und Körpergewicht: nach Cardio, vor den Übungen.
        final trendTiles = [
          if (model.trends case final trends? when model.hasTrendData) ...[
            TrainingTrendTiles(
              trends: trends,
              weightUnit: model.weightUnit,
              onPeriodChanged: model.selectTrendPeriod,
            ),
            const SizedBox(height: GainerSpacing.l),
          ],
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?_weekReviewRow(),
            if (widget.reviews.year case final feature?)
              YearReviewStatisticsRow(
                feature: feature,
                onClosed: _viewModel.load,
                revision: widget.revision,
              ),
            if (model.heatmap case final heatmap?
                when heatmap.trainingDays > 0) ...[
              const GainerSectionHeader(title: 'Trainingstage'),
              const SizedBox(height: GainerSpacing.xs),
              TrainingHeatmapCard(
                heatmap: heatmap,
                onOpenDay: widget.onOpenCalendarDay,
              ),
              const SizedBox(height: GainerSpacing.l),
            ],
            if (widget.cardio case final cardio?)
              CardioStatisticsArea(repository: cardio),
            ...trendTiles,
            if (widget.cardio != null) ...[
              const GainerSectionHeader(title: 'Kraft'),
              const SizedBox(height: GainerSpacing.xs),
            ],
            GainerGroupedSection(
              children: [
                GainerListRow(
                  key: const ValueKey('statistics-muscles'),
                  title: 'Muskeln',
                  subtitle: 'Welche Muskeln du planst und trainierst',
                  leadingIcon: CupertinoIcons.person_fill,
                  showChevron: true,
                  onTap: () =>
                      openMuscleMap(context, repository: widget.repository),
                ),
                GainerListRow(
                  key: const ValueKey('statistics-analysis'),
                  title: 'Trainingsanalyse',
                  subtitle: 'Fortschritt, Ermüdung und Empfehlung je Übung',
                  leadingIcon: CupertinoIcons.chart_bar_alt_fill,
                  showChevron: true,
                  onTap: () => openTrainingAnalysis(
                    context,
                    repository: widget.repository,
                  ),
                ),
              ],
            ),
            const SizedBox(height: GainerSpacing.s),
            WarmupSetsRow(
              value: model.includeWarmups,
              onChanged: model.setIncludeWarmups,
            ),
            const SizedBox(height: GainerSpacing.s),
            if (model.hasLoaded && model.exercises.isNotEmpty) ...[
              GainerSearchField(
                placeholder: 'Übung suchen',
                onChanged: model.setQuery,
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            if (model.errorMessage case final message?) ...[
              GainerCard(
                child: Text(
                  message,
                  style: GainerTypography.body.copyWith(
                    color: colors.destructive,
                  ),
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            _exerciseList(model, colors),
          ],
        );
      },
    );
  }

  /// Zeile „Wochenrückschau“ oben; ohne Daten der Rückschau null.
  Widget? _weekReviewRow() => switch (widget.reviews.week) {
    final source? => WeekReviewStatisticsRow(
      source: source,
      clock: () => widget.repository.nowUtc().toLocal(),
      shareLinks: widget.shareLinks,
      revision: widget.revision,
    ),
    null => null,
  };

  Widget _exerciseList(TrainingStatisticsViewModel model, GainerColors colors) {
    if (model.isLoading && !model.hasLoaded) {
      return const Padding(
        padding: EdgeInsets.all(GainerSpacing.l),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (model.exercises.isEmpty) return const _EmptyStatistics();
    if (model.visibleExercises.isEmpty) {
      return GainerCard(
        padding: const EdgeInsets.all(GainerSpacing.l),
        child: Text(
          'Keine passende Übung gefunden.',
          textAlign: TextAlign.center,
          style: GainerTypography.body.copyWith(color: colors.secondaryText),
        ),
      );
    }
    return GainerGroupedSection(
      children: [
        for (final exercise in model.visibleExercises)
          GainerListRow(
            title: exercise.name,
            subtitle: _exerciseSubtitle(exercise, model.weightUnit),
            value: _exerciseValue(exercise, model.weightUnit),
            showChevron: true,
            onTap: () => _open(exercise.exerciseId),
          ),
      ],
    );
  }
}

/// „Max. 110 kg · zuletzt 3. Dezember“; auf Zeit ohne Gewicht nur das Datum.
String _exerciseSubtitle(TrainedExerciseSummary exercise, WeightUnit unit) {
  final timed = exercise.timed;
  final weight = timed == null ? exercise.maxWeightKg : timed.loadKg;
  final date = formatGermanDate(exercise.lastTrainedAtUtc);
  return timed != null && weight == null
      ? 'Zuletzt $date'
      : 'Max. ${formatStatisticsWeight(weight, unit)} · zuletzt $date';
}

/// Geschätztes One-Rep-Max aus dem besten Satz; auf Zeit oder Strecke die
/// weiteste Strecke, sonst die längste Zeit.
String _exerciseValue(TrainedExerciseSummary exercise, WeightUnit unit) =>
    switch (exercise.timed) {
      (:final distanceMeters?, loadKg: _, durationSeconds: _) =>
        'Max. ${distanceText(distanceMeters).text}',
      (:final durationSeconds?, loadKg: _, distanceMeters: _) =>
        'Max. ${durationText(durationSeconds).text}',
      _ => '1RM ${formatStatisticsWeight(exercise.estimatedOneRepMaxKg, unit)}',
    };

class _EmptyStatistics extends StatelessWidget {
  const _EmptyStatistics();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      padding: const EdgeInsets.all(GainerSpacing.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Noch keine Statistik',
            textAlign: TextAlign.center,
            style: GainerTypography.cardTitle.copyWith(
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          Text(
            'Sobald du beendete Trainings mit erfassten Sätzen hast, erscheinen deine Übungen und Rekorde hier.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
        ],
      ),
    );
  }
}
