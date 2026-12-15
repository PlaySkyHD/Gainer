# Design

## Context

`code-review/SKILL.md`, Abschnitt „Zusätzliches Codex-Review“: Punkt **Nichtverfügbarkeit** wertet jeden gescheiterten Task sofort als nicht verfügbar; Punkt **Brief** verlangt eine bei Retries stabile `clientRequestId`. Codex meldet ein Nutzungslimit in der Form „…usage limit… try again at H:MM AM|PM“: Stunde und Minute im 12-Stunden-Format in Ortszeit, ohne Datum und ohne Sekunden. Ob dieselbe `clientRequestId` nach `failed` einen neuen Task startet, ist nicht belegt.

## Goals / Non-Goals

**Goals:**
- Ein Nutzungslimit mit naher Reset-Uhrzeit führt zu genau einer, richtig getimten Wiederholung.
- Ergebnis nach der Wiederholung ist ein Review oder ein Beleg der Nichtverfügbarkeit; `merge-gate.md` bleibt gültig.

**Non-Goals:**
- Andere Fehlerarten, Claude-Review-Wiederholung, Helfer `review_brief.py`.

## Decisions

- **Genau eine Wiederholung**, Obergrenze 30 Minuten nach Abschluss des Claude-Reviews wie die bestehende Abbruchgrenze im selben Punkt. Verworfen: beliebig viele Wiederholungen (kein Ende).
- **Start ab der Minute nach der Uhrzeit, geprüft mit `date`**: Die Meldung ist minutengenau; ein Start in derselben Minute scheiterte (PR #1086). Verworfen: feste Wartezeit ohne Uhrzeitprüfung.
- **Neue ID `…-retry1`**: Das Verhalten einer erneut gesendeten ID nach `failed` ist unbelegt. Verworfen: dieselbe ID erneut senden.
- **Uhrzeit ohne Datum, die schon vorbei ist, gilt für den Folgetag** und liegt damit über der Grenze.
- Die vollständige Bedingung steht nur im Punkt Nichtverfügbarkeit; Punkt Brief verweist darauf. Die Triage wartet ohnehin auf beide Reviews, daher kein neuer Warteweg.

## Risks / Trade-offs

- Ändert Codex die Form der Meldung, greift die Regel nicht und es bleibt beim bisherigen Verhalten (nicht verfügbar mit Grund).
- Die Wartezeit von höchstens 30 Minuten verlängert eine Runde; das entspricht der bestehenden Grenze.
