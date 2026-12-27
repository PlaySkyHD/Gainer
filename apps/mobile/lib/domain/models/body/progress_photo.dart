/// Perspektive eines Fortschrittsfotos, in der Reihenfolge der App.
enum ProgressPhotoPose {
  front('Vorne'),
  side('Seite'),
  back('Hinten');

  const ProgressPhotoPose(this.label);

  final String label;
}

/// Ein Fortschrittsfoto auf dem Gerät. Der Dateiname ist sein einziger Index:
/// `2026-12-12_front_1765537200000.jpg`. Je Tag und Perspektive gilt die Datei
/// mit dem höchsten Zeitstempel.
class ProgressPhoto {
  const ProgressPhoto({
    required this.localDate,
    required this.pose,
    required this.stamp,
    required this.directory,
  });

  /// Liest den Dateinamen von [path]; null, wenn er kein Foto benennt.
  static ProgressPhoto? tryParse(String path) {
    final slash = path.lastIndexOf('/');
    if (slash < 0) return null;
    final match = _name.firstMatch(path.substring(slash + 1));
    if (match == null) return null;
    final localDate = match[1]!;
    // In UTC: In der Zeitzone des Geräts kann ein Kalendertag fehlen. Das Foto
    // gälte dann als fremde Datei und würde beim Laden gelöscht.
    final day = DateTime.tryParse('${localDate}T00:00:00Z');
    if (day == null || !day.toIso8601String().startsWith(localDate)) {
      return null;
    }
    return ProgressPhoto(
      localDate: localDate,
      pose: ProgressPhotoPose.values.byName(match[2]!),
      stamp: int.parse(match[3]!),
      directory: path.substring(0, slash),
    );
  }

  static final _name = RegExp(
    r'^(\d{4}-\d{2}-\d{2})_(front|side|back)_(\d{1,15})\.jpg$',
  );

  final String localDate;
  final ProgressPhotoPose pose;

  /// Zeitpunkt des Speicherns in Millisekunden; ordnet nur Fassungen.
  final int stamp;
  final String directory;

  String get path => '$directory/${localDate}_${pose.name}_$stamp.jpg';

  bool isAt(String localDate, ProgressPhotoPose pose) =>
      this.localDate == localDate && this.pose == pose;

  @override
  bool operator ==(Object other) =>
      other is ProgressPhoto && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Warum ein Foto nicht gespeichert, geändert oder gelöscht wurde.
enum ProgressPhotoFailure { storageFull, deviceLocked, unreadable, other }

/// Nennt nur den Grund, nie Datei oder Pfad.
class ProgressPhotoException implements Exception {
  const ProgressPhotoException(this.failure);

  final ProgressPhotoFailure failure;

  @override
  String toString() => 'ProgressPhotoException(${failure.name})';
}
