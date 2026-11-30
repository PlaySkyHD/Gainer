# Proposal

## Why

Ein UI-Audit des Trainingsbereichs nach den Human Interface Guidelines fand Aktionen ohne Rückmeldung: Das Satzlabel übernahm still nichts, ein vollständiger Satz wurde weder spürbar noch für VoiceOver bestätigt, „−15 s“ blieb nach Ablauf der Pause aktiv, ohne zu wirken, ein Ladefehler der Zusammenfassung ließ sich nicht verlassen, und der Übungseditor verwarf ungespeicherte Änderungen ohne Rückfrage. Eigene Tippflächen hatten keinen Druckzustand, waren teils kleiner als 44 pt, und langes Drücken war für VoiceOver nicht erreichbar.

## What Changes

- Satzerfassung: Satzlabel mit 44 pt, nur tippbar, wenn ein Vorwert ein leeres Feld füllt; ein vollständiger Satz füllt den Kreis, gibt Haptik und wird angesagt. Ein Satz mit Werten wird erst nach Rückfrage entfernt; Entfernen wird bestätigt. Fehler beim Laden oder Speichern stehen fest über der Timerleiste mit „Erneut speichern“ oder „Erneut laden“.
- Zusammenfassung: Ladefehler mit „Erneut laden“ und „Fertig“; Kennzahlen als ein VoiceOver-Element, Zahlen mit Tausenderpunkt; Erfolgs-Haptik beim Beenden.
- Pausentimer: „−15 s“ und „+15 s“ nach Ablauf deaktiviert; die Leiste zeigt „Pause vorbei“ als Text und sagt es an; Leiste und Shortcuts mit Namen und 44 pt.
- Tagebuch, Planliste, Planeinträge, Mini-Leiste und Heute-Karte über `GainerPressable`: Druckzustand, Button-Semantik, langes Drücken als VoiceOver-Aktion. Pläne lassen sich zum Archivieren wischen und per VoiceOver umordnen.
- Sheets der Übungsauswahl, des Umordnens, des Wiederholens und der Zeitwahl mit Griff und Wischen zum Schließen; Sheets mit Eingaben fragen vor dem Verwerfen.
- Planeditor und „Als Trainingsplan speichern“ bestätigen das Speichern kurz statt mit Karte oder Dialog; „Überschreiben“ ist rot. Übungsauswahl, Übungsverwaltung und Pläne bieten nach Ladefehlern „Erneut laden“.
- Übungseditor: Rückfrage beim Verlassen mit Änderungen, beschriftete Faktorfelder. Körperkarte mit Muskeln als VoiceOver-Aktionen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: geänderte Anforderung „Sätze hinzufügen, kopieren, entfernen und umordnen“, neue Anforderungen „Rückmeldung bei der Satzerfassung“, „Fehler im Trainingsscreen“, „Ladefehler der Zusammenfassung“ und „Bedienung der Trainingslisten“.
- `rest-timer`: neue Anforderung „Rückmeldung der Pausenleiste“.
- `training-plans`: neue Anforderung „Rückmeldung in Planliste und Planeditor“.
- `exercise-catalog`: neue Anforderung „Übungseditor schützt Änderungen“.

## Impact

Nur App, nur `lib/ui/features/training` und die zugehörigen Tests. Kein Server, keine Daten, keine neuen Inhalte; der MCP-Server bleibt unverändert.
