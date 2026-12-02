/// Echte Schriften für Tests, die Mono-Anzeigen, Timer oder Kennungen messen
/// (Spec 4.5). Normale Widget-Tests messen mit der Testschrift, in der jedes
/// Zeichen ein Quadrat ist; Geist Mono ist schmaler (0,6 em je Zeichen),
/// Geist proportional. Überlauftests mit solchen Inhalten rufen
/// [loadGainerFonts] einmal je Testdatei in `setUpAll` auf.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

Future<void>? _loaded;

/// Lädt `Geist` und `GeistMono` mit allen gebündelten Dateien aus dem
/// `FontManifest.json` des Test-Bundles. Mehrfache Aufrufe laden einmal.
Future<void> loadGainerFonts() => _loaded ??= _load();

Future<void> _load() async {
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final name = family['family'] as String;
    if (name != GainerFonts.sans && name != GainerFonts.mono) continue;
    final loader = FontLoader(name);
    for (final font
        in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
