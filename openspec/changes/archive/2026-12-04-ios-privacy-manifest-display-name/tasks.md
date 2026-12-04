# Tasks

## 1. Plists

- [x] 1.1 `Runner/Info.plist`: `CFBundleDisplayName` = „Gainer“; Test prüft Anzeigename, Bundle-Identifier und unveränderte Nachbarwerte
- [x] 1.2 `Runner/PrivacyInfo.xcprivacy`: Tracking false, leere Tracking-Domains, sieben Datentypen, Dateizeitstempel `C617.1`, UserDefaults unverändert; Test prüft alle Werte
- [x] 1.3 `WidgetExtension/PrivacyInfo.xcprivacy`: `NSPrivacyTracking` = false; Test prüft Wert und leere API-Liste

## 2. Abschluss

- [x] 2.1 `dart format`, `flutter analyze` und `flutter test test/ios` grün; `openspec validate ios-privacy-manifest-display-name --strict`; Simulator-Build und XCTest belegt über `mobile.yml` im PR
