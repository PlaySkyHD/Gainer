## Context

Siehe proposal.md, Abschnitt Why. `search()` in `search_issue.py` liefert ein Objekt mit `repository`, `state`, `labels`, `limitPerQuery`, `complete`, `searches` und `issues`. Ein Eintrag in `searches` stammt aus `search_variant()` und hat `query`, `total`, `fetched` und `complete`. Ein Eintrag in `issues` hat `number`, `url`, `title`, `body`, `state`, `updatedAt`, `labels` und `matchedQueries`. Seit dem Stand 2a17eea8, gegen den #841 die Felder geprüft hat, hat sich das Skript nicht geändert.

## Goals / Non-Goals

Goals: Ein Agent liest die Treffer beim ersten Mal unter dem richtigen Schlüssel und spart die Wiederholung der Suche.

Non-Goals: keine Änderung am Skript, kein JSON-Schema als eigene Datei, keine Regel in `create-idea` oder `retro`.

## Decisions

- **Ein Satz im bestehenden Absatz zur Ausgabe.** Der Absatz „Problem, Ursache, …“ nennt bereits die Inhalte der Ausgabe; die Form gehört direkt dahinter. Die Absätze aus #822 und #825 bleiben unberührt.
- **Nur die Schlüssel, die der Aufrufer liest.** Der Satz nennt `complete`, `searches` und `issues` samt allen Feldern ihrer Einträge. Die Echo-Felder `repository`, `state`, `labels` und `limitPerQuery` wiederholen nur die Eingabe und bleiben ungenannt.
- **„nicht `items`“ ausdrücklich.** `items` ist der Schlüssel der GitHub-Search-API; genau diesen Fehlgriff zeigt #841.
- **Sichten ohne Bodies.** Abweichend vom Wortlaut des Issues („Bodies nur für Kandidaten lesen“) heißt es „Bodies nur für die danach näher zu prüfenden Treffer“, weil der Skill jeden Treffer bereits Kandidat nennt.
- **Test gegen die echte Ausgabe.** Der Test in `tests/skills/test_search_issue.py` ruft `search()` mit gemockter API auf und vergleicht die Schlüssel mit den Backtick-Namen im Satz, in beide Richtungen. So fällt ein neues oder umbenanntes Feld im Skript ebenso auf wie ein Tippfehler im Skill. Der Texttest aus #825 (`test_search_issue_variants.py`) bleibt getrennt.

## Risks / Trade-offs

- [Der Test bindet den Skill-Text an die Ausgabe] → Gewollt: eine Änderung der Ausgabe muss den Skill mitziehen. Der Test sucht den Absatz über den Satzanfang „Die Ausgabe ist JSON“ und meldet einen klaren Fehler, wenn er fehlt.
