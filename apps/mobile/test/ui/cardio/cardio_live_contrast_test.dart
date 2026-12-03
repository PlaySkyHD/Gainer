import 'package:flutter_test/flutter_test.dart';

import '../core/theme/color_math.dart';
import '../core/theme/palette_cases.dart';

/// Kontraste des Puls-Panels im Cardio-Live über die Rollen aller Welten
/// (Council R4 N3/S6). Die Live-Ansicht ist ein Vollbild auf der
/// Seitenpalette; geprüft werden deshalb `dark`, `light`, `darkHC` und
/// `lightHC` jeder Welt.
///
/// - Außerhalb der Zone steht die Pulszahl in `warning` (Text, 4,5:1) auf
///   dem Panel und, wo der Glow zeichnet, auf seinem Hellpunkt.
/// - Die 2-pt-Kante in `warning` grenzt das Panel gegen die Seite und das
///   Panel ab (Grafik, 3:1).
/// - Die Statuswörter bleiben lesbar, auch auf dem Glow-Hellpunkt.
/// - Das Zielband in `signal` hebt sich von der Spur ab, hell und HC über
///   die Tintenkontur `signalEdge`.
void main() {
  for (final (world, palette) in allPaletteCases()) {
    if (!palette.isPage) continue;
    final c = palette.colors;
    final name = '${world.id} $palette';
    final body = palette.highContrast ? 7.0 : 4.5;
    final backdrops = [
      ('surface', c.surface),
      if (palette.style.glow)
        ('glow', blend8(c.signal, c.surface, palette.style.glowOpacity)),
    ];

    test('$name: Warnzahl, Warnkante, Status und Band', () {
      for (final (where, backdrop) in backdrops) {
        expect(
          contrast(c.warning, backdrop),
          greaterThanOrEqualTo(4.5),
          reason: 'warning@$where',
        );
        // „Im Zielbereich“, „Zu hoch“, „Zu niedrig“ (R5 C.6 Regel 2).
        expect(
          contrast(c.primaryText, backdrop),
          greaterThanOrEqualTo(7),
          reason: 'primaryText@$where',
        );
        expect(
          contrast(c.info, backdrop),
          greaterThanOrEqualTo(body),
          reason: 'info@$where',
        );
        expect(
          contrast(c.destructive, backdrop),
          greaterThanOrEqualTo(4.5),
          reason: 'destructive@$where',
        );
      }
      expect(
        contrast(c.warning, c.background),
        greaterThanOrEqualTo(3),
        reason: 'Warnkante gegen die Seite',
      );
      expect(
        contrast(c.warning, c.surface),
        greaterThanOrEqualTo(3),
        reason: 'Warnkante gegen das Panel',
      );
      final band = c.signalEdge == c.signal
          ? contrast(c.signal, c.track)
          : contrast(c.signalEdge, c.track);
      expect(band, greaterThanOrEqualTo(3), reason: 'Band gegen die Spur');
    });
  }
}
