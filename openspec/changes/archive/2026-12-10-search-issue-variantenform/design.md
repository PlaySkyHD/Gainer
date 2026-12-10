## Context

Siehe proposal.md, Abschnitt Why. `search_issue.py` (`build_query`) hängt jede Variante unverändert an `repo:<owner/repo> is:issue` an. GitHubs Issue-Suche verknüpft die Wörter einer Variante mit UND, mehrere Varianten bündelt das Skript bereits einzeln mit Deduplizierung.

## Goals / Non-Goals

Goals: Der Skill-Text führt zu Varianten, die verwandte Issues finden, und verhindert ein vorschnelles „kein Duplikat“ nach einer Mehrwort-Variante ohne Treffer.

Non-Goals: kein Eingriff in das Skript und keine neue Regel in `create-idea` oder `retro`.

## Decisions

- **Regel im Skill-Text, nicht im Skript.** Ein automatisches Zerlegen jeder Variante würde die Zahl der Search-Anfragen vervielfachen; das Kontingent von 30 Anfragen pro Minute teilen sich parallele Threads (#822). Der Aufrufer entscheidet, welche Begriffe einzeln zu suchen sind. Verworfen: `OR` zwischen den Wörtern im Skript, weil das bei häufigen Wörtern das Limit je Variante schnell füllt und die Ausgabe unschärfer macht.
- **Ein bis zwei Begriffe statt nur Einzelwörter.** Zwei Begriffe grenzen häufige Einzelwörter ein. Mehr Wörter schränken so stark ein, dass verwandte Issues fehlen (Kontrolllauf in #825: `GPS` 4, `GPS Distanz` 3, `GPS Strecke Karte` 1 Treffer).
- **Zerlegen im Absatz zu `complete=false`.** Dort steht bereits, dass eine einzelne erfolglose Suche keine Duplikatfreiheit belegt; die neue Regel sagt, was dann zu tun ist.
- **Eigener Texttest.** `tests/skills/test_search_issue.py` prüft das Skript; der neue Test liest wie `test_serial_work_and_search_reset.py` nur die Skill-Datei, damit #841 im Skripttest unabhängig bleibt.

## Risks / Trade-offs

- [Mehr Varianten kosten mehr Search-Anfragen] → Eine gezielte Runde mit ein bis zwei Begriffen ersetzt die zweite Runde, die bisher nach 0 Treffern nötig war; der Rate-Limit-Absatz begrenzt weiterhin Limit und Wiederholung.
