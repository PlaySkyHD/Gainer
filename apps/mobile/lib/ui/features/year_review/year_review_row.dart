import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_feature.dart';

/// Zeile „Dein 2026“ unter „Wochenrückschau“. Unter fünf Trainingstagen im
/// Vorjahr oder bei einem Lesefehler fehlt sie.
class YearReviewStatisticsRow extends StatefulWidget {
  const YearReviewStatisticsRow({
    required this.feature,
    required this.onClosed,
    this.revision = 0,
    super.key,
  });

  final YearReviewFeature feature;

  /// Nach dem Schließen des Rückblicks; eine Korrektur ändert auch die
  /// übrigen Kennzahlen.
  final Future<void> Function() onClosed;

  /// Ein neuer Wert lädt neu, wenn sich Trainings anderswo geändert haben
  /// können.
  final int revision;

  @override
  State<YearReviewStatisticsRow> createState() =>
      _YearReviewStatisticsRowState();
}

class _YearReviewStatisticsRowState extends State<YearReviewStatisticsRow> {
  /// Jahr mit genügend Trainingstagen; null blendet die Zeile aus.
  int? _year;

  /// Halten die Zeile über den Jahreswechsel aktuell.
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void didUpdateWidget(YearReviewStatisticsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) unawaited(_load());
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// Liest neu, auch nach der nächsten Mitternacht.
  void _refresh() {
    _midnight?.cancel();
    final now = widget.feature.clock();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(
      next.difference(now) + const Duration(seconds: 1),
      _refresh,
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final year = widget.feature.year;
    int days;
    try {
      days = await widget.feature.source.readTrainingDays(year);
    } on Object {
      days = 0;
    }
    if (!mounted) return;
    setState(() => _year = days >= minYearReviewDays ? year : null);
  }

  Future<void> _open() async {
    await openYearReview(context, widget.feature);
    // Eine Korrektur kann ein Training verschoben oder gelöscht haben.
    if (mounted) await Future.wait([_load(), widget.onClosed()]);
  }

  @override
  Widget build(BuildContext context) {
    final year = _year;
    if (year == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: GainerSpacing.l),
      child: GainerGroupedSection(
        children: [
          GainerListRow(
            key: const ValueKey('statistics-year-review'),
            title: 'Dein $year',
            subtitle: 'Jahresrückblick ansehen',
            leadingIcon: CupertinoIcons.sparkles,
            showChevron: true,
            onTap: _open,
          ),
        ],
      ),
    );
  }
}
