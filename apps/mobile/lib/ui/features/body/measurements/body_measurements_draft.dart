import '../../../../domain/models/body/body_measurement.dart';
import '../../../../domain/models/german_number_format.dart';

/// Eingaben des Formulars „Maße“ gegen den gespeicherten Stand eines Tages.
///
/// - Gelöscht wird ein gespeicherter Wert nur, wenn das Feld ihn an diesem Tag
///   gezeigt und der Nutzer es dort geleert hat.
/// - Überschrieben wird nur mit einer Eingabe, die ein anderer Wert ist;
///   „82.5“ und „82,50“ sind derselbe.
/// - Beim Tageswechsel gehen nur ausgefüllte, abweichende Eingaben mit.
class BodyMeasurementsDraft {
  BodyMeasurementsDraft(BodyMeasurementDay? day) : _day = day {
    BodyMeasure.values.forEach(_showStored);
  }

  BodyMeasurementDay? _day;
  final _texts = <BodyMeasure, String>{};

  /// Felder mit einer Eingabe, die vom Stand ihres Tages abweicht. Sie bleiben
  /// es nach einem Tageswechsel, auch wenn der neue Tag denselben Wert hat.
  final _edited = <BodyMeasure>{};

  /// Felder, deren Eingabe vom vorigen Tag stammt. Wer sie leert, nimmt nur
  /// die Eingabe zurück: Den Wert dieses Tages hat das Feld nie gezeigt.
  final _carried = <BodyMeasure>{};

  String text(BodyMeasure measure) => _texts[measure]!;

  bool get hasText => _texts.values.any((text) => text.trim().isNotEmpty);

  bool get isDirty => BodyMeasure.values.any(_isChanged);

  /// Zu speichernde Maße; null leert den Wert. Gilt nur ohne [invalid].
  Map<BodyMeasure, double?> get changes => {
    for (final measure in BodyMeasure.values.where(_isChanged))
      measure: measure.parse(text(measure)),
  };

  /// Geänderte Maße, deren Eingabe kein gültiger Wert ist.
  Set<BodyMeasure> get invalid => {
    for (final MapEntry(key: measure, :value) in changes.entries)
      if (value == null && text(measure).trim().isNotEmpty) measure,
  };

  /// Gespeicherter Wert des Tages, den eine mitgenommene Eingabe verdeckt.
  double? coveredValue(BodyMeasure measure) =>
      _carried.contains(measure) ? _stored(measure) : null;

  /// Gespeicherter Wert des Tages, den Sichern durch eine mitgenommene Eingabe
  /// ersetzt; das Feld hat ihn nicht gezeigt.
  double? replacedValue(BodyMeasure measure) =>
      _isChanged(measure) ? coveredValue(measure) : null;

  void edit(BodyMeasure measure, String text) {
    _texts[measure] = text;
    final withdrawn = text.trim().isEmpty && _carried.contains(measure);
    if (withdrawn || _isStored(measure)) {
      _edited.remove(measure);
    } else {
      _edited.add(measure);
    }
  }

  void changeDay(BodyMeasurementDay? day) {
    _day = day;
    _edited.removeWhere((measure) => text(measure).trim().isEmpty);
    BodyMeasure.values
        .where((measure) => !_edited.contains(measure))
        .forEach(_showStored);
    _carried
      ..clear()
      ..addAll(_edited);
  }

  double? _stored(BodyMeasure measure) => _day?[measure];

  void _showStored(BodyMeasure measure) {
    final value = _stored(measure);
    _texts[measure] = value == null ? '' : formatGermanNumber(value);
  }

  bool _isChanged(BodyMeasure measure) =>
      _edited.contains(measure) && !_isStored(measure);

  bool _isStored(BodyMeasure measure) {
    final stored = _stored(measure);
    return stored == null
        ? text(measure).trim().isEmpty
        : measure.parse(text(measure)) == stored;
  }
}
