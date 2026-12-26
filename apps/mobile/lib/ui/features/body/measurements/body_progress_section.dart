import 'package:flutter/cupertino.dart';

import '../../../core/components/components.dart';
import '../photos/progress_photo_format.dart';
import '../photos/progress_photos_screen.dart';
import '../photos/progress_photos_view_model.dart';
import 'body_measurement_format.dart';
import 'body_measurements_screen.dart';
import 'body_measurements_view_model.dart';

/// Gruppe „Fortschritt“ im Check-in-Tab: Einstieg in Werte, die die Waage
/// nicht zeigt.
class BodyProgressSection extends StatelessWidget {
  const BodyProgressSection({
    required this.measurements,
    required this.clock,
    this.photos,
    super.key,
  });

  final BodyMeasurementsViewModel measurements;
  final DateTime Function() clock;

  /// Ohne Fotoordner entfällt die Zeile.
  final ProgressPhotosViewModel? photos;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([measurements, photos]),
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
        if (photos case final photos?)
          GainerListRow(
            key: const ValueKey('body-open-photos'),
            title: progressPhotosTitle,
            subtitle: formatPhotoSummary(photos.days, clock()),
            showChevron: true,
            onTap: () =>
                openProgressPhotos(context, model: photos, clock: clock),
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
