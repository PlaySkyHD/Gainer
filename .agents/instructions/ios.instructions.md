---
description: 'Swift-Code, Xcode-Projekt und Pigeon-Schnittstellen der iOS-App.'
applyTo: 'apps/mobile/ios/**,apps/mobile/pigeons/**'
paths:
  - "apps/mobile/ios/**"
  - "apps/mobile/pigeons/**"
---

# iOS und nativer Code

## Prüfen

- Swift unter Linux baut den iOS-Code nicht, weil UIKit, HealthKit und ActivityKit fehlen. Die Syntax prüft `swiftc -parse <datei>.swift`.
- Foundation-only-Dateien aus `ios/Shared/` und ihre Tests, die nur `XCTest` und `@testable import Runner` importieren, typprüft und testet `scripts/check_shared_swift.sh` (Docker, `swift:6.1`). Neue Dateien dieser Art in die Listen im Skript aufnehmen; vergessene meldet es mit Exit 2. Reviewer nutzen dasselbe Skript statt eines eigenen Pakets.
- Typen und Build des übrigen Codes (UIKit, HealthKit, WatchKit, Pigeon-Typen) belegt erst die CI. Jede Swift-Änderung deshalb zeilenweise reviewen.
- Compilerverhalten nur mit Beleg als Regel festhalten: ein roter CI-Lauf oder gleichartiger Code, der auf `main` baut. Vorher nach Gegenbeispielen suchen.
- Neue Swift-Dateien in `Runner.xcodeproj/project.pbxproj` eintragen (PBXBuildFile, PBXFileReference, Gruppe, Sources-Phase); das Projekt synchronisiert Ordner nicht. `python3 scripts/check_ios_sources.py` prüft das, auch in der CI.
- Nach Änderungen an `pigeons/*.dart` neu generieren und die generierte Dart-Datei formatieren. Die CI vergleicht die Ausgaben mit dem Repo-Stand.

## Swift

- Ein `@MainActor`-Initialisierer als Standardargument (`init(x: Foo = Foo())`) kompiliert nicht. Optional übergeben und im Initialisierer erzeugen: `self.x = x ?? Foo()`.
- Eine leere `func` braucht im Rumpf einen Kommentar, warum sie leer ist (Sonar `swift:S1186`). `python3 scripts/check_ios_sources.py` prüft das, auch in der CI.

## HealthKit und Live Activities

- HealthKit lehnt Zeiträume ab, die in der Zukunft enden. „Bis heute“ endet jetzt, nicht um Mitternacht.
- Kommt in einem Aufruf zu bisher gelesenen HealthKit-Typen ein neuer hinzu, ist er bei Bestandsnutzern noch nicht angefragt, obwohl der Merker „schon gefragt“ gesetzt ist. `errorAuthorizationNotDetermined` und `errorNoData` dann je Typ als „keine Proben“ behandeln, damit die übrigen Typen lesbar bleiben; andere Fehler weiter melden. Vorbild: `NativeHealthActivity.meansNoSamples`.
- Live Activities können in den iOS-Einstellungen aus sein. Nie für die ganze Sitzung aufgeben: bei Rückkehr in die App erneut prüfen und einen Hinweis mit Weg in die Einstellungen zeigen.
