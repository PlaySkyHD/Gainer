import 'package:flutter/cupertino.dart';

import '../../../core/components/components.dart';
import 'body_measurement_format.dart';
import 'body_measurements_screen.dart';
import 'body_measurements_view_model.dart';

/// Gruppe „Fortschritt“ im Check-in-Tab: Einstieg in Werte, die die Waage
/// nicht zeigt.
class BodyProgressSection extends StatelessWidget {
  const BodyProgressSection({
    required this.measurements,
    required this.clock,
    super.key,
  });

  final BodyMeasurementsViewModel measurements;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: measurements,
    builder: (context, _) => GainerGroupedSection(
      header: 'Fortschritt',
      children: [
        GainerListRow(
          key: const ValueKey('body-open-measurements'),
          title: bodyMeasurementsTitle,
          subtitle: _latest(),
          showChevron: true,
          onTap: () => openBodyMeasurements(
            context,
            measurements: measurements,
            clock: clock,
          ),
        ),
      ],
    ),
  );

  /// Erstes vorhandenes Maß und der Tag, an dem es zuletzt gemessen wurde.
  String _latest() {
    final series = measurements.series().firstOrNull;
    if (series == null) return 'Taille, Hüfte, Brust, Arme und Beine';
    final date = formatMeasureDate(series.latest.localDate, clock());
    return '${series.measure.label} '
        '${formatCentimeters(series.latest.centimeters)} · zuletzt $date';
  }
}
