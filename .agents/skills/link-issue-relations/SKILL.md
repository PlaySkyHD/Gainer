---
name: link-issue-relations
description: Lies und pflege native GitHub-Issue-Abhängigkeiten und Parent/Sub-Issue-Beziehungen. Für belegte Voraussetzungen und fachliche Zerlegung im Refinement.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

# Link Issue Relations

Lies [Architektur](../architecture.md) und [Issue-Lifecycle](../issue-lifecycle.md). Eingabe: Repository/Issue, existierende Ziel-Issues, gewünschte Beziehung und fachliche Begründung; read-only oder Schreibauftrag. Keine anderen Skills aufrufen und keine Issues selbst erstellen.

Alle beteiligten Issues frisch lesen. Verwende Datenbank-id aus REST, nicht Issue-Nummer oder GraphQL-node_id als issue_id. Vor Writes bestehende Beziehungen vollständig paginieren:

- `GET /repos/<owner>/<repo>/issues/<n>/dependencies/blocked_by`
- `GET /repos/<owner>/<repo>/issues/<n>/dependencies/blocking`
- `GET /repos/<owner>/<repo>/issues/<n>/sub_issues`
- `GET /repos/<owner>/<repo>/issues/<n>/parent` (404 kann kein Parent bedeuten; andere Zugriffsfehler nicht als leere Beziehungen auslegen).

Wenn A auf B warten muss: `POST /repos/<owner>/<repo>/issues/<A>/dependencies/blocked_by` mit strukturiertem JSON `{"issue_id": <B.id>}`. Die inverse blocking-Beziehung ergibt sich daraus; nicht zusätzlich eine zweite Kante erzeugen. Für echte fachliche Aufteilung: `POST /repos/<owner>/<repo>/issues/<parent>/sub_issues` mit `{"sub_issue_id": <child.id>}`. Ein Kind ist nicht automatisch eine Voraussetzung; nötigenfalls beide Beziehungen ausdrücklich begründen. Geschwister nicht pauschal voneinander abhängig machen.

Vorher auf Selbstbeziehung, Duplikate, transitive Zyklen und vorhandenen anderen Parent prüfen; kein stilles Reparenting, Entfernen oder Ersetzen fremder Beziehungen. Nur offene echte Voraussetzungen blockieren; closed/not_planned oder Duplicate belegt keine fachliche Erfüllung. Deren Ergebnis/kanonisches Issue prüfen und ungelöste Voraussetzungen weiter als Blocker ausweisen. Geschlossene Issues nicht automatisch öffnen.

Nach Writes beide Seiten erneut lesen und verifizieren; bei unklarer Antwort erst lesen, nicht blind erneut schreiben. Fehlende Rechte/Verfügbarkeit sind blocked-relations; Links im Body nicht als erfolgreiche native Beziehung ausgeben. Liefere URLs, Relation/Richtung, Status/Erfüllungsbeleg, vorgenommene Writes und Blocker. Offizielle APIs: [Dependencies](https://docs.github.com/en/rest/issues/issue-dependencies), [Sub-Issues](https://docs.github.com/en/rest/issues/sub-issues).
