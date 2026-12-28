import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'year_review_feature.dart';

/// Zeile „Dein 2026“ unter „Wochenrückschau“. Unter fünf Trainingstagen im
/// Vorjahr oder bei einem Lesefehler fehlt sie.
class YearReviewStatisticsRow extends StatefulWidget {
  const YearReviewStatisticsRow({required this.feature, super.key});

  final YearReviewFeature feature;

  @override
  State<YearReviewStatisticsRow> createState() =>
      _YearReviewStatisticsRowState();
}

class _YearReviewStatisticsRowState extends State<YearReviewStatisticsRow> {
  /// Jahr mit genügend Trainingstagen; null blendet die Zeile aus.
  int? _year;

  @override
  void initState() {
    super.initState();
    _load();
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
    if (mounted) await _load();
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
