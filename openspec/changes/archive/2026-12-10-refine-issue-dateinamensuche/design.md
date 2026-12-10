## Context

Siehe proposal.md, Abschnitt Why. Auf `origin/main` (27e43040) nennt `refine-issue/SKILL.md` Z. 24 nur die Ermittlung von Produzenten, Aufrufern, Verträgen und Tests, `refinement/SKILL.md` Z. 14 „verwandte Issues“ nur allgemein über openspec-explore, und `refinement-readiness.md` Punkt 6 gilt nur für ein Paket. Gegenproben am 2026-12-10:

- `gh search issues --repo PlaySkyHD/Gainer "watch_session_coordinator.dart"` findet neben #849 selbst #821, #832, #816, #815 und #789; #816, #815 und #789 sind inzwischen geschlossen.
- `"refinement-readiness.md" --state open` findet neben #849 selbst #838, #840, #846, #848, #826 und #839, also die Issues, die nach #849 dieselbe Datei ändern, sowie #799.
- `"refine-issue/SKILL.md" --state open` findet neben #849 selbst #818, #819 und #830; der bloße Name `SKILL.md` träfe fast jedes Skill-Issue.

## Goals / Non-Goals

Goals: Ein einzeln refinetes Issue nennt offene Issues, die dieselben Dateien oder Spec-Anforderungen ändern, schon in der ersten Veröffentlichung als Voraussetzung oder empfohlene Reihenfolge.

Non-Goals: keine Änderung der Paketprüfung, keine Suche im Delivery-Preflight, kein Skript.

## Decisions

- **Ort: `refine-issue`, direkt nach dem ersten Satz von Z. 24.** Dort steht die Ermittlung der betroffenen Stellen; die Dateien des Designs sind ihr Ergebnis. `refinement-readiness.md` bleibt unberührt, weil sechs Folge-Issues des Batches sie ändern.
- **Nur im schreibenden Refinement.** Abweichend vom Wortlaut des Issues steht „Im schreibenden Refinement“ am Satzanfang. Ein Treffer führt zu einer nativen Beziehung, und nach Z. 16 verändert die reine Readiness-Prüfung nichts.
- **Pfad bei mehrdeutigen Namen.** Ebenfalls eine Ergänzung zum Issue: `SKILL.md` oder `spec.md` allein liefern zu viele Treffer, der Pfad ab dem Elternordner trifft gezielt (Gegenprobe oben).
- **Befehl statt `search-issue`.** `search-issue` sucht Duplikate mit mehreren Varianten und liefert Bodies. Hier genügt je Datei eine Suche; ein Befehl ist keine Skill-Kante, `direct_skills` bleibt gleich.
- **Ergebnis festhalten, auch ohne Treffer.** Ergänzung aus dem Review: Wie bei der Spec-Suche im selben Absatz stehen gesuchte Dateien und Ergebnis unter Abhängigkeiten. Ein Suchfehler, etwa HTTP 403 oder 429 im geteilten Kontingent, ist kein leeres Ergebnis. So sind übersprungene oder gescheiterte Suchen im veröffentlichten Issue erkennbar.
- **Höchstens fünf, nacheinander.** Begrenzt die Last auf das mit parallelen Läufen geteilte Search-Kontingent.
- **Eigene Testdatei.** `test_refinement_readiness.py` ändern voraussichtlich die Folge-PRs; ein eigener Test hält die Konflikte klein.

## Risks / Trade-offs

- [Der Dateiname steht nicht im Text eines betroffenen Issues] → Die Suche findet es dann nicht; die übrige Prüfung von Aufrufern, Verträgen und Specs bleibt. Die Regel ist eine gezielte Ergänzung, keine Vollständigkeitsgarantie.
- [Treffer, die die Datei nur erwähnen] → Die Einordnung verlangt, dass der Treffer die Datei oder Spec-Anforderung ändert; reine Erwähnungen fallen weg.
