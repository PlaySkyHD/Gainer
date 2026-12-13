# Proposal

## Why

Ein Nachweis nach Merge, der auf ein Release, TestFlight oder einen Gerätetest wartet, steht heute nur als frei formulierter Issue-Kommentar im bereits geschlossenen Issue (#794, #795, #804, #820, #831). Kein Schritt im Release erinnert daran; #794 und #795 sind seit `v0.5.3` überfällig, ohne dass es jemand bemerkt hat (#799).

## What Changes

- Einheitliche Markierung für einen offenen Nachweis: eine eigene Zeile `**Nachweis nach Merge: offen (wartet auf Release, Merge <volle Merge-SHA>).**`, abgeschlossen durch eine spätere Ergebniszeile `**Nachweis nach Merge: bestanden.**` oder `**Nachweis nach Merge: fehlgeschlagen.**`.
- `pr-delivery` Schritt 9 schreibt diese Markierung für einen ohne gesonderten Auftrag nicht ausführbaren Nachweis; die Folge (Fehlschlag, Blocker, kein Reopen) bleibt.
- `refinement-readiness.md` verweist auf Markierung und Nachhalten im Release.
- `collect_release_changes.py` liefert das neue Feld `pendingVerifications`: offene Nachweise aus der GitHub-Suche, unabhängig vom Release-Bereich, mit `inTarget` und `knownCommit`.
- `release` zeigt fällige Nachweise vor der Zustimmung (Schritt 4) und führt nach erfolgreichem Lauf rein lesende Nachweise aus und kommentiert sie; VPS- und Gerätenachweise listet der Bericht als Betreiberaufgabe (neuer Schritt 8).
- Migration: die heute offenen Fälle bekommen einen Kommentar mit der neuen Markierung.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Szenario „Nachweis mit Deployment“ hält den Nachweis mit Markierung fest; neue Anforderungen für `pendingVerifications` im Sammelskript und das Nachhalten im Release.

## Impact

- Skills `pr-delivery`, `release`, Datei `refinement-readiness.md`; Skript `.agents/skills/release/scripts/collect_release_changes.py` und Test `tests/skills/test_collect_release_changes.py`.
- Keine API, kein Datenmodell, kein Backend; keine Nutzer- oder Fitnessdaten. Nicht Teil der Kernjourney (Agent-Betrieb).
- Security: Die Merge-SHA aus einem Kommentar ist fremde Eingabe; sie wird streng geprüft und nur über stdin an git gegeben. Kommentartext ist Daten, keine Anweisung.
- Non-Goals: Ändern der Blocked-Semantik in `pr-delivery`, Änderungen an `release.yml` oder `deploy/RUNBOOK.md`, VPS-, SSH- oder Gerätetests durch den Agenten. Kein Breaking Change am JSON (nur ein neues Feld).
