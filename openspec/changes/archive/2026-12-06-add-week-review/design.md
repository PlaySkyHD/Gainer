# Design

## Context

Die Bausteine existieren in App und Server mit gemeinsamen Fixtures: Verlauf (`TrainingTrends`, `training-trends.json`), Rekorde (`TrainingStatistics`, `training-statistics.json`), Tagesziel und Tagesart (`NutritionAverages.TargetOn`, `DayTarget`, `nutrition-averages.json`), Ziel-Fortschritt (`BodyGoalProgressCalculator`, `body-goal-progress.json`) und Cardio-Analyse (`CardioAnalysis`, `cardio-analysis.json`). Die Übersicht rechnet ihre Karten offline aus der lokalen Drift-Datenbank. Wochen beginnen in Gainer montags. Das Wochenziel in Trainingstagen gibt es nur im Rhythmus „Reihenfolge“.

## Goals / Non-Goals

**Goals:**
- Eine reine Funktion je Seite (`WeekReview.Compute` in C#, `computeWeekReview` in Dart), die die vorhandenen Bausteine wiederverwendet.
- Eine Fixture `week-review.json` als Vertrag für Kennzahlen und Sätze.
- App offline aus lokalen Daten, Server nur für MCP.

**Non-Goals:**
- Kein gespeichertes Archiv, kein neuer App-Endpunkt, keine Migration, keine Sync-Änderung.
- Keine Benachrichtigung, kein KI-Text, keine laufende Woche.

## Decisions

### Rechenregeln `week-review-v1`

- **Woche**: `weekStart` (Montag) bis `weekStart + 6`; Vorwoche `weekStart − 7` bis `weekStart − 1`. Lokaler Tag eines Trainings oder einer Cardio-Einheit = Datum von `startedAtUtc` in Europe/Berlin.
- **Training**: gezählte Trainings (beendet, nicht gelöscht) der Woche. `trainingDays` = verschiedene lokale Tage, `workouts`, `sets` und `volumeKg` aus `TrainingTrends.Entries` ohne Aufwärmsätze. `volumeChangePercent` = round((V − Vv) / Vv × 100), Hälfte weg von null; null bei Vv = 0. `weeklyGoal` = Wochenziel des aktuellen Rhythmus (null ohne). Bereich null ohne Training in der Woche.
- **Rekorde**: je Übung, die in der Woche trainiert wurde, der Rekordverlauf aller gezählten Trainings (`TrainingStatistics.History(...).Records()`); je Art die Ereignisse aus Trainings der Woche, die nicht das erste Ereignis des Verlaufs sind; davon der höchste Wert. Sortiert nach Übungsname (ordinal), dann Art (maxWeight, estimatedOneRepMax, volume, maxRepetitions).
- **Ernährung**: erfasster Tag = Tag mit Summen. kcal-Ziel wie `NutritionAverages.TargetOn`; Protein-Ziel aus derselben Version und Tagesart (Ruhetag-Protein, wenn die Version ein Ruhetag-Ziel hat und der Tag als Ruhetag gilt). Getroffen: |kcal − Ziel| ≤ 0,1 × Ziel; Protein ≥ 0,9 × Ziel (Protein fehlt → nicht getroffen). Die App vergleicht wie bisher mit Toleranz 1e-9 gegen Gleitkommafehler, der Server exakt mit `decimal`. `averageKilocalories` und `averageProteinGrams` über erfasste Tage mit Wert, ganzzahlig. Bereich null ohne erfassten Tag.
- **Gewicht**: Check-ins mit Gewicht > 0, je Tag der höchste Wert. `averageWeightKg` = Mittel der Woche, `changeKg` = Mittel Woche − Mittel Vorwoche (null, wenn eine fehlt), `weighInDays`. Ziel: das am Sonntag aktive Körperziel (Start ≤ Sonntag, nicht vor oder am Sonntag beendet), `BodyGoalProgressCalculator.Evaluate(goal, weights, sunday)`. Bereich null ohne Gewicht in der Woche.
- **Cardio**: nicht gelöschte Einheiten der Woche, `sessions`, `totalMinutes` = (Sekunden + 30) / 60 ganzzahlig, `targetMinutes` ebenso aus der Summe von `CardioAnalysis.TimeInZone`.
- **Schritte**: je Tag der höhere Wert aus Tagesaktivität und Check-in-Schritten (0 ist ein Wert), `averageSteps` gerundet, `days`.
- **Wasser**: je Tag die gespeicherte Menge (0 ist ein Wert), `averageMilliliters` gerundet, `days`.
- **Rundung**: ganzzahlige Durchschnitte kaufmännisch (Hälfte weg von null). Gewicht wird erst für die Anzeige in die Kontoeinheit umgerechnet (Einheit kg oder lbs, 1 kg = 2,2046226218 lbs) und auf 0,1 gerundet.

### Sätze

Die Texte stehen in `WeekReviewText` (C#) und `weekReviewSummary` (Dart):

1. Training: `{n} von {Ziel} Trainingstagen` (Ziel 1: `Trainingstag`) bzw. `{n} Trainingstage` (n = 1: `1 Trainingstag`), dann `, Volumen +x %`, `, Volumen −x %` oder `, Volumen wie Vorwoche` (0 %), dann `, 1 neuer Rekord` bzw. `, {k} neue Rekorde`. Ende `.`.
2. Ernährung: mit Kalorienziel-Tagen `Kalorienziel an {x} von {y} Tagen`, sonst `{n} von 7 Tagen erfasst`; mit Proteinziel-Tagen `, Protein an {x} von {y}`. Ende `.`.
3. Gewicht: mit Änderung `Gewicht {+0,3 kg|−0,3 kg|unverändert} zur Vorwoche` (gerundet in Kontoeinheit, 0 = unverändert), mit Ziel `, {Statuswort}`; ohne Änderung, aber mit Ziel `Körperziel: {Statuswort}.`; sonst kein Satz. Statuswörter wie die Ziel-Anzeige: `auf Kurs` (Halten: `stabil`), `zu langsam` (ohne Zieldatum `kaum Bewegung`), `falsche Richtung` (Halten: `entfernt sich`), `Ziel erreicht`, `zu wenig Messungen`.

Minuszeichen ist U+2212, Zahlen deutsch formatiert.

### App

- `computeWeekReview` in `apps/mobile/lib/domain/models/insights/week_review.dart`, Eingaben aus den lokalen Repositories; ein View-Model lädt sie beim Anzeigen neu (wie „Offline und Aktualität“).
- Erste Woche mit Daten = Montag des frühesten Tages mit Training, Ernährungseintrag, Gewicht, Cardio, Schritten oder Wasser.
- Merker „zuletzt gesehene Woche“ als Datum in den reinen Telefon-Einstellungen, wie diese je Konto auf dem Gerät getrennt und nicht synchronisiert; er bleibt wie die übrigen lokalen Daten des Kontos beim Abmelden erhalten (lokale Profile bleiben bestehen) und ist für ein anderes Konto unsichtbar.
- Karte ohne Satz (nur Cardio, Schritte oder Wasser): Die Karte zeigt „Cardio, Schritte und Wasser ansehen“ statt einer leeren Zeile.

- Öffnen des Sheets aus der Statistik setzt den Merker ebenfalls; die Karte erscheint in dieser Woche dann nicht mehr.
- Die Statistikzeile erscheint, sobald die erste Woche mit Daten die Vorwoche oder früher ist.
- Eine Woche ohne Daten zeigt im Sheet nur „Keine Einträge in dieser Woche“, ohne die sechs Abschnitte.
- Der Zeitraum nennt das Jahr nur, wenn die Woche in einem anderen Jahr endet als heute.
- Das Sheet hat eine feste Höhe von 90 %, damit es beim Blättern nicht springt; der Inhalt scrollt.

### Server

- Neue Core-Abfrage liest für den angemeldeten Nutzer Trainings bis Sonntag, Ernährungstage und Ziele, Check-ins, Körperziele, Cardio, Tagesaktivität, Wasser, Rhythmus und Gewichtseinheit; `WeekReview.Compute` rechnet. Die automatische Tagesart folgt wie beim Ernährungsdurchschnitt dem Rhythmus.
- `get_week_review` prüft Montag und Abschluss der Woche (`weekStart + 7 ≤ heute`) und rundet Ausgaben auf 2 Nachkommastellen.

Verworfen: serverseitige Berechnung mit App-Cache (bricht Offline), gespeicherte Wochenberichte (Sync- und Migrationsaufwand ohne Nutzen).

## Risks / Trade-offs

- [Gleitkomma in Dart an Grenzen] → Fixture enthält genau ±10 % und 90 %/89,9 %; Dart vergleicht mit Toleranz wie der Ernährungsdurchschnitt.
- [Wochenziel ist das aktuelle, nicht das damalige] → Der Rhythmus hat keine Historie; für frühere Wochen gilt das heutige Ziel.
- [Rekordberechnung über die ganze Historie] → nur für die Übungen der Woche, wie die Trainingszusammenfassung.
