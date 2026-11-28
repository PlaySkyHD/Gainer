## ADDED Requirements

### Requirement: Übungskontext

Die App SHALL in der Übungsstatistik einen Tab „Kontext“ anbieten, der offline für die letzten 3 Monate Status und Empfehlung mit den letzten Einheiten, Haupt- und Hilfsmuskeln, je Muskel den Anteil der Übung an den Wochensätzen aller Übungen, die Einträge aktiver Pläne und die Alternativen zeigt. Ohne Einheit im Zeitraum MUST er Muskeln, Pläne und Alternativen trotzdem zeigen.

#### Scenario: Kontext einer stagnierenden Übung
- **GIVEN** Latzug (Latissimus; Bizeps) steht im aktiven Plan „Zug“ an erster Stelle mit 1 Aufwärm- und 3 Arbeitssätzen und ist in den letzten 3 Monaten die einzige Übung für Latissimus
- **WHEN** der Nutzer den Tab „Kontext“ von Latzug öffnet
- **THEN** zeigt die App „Stagniert“, die letzten Einheiten, Latissimus mit 100 % Anteil, den Plan „Zug“ mit „Übung 1 von 1 · 1 Aufwärmsatz“ und Klimmzug als Alternative

#### Scenario: Alternative öffnen
- **WHEN** der Nutzer im Kontext auf eine Alternative tippt
- **THEN** öffnet die App den Kontext dieser Übung, auch wenn sie im Zeitraum nicht trainiert wurde

### Requirement: Alternativen nach Muskelüberschneidung

App und Server SHALL Alternativen aus Basiskatalog und eigenen Übungen deterministisch ranken: Kandidaten teilen mindestens einen Hauptmuskel als Hauptmuskel, die Übung selbst und archivierte fallen weg. Punkte: 4 je gemeinsamem Hauptmuskel, 2 je gekreuztem Haupt- und Hilfsmuskel, 1 je gemeinsamem Hilfsmuskel; bei Gleichstand weniger fremde Hauptmuskeln, dann Name, dann ID. Das Gerät MUST vermerkt sein und DARF NICHT zählen. „Reiz wechseln“ SHALL die ersten drei nennen.

#### Scenario: Gleichstand nach Namen
- **GIVEN** Bankdrücken (Brust; Trizeps, vordere Schulter), Dips (Trizeps, Brust; vordere Schulter) und Schrägbankdrücken KH (Brust, vordere Schulter; Trizeps)
- **WHEN** die Alternativen von Bankdrücken berechnet werden
- **THEN** stehen Dips und Schrägbankdrücken KH mit je 7 Punkten vorn, Dips zuerst

#### Scenario: Reiz wechseln mit Alternativen
- **GIVEN** Latzug stagniert seit fünf Einheiten und Rudern, Einarmiges Rudern, Klimmzug und Pullover haben Latissimus als Hauptmuskel
- **WHEN** die Trainingsanalyse „Reiz wechseln“ empfiehlt
- **THEN** nennt die Empfehlung Rudern (6 Punkte), Einarmiges Rudern und Klimmzug (je 5 Punkte), aber nicht Pullover

### Requirement: Ursachen bei Stagnation und Rückschritt

Die Trainingsanalyse SHALL für stagnierende und sinkende Übungen Gründe nennen: je Muskel der Übung eine Änderung der gewichteten Wochensätze aller Übungen um mindestens 20 % zwischen erster und zweiter Zeitraumhälfte (Teilung bei Tage / 2 abgerundet, Rundung auf 2 Stellen vor dem Vergleich), ermüdete Übungen mit gleichem Hauptmuskel und die Gesamtermüdung. Die App MUST sie unter „Mögliche Ursachen“ zeigen.

#### Scenario: Latissimus-Sätze sinken
- **GIVEN** im Zeitraum von 24 Tagen fallen 19 Latissimus-Sätze in die ersten 12 und 8 in die zweiten 12 Tage, und Latzug stagniert
- **WHEN** die Trainingsanalyse rechnet
- **THEN** nennt sie für Latzug „Latissimus“ mit −57,89 % und 11,08 → 4,67 Sätzen je Woche

#### Scenario: Keine Gründe beim Fortschritt
- **GIVEN** eine Übung mit Status `Progressing`
- **WHEN** die Trainingsanalyse rechnet
- **THEN** hat die Übung keine Gründe

## MODIFIED Requirements

### Requirement: Gleiche Kennzahlen in App und Server

Rechnet die App eine Kennzahl selbst, MUST der Server sie für den MCP-Server gleich rechnen: Verlauf, Trainingstage, Muskelvolumen, Cardio-Kennzahlen, Ernährungsdurchschnitt, Rhythmus-Vorschau mit Tagesart, Trainingsanalyse mit Gründen, Übungskontext und Alternativen. Je Berechnung SHALL eine Fixture unter `contracts/fixtures/` Eingaben und Ergebnisse festhalten, die App- und Server-Tests prüfen. Nur Werte aus Einstellungen, die allein auf dem Telefon liegen, DÜRFEN fehlen.

#### Scenario: Fixture des Verlaufs
- **GIVEN** die Fixture `training-trends.json` mit Wochen über das Ende der Sommerzeit und Aufwärmsätzen
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Abschnitte, Summen und Durchschnitte

#### Scenario: Automatische Tagesart
- **GIVEN** ein erfasster Ernährungstag ohne festgelegte Tagesart unter einem Ziel mit Ruhetag-Ziel
- **WHEN** der Server den Ernährungsdurchschnitt rechnet
- **THEN** leitet der Server die Tagesart wie die App aus beendeten Trainings und der Rhythmus-Vorschau ab und nutzt am Ruhetag das Ruhetag-Ziel

#### Scenario: Fixture der Rhythmus-Vorschau
- **GIVEN** die Fixture `training-schedule.json` mit Zyklus und festen Tagen, Verschiebungen, Überspringen, archivierten Plänen und Trainings rund um Mitternacht und die Zeitumstellung
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide je Tag dieselbe Tagesart, dieselben Trainings mit Status und dieselbe automatische Tagesart sowie dasselbe nächste offene Training

#### Scenario: Fixture der Trainingsanalyse
- **GIVEN** die Fixture `training-analysis.json` mit Fortschritt, Stagnation, Rückschritt mit Ermüdung, Körpergewichtsübungen, Aufwärmsätzen und einem Fall mit jeder Art von Grund und Alternativen
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Einheiten, Trends, Status, Signale, Empfehlungen mit identischem Begründungstext und Alternativen, dieselben Gründe und denselben Gesamtteil

#### Scenario: Fixtures von Kontext und Alternativen
- **GIVEN** die Fixtures `exercise-context.json` und `exercise-alternatives.json`
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Planeinträge, letzten Einheiten, Muskelanteile und dieselbe Rangfolge mit Punkten und Muskeln
