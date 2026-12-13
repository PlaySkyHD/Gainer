---
name: create-issue
description: Erstelle ein klar abgegrenztes GitHub-Issue oder ergänze ein bestehendes Duplikat mit belegter neuer Evidenz. Auch für agent-retro-Findings.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/read-issue/scripts/read_issue.py"]
---

# Create Issue

Neue Issues gehören gemäß [Issue-Lifecycle](../issue-lifecycle.md) zunächst in Backlog. Nativen Status nach dem Anlegen mit `python3 .agents/skills/read-issue/scripts/read_issue.py <n> --repo <owner/repo>` lesen (Feld `status`) und liefern; `gh issue view --json projectItems` zeigt Projekt-Boards, nicht diesen Status. Ist er nicht initialisiert (`null`), den notwendigen Übergang an den höheren Aufrufer zurückgeben. Kein L1-Skill-Aufruf zur Statuspflege. Bestehende Duplikate nicht zurückstufen. Bei Folge-Issues Parent-/Abhängigkeitsabsicht und URLs an den Aufrufer zurückgeben; Beziehungen nicht nur durch Titel/Body behaupten.

Lies [die Architektur](../architecture.md). Eingabe: Repository, Problem, Evidenz, erwartetes Verhalten, Akzeptanzkriterien, Labels und Veröffentlichungsauftrag. Ein expliziter übergeordneter Delivery-/Retro-Auftrag autorisiert dessen Retro-Issues.

Suche zuerst offene und geschlossene Issues mit denselben Ursachen, nicht nur demselben Titel. Bei passendem offenen Issue ergänze neue Evidenz als Kommentar, falls das vom Auftrag umfasst ist. Bereits behobene Ursachen nicht erneut melden. Prüfe unmittelbar vor dem Schreiben nochmals auf Duplikate.

Schreibe auf Deutsch und halte Produkt-Issues und Verbesserungen der Agent-Umgebung getrennt. Für `agent-retro`: Beobachtung mit PR/Commit, belegte Ursache mit Datei, unmittelbar anwendbarer Vorschlag, Akzeptanzkriterien, Ziel-Capability und Kategorie. Für Produkt-Issues: Problem, Ist/Soll, Scope, überprüfbare Akzeptanzkriterien und Abhängigkeiten. Keine Secrets, privaten Daten oder fremden Projektinhalte.

Nutze verfügbare GitHub-Tools oder `gh issue create --repo <repo> --title <titel> --body-file <datei>` und explizite Labels. Kein Shell-interpolierter mehrzeiliger Body. Nach unklarer Tool-Antwort erst nach dem Issue suchen, bevor du das Schreiben wiederholst. Liefere URL/Nummer und ob erstellt, ergänzt oder bereits abgedeckt.

