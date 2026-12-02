import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Schriftfamilien der App: Geist und Geist Mono v1.9.2 (SIL Open Font
/// License 1.1), gebündelt unter `assets/fonts/geist/` (Spec 4.1).
/// Systemoberflächen (Tastatur, Alerts, Share-Sheet) bleiben SF Pro.
abstract final class GainerFonts {
  /// Text, Titel, Tasten.
  static const sans = 'Geist';

  /// Anzeigen, Timer, Satzwerte, Kennungen und Skalenbeschriftungen.
  static const mono = 'GeistMono';
}

/// Lizenztext der Geist-Schriften im Bundle.
const geistLicenseAsset = 'assets/fonts/geist/OFL.txt';

/// Trägt die OFL der Geist-Schriften in die `LicenseRegistry` ein; einmal in
/// `main` vor `runApp`. Sichtbar macht sie die Seite „Lizenzen“.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(geistLicenseAsset);
    yield LicenseEntryWithLineBreaks(const ['Geist', 'Geist Mono'], text);
  });
}
