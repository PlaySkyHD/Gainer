import 'package:flutter/cupertino.dart';

import '../../../data/repositories/insights/week_review_source.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../sharing/share_link_feature.dart';
import 'week_review_sheet.dart';
import 'week_review_view_model.dart';

/// Zeile „Wochenrückschau“ oben im Statistik-Segment mit dem Zeitraum der
/// Vorwoche; öffnet dasselbe Sheet wie die Karte der Übersicht. Ohne
/// abgeschlossene Woche mit Daten fehlt sie.
class WeekReviewStatisticsRow extends StatefulWidget {
  const WeekReviewStatisticsRow({
    required this.source,
    this.clock,
    this.shareLinks,
    this.revision = 0,
    super.key,
  });

  final WeekReviewSource source;

  /// Teilen-Links des Kontos für „Woche als Link teilen“ im Sheet.
  final ShareLinkFeature? shareLinks;

  /// Uhr für „heute“; Tests setzen sie.
  final DateTime Function()? clock;

  /// Ein neuer Wert lädt neu, wenn sich Trainings anderswo geändert haben
  /// können.
  final int revision;

  @override
  State<WeekReviewStatisticsRow> createState() =>
      _WeekReviewStatisticsRowState();
}

class _WeekReviewStatisticsRowState extends State<WeekReviewStatisticsRow> {
  late final WeekReviewViewModel _model = WeekReviewViewModel(
    source: widget.source,
    clock: widget.clock,
  )..load();

  @override
  void didUpdateWidget(WeekReviewStatisticsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _model.load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        if (!_model.hasWeeks) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: GainerSpacing.l),
          child: GainerGroupedSection(
            children: [
              GainerListRow(
                key: const ValueKey('statistics-week-review'),
                title: 'Wochenrückschau',
                subtitle: formatWeekRange(
                  _model.previousWeekStart,
                  today: _model.today,
                ),
                leadingIcon: CupertinoIcons.calendar,
                showChevron: true,
                onTap: () => showWeekReviewSheet(
                  context,
                  _model,
                  shareLinks: widget.shareLinks,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
