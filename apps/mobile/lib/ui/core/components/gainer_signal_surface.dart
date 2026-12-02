import 'package:flutter/widgets.dart';

/// Wofür eine Signalfläche steht (Spec 1, Grundsatz 1).
enum GainerSignalKind {
  /// Die eine Hauptaktion: gefüllte Taste, „+“ im Essen-Kopf.
  key,

  /// Laufender Fortschritt: Leitskala, Pausenbalken.
  progress,

  /// Was gerade läuft: Nummer des aktuellen Satzes, erledigte Satz-Haken,
  /// Haken-Quadrat der Bestätigung.
  running,
}

/// Markiert eine Signalfläche für den Signal-Zähltest (Spec 12.1, Punkt 4).
/// Ohne sichtbare Wirkung: gibt [child] unverändert zurück.
///
/// Skalen und Segmentbalken zeichnen im `CustomPaint`, deshalb zählt der
/// Test Markierungen statt Farben. Jede Signalfläche steckt in genau einer
/// Markierung; die Bausteine `GainerPillButton.filled`, `GainerScale` (`lead`
/// und `segmented`) und die Bestätigung setzen sie selbst.
class GainerSignalSurface extends StatelessWidget {
  const GainerSignalSurface({
    required this.kind,
    required this.child,
    this.group,
    super.key,
  });

  final GainerSignalKind kind;

  /// Flächen mit gleichem [group] zählen als eine Signalgruppe, etwa die
  /// erledigten Satz-Haken einer Übung (`'sets-<blockId>'`).
  final Object? group;

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
