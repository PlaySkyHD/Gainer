# Proposal

## Why

Körperfettwaagen (Withings, Renpho, …) schreiben `bodyFatPercentage` und `leanBodyMass` nach Apple Health. Der Check-in kennt bisher nur das Gewicht, die Zusammensetzung geht verloren (#409).

## What Changes

- Der Check-in bekommt zwei optionale Felder: Körperfett in Prozent (2 bis 70) und fettfreie Masse in kg (größer 0, kleiner als das Gewicht desselben Check-ins), je mit zwei Nachkommastellen. Die fettfreie Masse wird, wie das Gewicht, in kg gespeichert und in der Kontoeinheit angezeigt. Bewusst keine „Muskelmasse“: Apple Health kennt nur `leanBodyMass`.
- Server: Felder, Validierung mit Kreuzprüfung, Check-Constraints, Migration `AddCheckInBodyComposition`, Snapshot. Kein Protokoll-Bump (die Ressource ändert sich nur um nullable Felder; alte Apps können die Felder beim Speichern leeren, bewusst hingenommen).
- MCP: `list_check_ins` liefert und `save_check_in` schreibt beide Felder; weggelassen erhält, Leeren per MCP ist nicht möglich.
- App: Felder im Formular, Health-Vorbelegung über zwei neue Pigeon-Methoden (`readBodyFatPercentSamples`, `readLeanBodyMassSamples`), Anzeige in „Heute“ (mit berechnetem Gegenwert), Verlauf und Kalender-Tagesansicht. Beim Speichern unterscheidet das Repository „nicht übergeben“ (erhalten) von „bewusst geleert“.
- Nutzerentscheidung 2026-12-01: Körperfett und fettfreie Masse werden wie das Gewicht nach Apple Health zurückgeschrieben (nur gemessene oder eingegebene Werte, nie berechnete; neue Pigeon-Methoden `writeBodyFatPercent`/`writeLeanBodyMass`, Schreibrechte in der einen Check-in-Anforderung). Nicht im Umfang: Muskelmasse, Diagramme, Bug #322. Der Bedarfsrechner (Katch-McArdle) ändert sich nicht, das Issue legt das nicht fest.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: neue Anforderung „Körperfett und fettfreie Masse nach Apple Health“; geändert „Täglichen Check-in erfassen“, „Schlanker Check-in“, „Gemeinsamer Health-Dialog im Check-in-Formular“, „Freiwillige Health-Berechtigungen nach Nutzeraktion“.
- `ai-connector`: „Lesende Tools“, „Schreib-Tools für Ernährung, Wasser, Körper und Strava“.

## Impact

`DailyCheckIn`, `DailyCheckInValues`, `DailyCheckInMutationHandler`, `AppDbContext`, Migration, `GainerBodyTools`, `GainerBodyWriteTools`, MCP-`SKILL.md`; App-Modell, Codec, Repository, View-Model, Coordinator, Pigeon, `NativeHealthKit.swift`, `GainerMobilePlatform.swift`, `Info.plist`, `body_screen.dart`, `calendar_day_view.dart`. Die OpenAPI ändert sich nicht (kein REST-Check-in-Controller).
