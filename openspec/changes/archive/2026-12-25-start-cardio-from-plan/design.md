## Context

Issue #1186 enthält Ist-Stand, bestätigten Entwurf und Entscheidungen. Cardio-Blöcke gibt es seit #806, Vorlagen im Sync seit #837.

## Goals / Non-Goals

**Goals:** ein Weg für Cardio, eindeutige Zuordnung, verlässlicher Hinweis, keine Doppelzählung, ältere Apps verlieren nichts.
**Non-Goals:** siehe Proposal.

## Decisions

1. **Ziel als jsonb am Block** (`type` none, zone, bpm, template). Die Vorlage ist ein Verweis, damit ihre Änderungen gelten; eine Kopie der Phasen würde veralten.
2. **Schwache Verweise ohne Fremdschlüssel** für `planCardioBlockId`, `cardioBlockId` und `completedPlanId`. Löschen und Sync-Reihenfolge blockieren so keine Einheit; aufgelöst wird nur innerhalb der Daten des Nutzers.
3. **Zuordnung über alle Blöcke eines Trainings**, nicht je Block: zuerst Einheiten mit Blockbezug, dann die übrigen nach Start und ID. Fixture `cardio-block-completion.v1.json` hält App und Server gleich.
4. **Erledigter Cardio-Plan steht an der Einheit.** Die App entscheidet beim Beenden und speichert `completedPlanId`. Eine Berechnung aus dem heutigen Plan würde vergangene Tage nach einer Planänderung als verpasst zeigen. Verworfen: ein leeres Krafttraining als Träger, weil es Tagebuch und Wochenziel verfälscht.
5. **Fehlende Felder behalten den Stand** (Blöcke je ID). Ein Protokollsprung würde ein Update erzwingen, ohne etwas zu schützen.
6. **Zieldauer als geplante lokale Mitteilung** in `NativeHeartRateMonitor`, neu geplant bei Start und jeder Konfigurationsänderung, entfernt bei Pause und Ende. Der Sekundentakt allein käme ohne Gurt bei gesperrtem Display nicht an die Reihe. Die Ansage läuft weiter im Takt.
7. **Energie:** Nur die Eingabe `activeSeconds` der Schätzung ändert sich (Dauer minus Vereinigung der aktiven Cardio-Zeiten); `unit-energy-v1` bleibt. Die Uhr zählt schon je Einheit getrennt.
8. **Rückkehr:** Eine Einheit mit Blockbezug schließt die Live-Ansicht nach dem Ende, statt das Detail zu öffnen.

## Risks / Trade-offs

- [Alte Trainings mit zwei gleichen Blöcken und einer Einheit zeigen einen Block wieder offen] → vom Nutzer so entschieden; der Haken von Hand bleibt möglich.
- [Cardio wird nach dem Training gelöscht oder nachgetragen] → die Schätzung stimmt erst nach der nächsten Änderung des Trainings.
- [Mitteilungen sind nicht erlaubt] → die Live-Ansicht zeigt „erreicht“.

## Migration Plan

Additive Migration mit nullbaren Spalten; Rückweg ist das Entfernen der Spalten. Der Server wird vor der App ausgeliefert, ältere Apps laufen weiter.
