# Design

## Kontext

Das Issue #633 legt Werte und Datentypen fest. Offen war nur, ob SQLite ein eigenes Manifest mitbringt.

## Entscheidungen

- **SQLite:** `sqlite3` 3.9.2 baut bzw. lädt die native Bibliothek über einen Dart-Build-Hook (`hook/build.dart`) als Code-Asset. Das Paket im Pub-Cache enthält keine `PrivacyInfo.xcprivacy`, auch `objective_c` 9.6.2 nicht. Deshalb trägt der Runner `NSPrivacyAccessedAPICategoryFileTimestamp` mit `C617.1` (Dateien im App-Container) ein.
- **path_provider_foundation:** Version 2.6.0 ruft Foundation per FFI auf und bringt kein Manifest mehr mit. Es nutzt nur Verzeichnispfade, keine Required-Reason-API; keine weitere Angabe nötig.
- **Test:** Ein Flutter-Test unter `apps/mobile/test/ios/` liest die drei Plists relativ zum Paketverzeichnis. Statt einer neuen `xml`-Abhängigkeit parst ein kleiner Helfer im Test das Plist-XML-Subset (`dict`, `array`, `key`, `string`, `true`, `false`). Keine neue Dependency.
- **Version:** `pubspec.yaml` bleibt `0.1.0+1`; `mobile.yml` überschreibt Marketing-Version und Build-Nummer. Ergebnis steht im PR.

## Risiken

- Apple lehnt fehlende oder falsche Kategorien erst bei der Prüfung ab; der Test sichert nur die vereinbarten Werte. Der Simulator-Build in `mobile.yml` prüft die Plist-Syntax.
