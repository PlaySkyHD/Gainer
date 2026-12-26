import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../domain/models/body/body_measurement.dart';
import '../../../core/components/components.dart';
import '../../../core/german_date_time.dart';
import '../../../core/theme.dart';
import 'body_measure_history_screen.dart';
import 'body_measurement_format.dart';
import 'body_measurements_sheet.dart';
import 'body_measurements_view_model.dart';

const bodyMeasurementsTitle = 'Körpermaße';

const _addLabel = 'Maße eintragen';

Future<void> openBodyMeasurements(
  BuildContext context, {
  required BodyMeasurementsViewModel measurements,
  required DateTime Function() clock,
}) => Navigator.of(context).push<void>(
  CupertinoPageRoute<void>(
    builder: (_) =>
        BodyMeasurementsScreen(measurements: measurements, clock: clock),
  ),
);

enum _DayAction { edit, delete }

/// Letzte Werte je Maß mit der Veränderung zur vorherigen Messung, darunter
/// alle Messungen, neueste zuerst.
class BodyMeasurementsScreen extends StatefulWidget {
  const BodyMeasurementsScreen({
    required this.measurements,
    required this.clock,
    super.key,
  });

  final BodyMeasurementsViewModel measurements;
  final DateTime Function() clock;

  @override
  State<BodyMeasurementsScreen> createState() => _BodyMeasurementsScreenState();
}

class _BodyMeasurementsScreenState extends State<BodyMeasurementsScreen> {
  BodyMeasurementsViewModel get _model => widget.measurements;

  void _edit([String? localDate]) => unawaited(
    showBodyMeasurementsSheet(
      context,
      measurements: _model,
      today: widget.clock(),
      localDate: localDate,
    ),
  );

  Future<bool> _confirmDelete(String localDate) => confirmGainerDelete(
    context,
    title: 'Messung löschen?',
    message:
        'Alle Maße vom ${formatMeasureDate(localDate, widget.clock())} '
        'werden entfernt.',
  );

  Future<void> _delete(String localDate) async {
    final deleted = await _model.delete(localDate);
    if (!mounted) return;
    await showGainerConfirmation(
      context,
      deleted ? 'Messung gelöscht' : 'Löschen fehlgeschlagen',
      kind: deleted
          ? GainerConfirmationKind.success
          : GainerConfirmationKind.error,
    );
  }

  Future<void> _showActions(String localDate) async {
    final action = await showGainerActionSheet<_DayAction>(
      context: context,
      title: formatMeasureDate(localDate, widget.clock()),
      groups: const [
        [
          GainerSheetAction(
            label: 'Bearbeiten',
            icon: CupertinoIcons.pencil,
            value: _DayAction.edit,
          ),
        ],
        [
          GainerSheetAction(
            label: 'Löschen',
            icon: CupertinoIcons.trash,
            value: _DayAction.delete,
            destructive: true,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _DayAction.edit:
        _edit(localDate);
      case _DayAction.delete:
        if (await _confirmDelete(localDate)) await _delete(localDate);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => GainerScaffold(
      title: bodyMeasurementsTitle,
      trailing: [
        GainerToolbarButton(
          key: const ValueKey('measurements-add'),
          icon: CupertinoIcons.add,
          semanticLabel: _addLabel,
          onPressed: _model.days == null ? null : _edit,
        ),
      ],
      children: _content(context),
    ),
  );

  List<Widget> _content(BuildContext context) {
    final days = _model.days;
    if (days == null) {
      return [
        if (_model.loadFailed)
          GainerLoadError(
            message: 'Die Körpermaße konnten nicht geladen werden.',
            isLoading: _model.isLoading,
            onRetry: _model.load,
          )
        else
          const Center(child: CupertinoActivityIndicator()),
      ];
    }
    if (days.isEmpty) return _empty(context);
    return [
      GainerGroupedSection(
        header: 'Aktuell',
        children: [for (final series in _model.series()) _measureRow(series)],
      ),
      const SizedBox(height: GainerSpacing.l),
      GainerGroupedSection(
        header: 'Messungen',
        children: [for (final day in days.reversed) _dayRow(day)],
      ),
    ];
  }

  List<Widget> _empty(BuildContext context) => [
    Text(
      'Umfänge zeigen Veränderungen, die die Waage nicht zeigt. Gespeichert '
      'wie dein Gewicht: auf diesem iPhone und auf dem Gainer-Server.',
      style: GainerTypography.body.copyWith(
        color: GainerDesign.colorsOf(context).secondaryText,
      ),
    ),
    const SizedBox(height: GainerSpacing.m),
    GainerPillButton(
      key: const ValueKey('measurements-first'),
      label: _addLabel,
      expand: true,
      onPressed: _edit,
    ),
  ];

  Widget _measureRow(BodyMeasureSeries series) => GainerListRow(
    key: ValueKey('measure-${series.measure.name}'),
    title: series.measure.label,
    subtitle: formatSincePrevious(series, widget.clock()),
    value: formatCentimeters(series.latest.centimeters),
    showChevron: true,
    onTap: () => openBodyMeasureHistory(
      context,
      measurements: _model,
      measure: series.measure,
      clock: widget.clock,
    ),
  );

  Widget _dayRow(BodyMeasurementDay day) => GainerSwipeToDelete(
    dismissKey: ValueKey('measurement-dismiss-${day.localDate}'),
    confirm: () => _confirmDelete(day.localDate),
    onDeleted: () => unawaited(_delete(day.localDate)),
    child: GainerListRow(
      key: ValueKey('measurement-${day.localDate}'),
      title: formatGermanWeekdayDate(
        DateTime.parse(day.localDate),
        today: widget.clock(),
      ),
      subtitle: formatMeasuredDay(day),
      showChevron: true,
      onTap: () => _edit(day.localDate),
      onLongPress: () => unawaited(_showActions(day.localDate)),
    ),
  );
}
