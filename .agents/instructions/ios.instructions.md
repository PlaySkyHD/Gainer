---
description: 'Swift-Code, Xcode-Projekt und Pigeon-Schnittstellen der iOS-App.'
applyTo: 'apps/mobile/ios/**,apps/mobile/pigeons/**'
paths:
  - "apps/mobile/ios/**"
  - "apps/mobile/pigeons/**"
---

# iOS und nativer Code

## Prüfen

- Swift unter Linux (`/srv/data/sdk/swiftly`) baut den iOS-Code nicht, weil UIKit, HealthKit und ActivityKit fehlen. Die Syntax prüft `swiftc -parse <datei>.swift`; Typen und Build belegt erst die CI. Jede Swift-Änderung deshalb zeilenweise reviewen.
- Compilerverhalten nur mit Beleg als Regel festhalten: ein roter CI-Lauf oder gleichartiger Code, der auf `main` baut. Vorher nach Gegenbeispielen suchen.
- Neue Swift-Dateien in `Runner.xcodeproj/project.pbxproj` eintragen (PBXBuildFile, PBXFileReference, Gruppe, Sources-Phase); das Projekt synchronisiert Ordner nicht. `python3 scripts/check_ios_sources.py` prüft das, auch in der CI.
- Nach Änderungen an `pigeons/*.dart` neu generieren und die generierte Dart-Datei formatieren. Die CI vergleicht die Ausgaben mit dem Repo-Stand.

## Swift

- Ein `@MainActor`-Initialisierer als Standardargument (`init(x: Foo = Foo())`) kompiliert nicht. Optional übergeben und im Initialisierer erzeugen: `self.x = x ?? Foo()`.

## HealthKit und Live Activities

- HealthKit lehnt Zeiträume ab, die in der Zukunft enden. „Bis heute“ endet jetzt, nicht um Mitternacht.
- Live Activities können in den iOS-Einstellungen aus sein. Nie für die ganze Sitzung aufgeben: bei Rückkehr in die App erneut prüfen und einen Hinweis mit Weg in die Einstellungen zeigen.
