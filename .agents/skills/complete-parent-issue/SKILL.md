---
name: complete-parent-issue
description: Prüfe ein Parent-Issue nach erledigten Sub-Issues auf vollständige fachliche Erfüllung und schließe es bei belegtem Abschluss. Für Issue-Delivery und gezielte Bereinigung von Übersichts-Issues.
metadata:
  layer: "2"
  direct_skills: ["link-issue-relations", "read-issue", "set-issue-status"]
  direct_scripts: []
---

# Complete Parent Issue

Lies [Architektur](../architecture.md) und [Issue-Lifecycle](../issue-lifecycle.md). Eingabe: Repository und ein explizites Parent-Issue oder ein vollständig erledigtes Kind, Abschlussbelege, Modus und read-only/Schreibauftrag. Der Delivery-Auftrag umfasst die Prüfung und den belegten Abschluss des zugehörigen Parents; ein engerer Auftrag hat Vorrang. Keine neue Implementierung oder pauschale Backlog-Bereinigung beginnen.

1. Über [link-issue-relations](../link-issue-relations/SKILL.md) bei einem Kind den nativen Parent ermitteln; ohne Parent `no-parent` liefern. Bei direktem Parent-Auftrag dieses Issue verwenden. Alle nativen Sub-Issues und relevanten Abhängigkeiten vollständig paginieren. Fehlende Berechtigung, API-Fehler, widersprüchliche Zählungen oder unvollständige Seiten ergeben `blocked-relations`, niemals eine leere oder vollständige Hierarchie annehmen. Beziehungen nicht verändern.
2. Mit [read-issue](../read-issue/SKILL.md) Parent und Kinder samt aktuellen Kommentaren lesen. Parent-Scope, eigene Akzeptanzkriterien und maßgebliche Präzisierungen gegen die Kind-Ergebnisse prüfen. Gemergte PRs oder gleichwertige fachliche Erfüllungsbelege verwenden. `closed` allein genügt nicht: `not_planned`, Duplicate oder übersprungene Arbeit belegen keine Erfüllung; kanonisches Issue und Ergebnis prüfen. Offene Kinder und unerfüllte Voraussetzungen verhindern Abschluss. Bei verschachtelten Kindern auch deren noch offene Teilaufgaben berücksichtigen, nicht nur einen Prozentwert.
3. Kandidat nur bei mindestens einem Sub-Issue, vollständig belegten Kind-Ergebnissen und vollständig erfülltem eigenen Parent-Scope. Eine reine Übersicht wie #407 oder #411 braucht keine künstliche zusätzliche Implementierung. Eigene unerledigte Checkliste, Abnahme, Integration oder Release-Aufgabe hält den Parent offen. Bei fehlender materieller Entscheidung in hybrid gezielt klären, in agentic blockieren; Restarbeit nur benennen, nicht automatisch liefern oder den Scope umdeuten. Bereits geschlossenen Parent unverändert als `already-closed` melden; weder Reopen noch Rückstufung.
4. Vor einem Write Parent, Kinder, Beziehungen und aktuellen Fortschritt erneut prüfen. Neue Kinder/Kommentare/Statusänderungen neu bewerten; fremde Zuständigkeit oder laufende Arbeit gemäß Lifecycle ergibt `blocked-owned`. Nur bei Schreibauftrag und weiterhin vollständig erfülltem Scope über [set-issue-status](../set-issue-status/SKILL.md) Done setzen. Danach unabhängig Done, closed und completed zurücklesen. Ohne bestätigten Übergang `blocked-status`, ohne Schreibauftrag nur `candidate` mit Evidenz ausgeben.

Ergebnis: `completed`, `candidate`, `not-ready`, `already-closed`, `no-parent` oder konkreter Blocker, Parent-/Kind-URLs, Erfüllungsbelege, Restkriterien, vorgenommene Writes und nächster nativer Parent. Keine öffentlichen Kommentare zusätzlich posten. Der höhere Aufrufer kann die zurückgegebenen Vorfahren in einer begrenzten, deduplizierten Queue prüfen; dieser L2-Skill ruft sich niemals selbst auf. Beim ersten unerfüllten Parent endet die aufsteigende Abschlusskette. Zyklen oder überschrittene Grenzen melden, nicht still als erledigt behandeln.

Fachlichen Abschluss samt stabiler Abschluss-ID und Umwegen an den höheren Aufrufer zur Retro zurückgeben; keine gleichrangigen oder höheren Skills aufrufen. Wiederaufnahme verifiziert vorhandenen Abschluss, ohne doppelten Write oder doppelte Retro.
