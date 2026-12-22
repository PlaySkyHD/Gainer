# Design

## Context

`summarizeTraining` (App) und `TrainingStatistics.Summarize` (Server) rechnen nach `contracts/fixtures/training-statistics.json` gleich. Beide bauen für die Rekorde schon den Verlauf je Übung in der Reihenfolge `StartedAtUtc`, dann `WorkoutId`. `InsightQueries.WorkoutSummaryAsync` lädt diese Historie bereits.

## Goals / Non-Goals

**Goals:** ein Vergleich je Übung mit gleichem Ergebnis in App und Server; Anzeige nach dem bestätigten Entwurf aus #1149.

**Non-Goals:** neue Abfragen, Speicherung, Migration, Sync-Protokoll, neue Empfehlungsregeln.

## Decisions

- **Bezug aus dem Verlauf der Rekorde.** Der Vorwert ist der Eintrag direkt vor diesem Training. Der Verlauf enthält nur beendete, nicht gelöschte Trainings mit erfasstem Satz ohne Aufwärmsätze; damit gelten alle Regeln des Bezugs ohne zweite Suche. Verworfen: Vergleich mit dem letzten Training desselben Plans (freie Trainings und Planwechsel hätten keinen Vergleich).
- **Erst runden, dann vergleichen.** Gewicht und 1RM werden kaufmännisch auf 2 Stellen in kg gerundet, danach entstehen Änderung und Richtung (1RM, Gewicht, Wiederholungen). `roundToTwoDecimals` rechnet dafür in ganzen Hundertsteln und glättet vorher die Darstellungsfehler von `double`: 52,605 oder 1,005 liegen als `double` knapp unter der Grenze und fielen sonst anders als auf dem Server mit `decimal`.
- **Gleichstand beim besten Satz.** 297,5 kg × 4 und 289 kg × 5 haben dasselbe 1RM (337,17 kg), `double` und `decimal` trennen sie bei Gewicht × (1 + Wdh. / 30) aber in der letzten Stelle, jeweils anders. Die App vergleicht das 1RM deshalb auf 8 Nachkommastellen; der Server rechnet Gewicht × (30 + Wdh.) / 30 und trifft damit auch Rundungsgrenzen wie 48,75 kg × 7 = 60,125 kg genau. Nur exakte Gleichstände ändern sich; dort gilt jetzt die dokumentierte Regel (im Block der erste Satz, über Blöcke das höhere Gewicht). Das 1RM selbst bleibt ungerundet, weil Prozentwerte darauf aufbauen.
- **Prozentwerte gleich runden.** 1RM und Mittelwerte sind oft auch als `decimal` nicht endlich: 100 kg × 4 auf 65,11 kg × 17 sind genau −9,995 %, der Quotient liegt knapp darunter. App und Server runden Änderungen deshalb erst auf 8, dann auf 2 Stellen. Werte, die näher als 0,000000005 Prozentpunkte an einer Grenze liegen, zählen damit auf beiden Seiten als Grenzwert.
- **Nicht vergleichbar.** Fehlt das Körpergewicht in genau einem der Trainings, bleibt der Vorwert, Änderung und Richtung entfallen.
- **`bestSets` bleibt je Block**, weil andere Leser es nutzen; `comparisons`/`Comparisons` kommt hinzu. Das MCP-Tool ergänzt optionale Felder am Ende von `WorkoutBestSetResult`.
- **Anzeige rechnet mit angezeigten Gewichten.** Die Änderung ist die Differenz der beiden gezeigten Zahlen in der Kontoeinheit, damit die Rechnung auf dem Bildschirm aufgeht. Den Pfeil liefert die Richtung der Domäne.
- **Ausblick.** `TrainingAnalysis.compute` mit 3 Monaten und dem lokalen Starttag. Die Schlafdauer dieses Tages geht nicht ein (`TrainingAnalysisOptions.sleepBrake: false`), weil die Schlafbremse nur für heute gilt. Der Schalter „Vorschläge als Vorwerte“ kommt aus derselben Quelle wie im Training. Scheitern Schalter, Körperziele oder Analyse, fehlt nur der Ausblick.

## Risks / Trade-offs

- [Zwei Trainings überschneiden sich zeitlich] → Die Serverabfrage lädt wie die App alle beendeten Trainings mit diesen Übungen statt nur die bis zum Trainingsende; sonst fehlte ein früher begonnenes, später beendetes Training als Vorwert und bei den Rekorden. Die Abfrage wird bei alten Trainings etwas größer.
- [Lange Übungsnamen bei großer Schrift] → Ab Textgröße 1,5 stehen Werte unter dem Namen; Widget-Tests auf 320 pt.

## Migration Plan

Keine Migration. Ältere Clients ignorieren die neuen Felder.
