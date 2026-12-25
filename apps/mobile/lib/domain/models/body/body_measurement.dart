/// Umfang, den Gainer speichert, in der Reihenfolge der App. Die Grenzen (cm,
/// einschließlich) prüft der Server gleich (`BodyMeasurementLimits`).
enum BodyMeasure {
  waist('waistCm', 'Taille', 40, 250),
  hip('hipCm', 'Hüfte', 40, 250),
  chest('chestCm', 'Brust', 40, 250),
  upperArmLeft('upperArmLeftCm', 'Oberarm links', 10, 100),
  upperArmRight('upperArmRightCm', 'Oberarm rechts', 10, 100),
  thighLeft('thighLeftCm', 'Oberschenkel links', 20, 150),
  thighRight('thighRightCm', 'Oberschenkel rechts', 20, 150);

  const BodyMeasure(this.field, this.label, this.minimum, this.maximum);

  /// Feldname im Sync-Vertrag.
  final String field;
  final String label;
  final int minimum;
  final int maximum;

  /// In den Grenzen und mit höchstens einer Nachkommastelle.
  bool accepts(double value) =>
      value.isFinite &&
      value >= minimum &&
      value <= maximum &&
      (value * 10 - (value * 10).round()).abs() < 1e-6;

  /// Eingabe mit Komma oder Punkt; null, wenn sie nicht gültig ist. Nach der
  /// ersten Nachkommastelle zählen nur Nullen, denn der Server prüft exakt.
  double? parse(String text) {
    final input = text.trim();
    if (!RegExp(r'^\d+([.,]\d?0*)?$').hasMatch(input)) return null;
    final value = double.tryParse(input.replaceAll(',', '.'));
    return value != null && accepts(value) ? value : null;
  }
}

/// Umfänge eines lokalen Tages in cm. [values] enthält nur gemessene Maße; ein
/// fehlendes Maß ist nie 0. Ein Tag ohne Werte ist eine gelöschte Messung.
class BodyMeasurementDay {
  BodyMeasurementDay({
    required this.localDate,
    Map<BodyMeasure, double> values = const {},
  }) : values = Map.unmodifiable({
         for (final measure in BodyMeasure.values) measure: ?values[measure],
       }) {
    for (final entry in this.values.entries) {
      if (!entry.key.accepts(entry.value)) {
        throw FormatException('Invalid body measurement', entry.key.field);
      }
    }
  }

  factory BodyMeasurementDay.fromJson(Map<String, dynamic> json) =>
      BodyMeasurementDay(
        localDate: json['localDate'] as String,
        values: {
          for (final measure in BodyMeasure.values)
            measure: ?(json[measure.field] as num?)?.toDouble(),
        },
      );

  final String localDate;
  final Map<BodyMeasure, double> values;

  bool get isEmpty => values.isEmpty;

  double? operator [](BodyMeasure measure) => values[measure];

  /// Der Tag mit [changes]; null leert ein Maß.
  BodyMeasurementDay changed(Map<BodyMeasure, double?> changes) =>
      BodyMeasurementDay(
        localDate: localDate,
        values: {
          for (final measure in BodyMeasure.values)
            measure: ?(changes.containsKey(measure)
                ? changes[measure]
                : values[measure]),
        },
      );

  Map<String, Object?> toJson() => {
    'localDate': localDate,
    for (final measure in BodyMeasure.values) measure.field: values[measure],
  };

  @override
  bool operator ==(Object other) =>
      other is BodyMeasurementDay &&
      other.localDate == localDate &&
      BodyMeasure.values.every(
        (measure) => other.values[measure] == values[measure],
      );

  @override
  int get hashCode => Object.hash(
    localDate,
    Object.hashAll([for (final measure in BodyMeasure.values) values[measure]]),
  );
}

/// Ein gemessener Wert mit seinem Tag.
typedef MeasuredValue = ({String localDate, double centimeters});

/// Ein Maß über einen Zeitraum: letzter Wert gegen den davor gemessenen und
/// gegen den ersten. Gerechnet wie auf dem Server
/// (`contracts/fixtures/body-measurements.json`): Differenz in Zehntel-cm ohne
/// Rundung; mit nur einem Wert gibt es keine Veränderung.
class BodyMeasureSeries {
  const BodyMeasureSeries._(this.measure, this.values);

  /// Werte von [measure] aus [days], ältester zuerst; null ohne Wert.
  static BodyMeasureSeries? of(
    BodyMeasure measure,
    Iterable<BodyMeasurementDay> days,
  ) {
    final values = <MeasuredValue>[
      for (final day in days)
        if (day[measure] case final value?)
          (localDate: day.localDate, centimeters: value),
    ]..sort((a, b) => a.localDate.compareTo(b.localDate));
    return values.isEmpty
        ? null
        : BodyMeasureSeries._(measure, List.unmodifiable(values));
  }

  final BodyMeasure measure;

  /// Mindestens ein Wert, ältester zuerst.
  final List<MeasuredValue> values;

  MeasuredValue get first => values.first;
  MeasuredValue get latest => values.last;
  MeasuredValue? get previous =>
      values.length > 1 ? values[values.length - 2] : null;

  /// Veränderung zur vorherigen Messung in Zehntel-cm.
  int? get tenthsSincePrevious => _tenthsSince(previous);

  /// Veränderung vom ersten zum letzten Wert in Zehntel-cm.
  int? get tenthsSinceFirst => values.length > 1 ? _tenthsSince(first) : null;

  int? _tenthsSince(MeasuredValue? earlier) => earlier == null
      ? null
      : _tenths(latest.centimeters) - _tenths(earlier.centimeters);

  static int _tenths(double centimeters) => (centimeters * 10).round();
}
