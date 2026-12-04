# Proposal

## Why

Externe TestFlight-Tester (#628) sehen auf dem Home-Bildschirm „Gainer Mobile“. Apple prüft bei der Beta-Prüfung außerdem das Privacy Manifest; im Runner fehlen Tracking-Angabe und gesammelte Datentypen, im Widget die Tracking-Angabe. Die nativ gebaute SQLite des Pakets `sqlite3` nutzt Dateizeitstempel-APIs (`stat`/`fstat`) und bringt kein eigenes Manifest mit.

## What Changes

- `CFBundleDisplayName` des Runners wird „Gainer“. Bundle-Identifier, `CFBundleName` und alle übrigen Plist-Werte bleiben.
- Runner-`PrivacyInfo.xcprivacy`: `NSPrivacyTracking` = false, leere `NSPrivacyTrackingDomains`, sieben `NSPrivacyCollectedDataTypes` (E-Mail, Nutzer-ID, Gesundheit, Fitness, Fotos, sonstige Nutzerinhalte, sonstige Datentypen), jeweils verknüpft, ohne Tracking, Zweck App-Funktion. Zusätzlich `NSPrivacyAccessedAPICategoryFileTimestamp` mit Grund `C617.1` für SQLite. Die UserDefaults-Gründe bleiben.
- Widget-`PrivacyInfo.xcprivacy`: `NSPrivacyTracking` = false, sonst unverändert.
- Ein Flutter-Test liest Info.plist und beide Manifeste und prüft diese Werte.

Non-Goals: keine Audio-, Diagnose-, Crash- oder Standortdaten deklarieren (Diktat nur auf dem Gerät, keine Diagnose-SDKs, kein Standort). Keine Änderung an Widget-Namen, `pubspec.yaml`-Version oder Release-Workflows. Die Version wird nur geprüft und im PR berichtet.

Security: Keine Codepfade, Datenflüsse oder Berechtigungen ändern sich; das Manifest beschreibt bestehende Datenerhebung gegenüber Apple. Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ios-app`: neue Anforderung „Privacy Manifest und Anzeigename“.

## Impact

- `apps/mobile/ios/Runner/Info.plist`, `apps/mobile/ios/Runner/PrivacyInfo.xcprivacy`, `apps/mobile/ios/WidgetExtension/PrivacyInfo.xcprivacy`
- neuer Test `apps/mobile/test/ios/privacy_manifest_test.dart`
- Keine API-, Datenmodell- oder Backend-Änderung. Gehört zur privaten Kernjourney (Verteilung über TestFlight).
