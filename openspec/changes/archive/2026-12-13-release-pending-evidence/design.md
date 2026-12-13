# Design

## Context

`collect_release_changes.py` liest Changes und PRs im Bereich `lastTag..target`, aber keine Issues. Agent-Kommentare beginnen mit einem `> [!NOTE]`-Block, eine Markierung muss also zeilenweise erkannt werden. `github_api.request` erlaubt relative Endpunkte mit Query-String. Release-Entscheidung siehe Refinement in #799.

## Goals / Non-Goals

**Goals:** offene Nachweise unabhängig vom Release-Bereich finden; Fälligkeit über die Git-Abstammung bestimmen; Schreiber und Leser nutzen dieselbe Formulierung.

**Non-Goals:** Nachweise automatisch schließen, ohne sie ausgeführt zu haben; VPS- oder Gerätezugriff.

## Decisions

- **Kommentarmarkierung statt Label:** Sie trägt Merge-SHA und Prüfschritte; ein Label bräuchte einen zweiten Schreibweg. Maßgeblich ist je Issue die zeitlich letzte unzitierte Zeile, die mit `**Nachweis nach Merge: ` beginnt.
- **Suche statt `closingIssuesReferences`:** `search/issues` mit `"Nachweis nach Merge" in:comments` findet auch überfällige Nachweise aus früheren Releases (#794, #795 nach `v0.5.3`); die Zeilenprüfung entscheidet, die Suche ist nur Vorfilter. Sie sucht bewusst ohne „offen“: Der Index nimmt neue Kommentare verzögert auf, und ältere Kommentare desselben Issues enthalten die Phrase meist schon. Beide Abfragen paginieren.
- **Nur vertrauenswürdige Autoren:** Das Repository ist öffentlich. Nur Kommentare mit `author_association` `OWNER`, `MEMBER` oder `COLLABORATOR` zählen, für offene Markierung wie Ergebniszeile. Sonst könnte ein Fremder einen Nachweis still schließen oder einen Befehl unterschieben, den `release` Schritt 8 ausführt. Der Skill führt zusätzlich nur rein lesende Befehle aus, alles andere wird Betreiberaufgabe.
- **SHA-Prüfung:** Nur `[0-9a-f]{40}` vollständig; Auflösung über `git cat-file --batch-check` per stdin, danach `git merge-base --is-ancestor <geprüfte SHA> <targetSha>` (Exit 1 = nicht enthalten, sonst Fehler). Unbekannte SHA ergibt `knownCommit: false`, kein Abbruch.
- **Auch bei `empty: true`** wird nicht gesammelt, weil dann kein Release folgt.
- **Fehler** bei Suche, Kommentarabruf oder git führen zu Exit ≠ 0, nie zu einer leeren Liste.

## Risks / Trade-offs

- [GitHub-Volltextsuche ist unscharf oder verzögert indexiert] → Zeilenprüfung auf allen Kommentaren; ein neuer Kommentar erscheint spätestens beim nächsten Release.
- [Kommentartext ist fremde Eingabe] → `details` auf 1500 Zeichen begrenzt, nur als Daten angezeigt; der Skill führt nur rein lesende Befehle aus.

## Migration Plan

Nach der Umsetzung die Suche wiederholen und je noch offenem Fall einen Kommentar mit der neuen Markierung, voller Merge-SHA und den bisherigen Prüfschritten anlegen; alte Kommentare unverändert lassen.
