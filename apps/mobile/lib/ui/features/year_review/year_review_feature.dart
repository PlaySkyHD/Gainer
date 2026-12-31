import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/repositories/insights/week_review_source.dart';
import '../../../data/repositories/insights/year_review_share_service.dart';
import '../../../data/repositories/insights/year_review_source.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/insights/year_review.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/navigation/single_instance_route.dart';
import 'year_review_screen.dart';

/// Was der Jahresrückblick des Kontos braucht; Übersicht und Statistik
/// reichen es durch.
class YearReviewFeature {
  const YearReviewFeature({
    required this.source,
    required this.share,
    required this.sounds,
    required this.clock,
    required this.openWorkout,
  });

  final YearReviewSource source;
  final YearReviewShareService share;
  final YearReviewSoundPlatform sounds;

  /// Lokale Uhr für „heute“.
  final DateTime Function() clock;

  /// Öffnet ein Training zum Korrigieren; endet mit der Rückkehr.
  final Future<void> Function(BuildContext context, String workoutId)
  openWorkout;

  /// Jahr des Rückblicks, der gerade verfügbar ist.
  int get year => yearReviewYearOf(LocalDay.of(clock()));
}

/// Rückschauen des Kontos für Übersicht und Statistik: „Deine Woche“ und „Dein
/// Jahr“. Fehlt eine, fehlen ihre Karte und ihre Zeile.
typedef GainerReviews = ({WeekReviewSource? week, YearReviewFeature? year});

const noGainerReviews = (week: null, year: null);

/// Öffnet den Rückblick als Vollbild, höchstens einmal, und merkt ihn als
/// geöffnet.
Future<void> openYearReview(BuildContext context, YearReviewFeature feature) {
  final year = feature.year;
  unawaited(_markSeen(feature.source, year));
  return pushSingleInstance<void>(
    context,
    key: 'year-review',
    builder: (_) => YearReviewScreen(feature: feature, year: year),
  );
}

Future<void> _markSeen(YearReviewSource source, int year) async {
  try {
    await source.markSeen(year);
  } on Object {
    // Dann kann die Mitteilung noch kommen; der Rückblick öffnet trotzdem.
  }
}
