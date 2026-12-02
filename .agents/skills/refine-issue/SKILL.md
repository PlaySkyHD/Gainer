---
name: refine-issue
description: Prüfe ein Issue auf umsetzbare Akzeptanzkriterien, belegte Ursache, Scope und Abhängigkeiten. Nutze vor Delivery oder für Backlog-Refinement.
metadata:
  layer: "2"
  direct_skills: ["apple-design", "audit-animations", "create-issue", "link-issue-relations", "read-issue", "set-issue-status"]
  direct_scripts: []
---

# Refine Issue

Prüfe [Design und Readiness-Nachweis](../refinement-readiness.md). Im schreibenden Refinement Lösung und Umsetzungs-/Prüfplan ausarbeiten beziehungsweise fehlende materielle Entscheidungen klären. Im Delivery-Readiness-Modus ausschließlich den veröffentlichten Nachweis validieren: fehlt das Design oder die eigenständig verständliche Übergabe, in beiden Modi `blocked-needs-refinement` mit den Lücken zurückgeben. Keine Hybrid-Klärungsschleife, Exploration oder Designphase innerhalb dieses Preflights beginnen. Todo oder Labels ersetzen die Evidenz nicht.

Dieser L2-Baustein prüft den Arbeitsauftrag; OpenSpec Explore gehört ausschließlich zum vorgelagerten refinement. Übergebenen beziehungsweise im Issue gespeicherten Explore-Kontext verwenden. Im Delivery-Preflight nur Bereitschaft validieren: fehlt wesentlicher Kontext, zurück ins Refinement verweisen, keinen Explorer starten.

Abhängigkeiten und Parent/Sub-Issues über [link-issue-relations](../link-issue-relations/SKILL.md) lesen. Bei autorisiertem Refinement echte Voraussetzungen als blocked_by und fachliche Zerlegung als Sub-Issues speichern; reine Readiness-Prüfung verändert nichts. Neue benötigte Folge-Issues über [create-issue](../create-issue/SKILL.md) mit begrenztem Scope anlegen, Duplikate wiederverwenden und verknüpfen. Folge-Issues samt offenen Fragen als endliche Refinement-Queue an den höheren Aufrufer zurückgeben; kein rekursiver Aufruf dieses L2-Skills aus sich selbst.

Statusvorschlag gemäß [Issue-Lifecycle](../issue-lifecycle.md) zurückgeben. Bei eigenständig beauftragtem schreibendem Refinement Todo erst nach gespeicherter vollständiger Klärung über [set-issue-status](../set-issue-status/SKILL.md) setzen; unter refinement übernimmt der L3-Aufrufer diesen Write nach Veröffentlichung. Im reinen Delivery-Preflight keinen Status schreiben. Fachlich refined und aktuell lieferbar getrennt ausweisen: eine noch offene Voraussetzung ergibt blocked-by-dependency, auch bei vollständigen eigenen Kriterien.

Übernimm den Modus aus dem Aufrufer (Standard hybrid), siehe [Modusvertrag](../batch-delivery.md). Im schreibenden Refinement können in hybrid fehlende oder neue fachliche Entscheidungen interaktiv geklärt werden; im Delivery-Readiness-Modus gilt in beiden Modi ausschließlich die Validierung oben. In agentic nur validieren: fehlt eine Entscheidung, liefere `blocked-needs-refinement` mit konkreten offenen Fragen statt sie zu erfinden oder eine interaktive Schleife zu beginnen. Beide Modi erfordern vollständiges Refinement vor Implementierung.

Lies [die Architektur](../architecture.md). Nutze [read-issue](../read-issue/SKILL.md), falls ein bestehendes Issue, aber kein aktueller vollständiger Issue-Snapshot vorliegt. Ein strukturierter Ideenentwurf aus dem Aufrufer ist ebenfalls eine gültige Eingabe; keine Issue-Nummer erfinden und kein Issue allein für diese Prüfung erzeugen.

Prüfe den Vorschlag gegen den aktuellen Zielstand: betroffene Produzenten, Aufrufer, Verträge und Tests ermitteln, nicht nur die im Issue genannte Datei. Bei neuen Produktideen vorhandenes Verhalten und gewünschte Ergänzungen belegen, ohne eine Fehlerursache zu erfinden. Beachte die Graphify-Regeln des Repositories; fehlende Werkzeuge als Einschränkung benennen. Für Retro-Issues insbesondere Pfade, Zahlen und Regeln gegenprüfen. Bei Bugs im schreibenden Refinement die Nachstellung gemäß [Readiness-Vertrag](../refinement-readiness.md) ausführen oder einen vorhandenen Beleg gegen den aktuellen Code prüfen. Ein Bug ohne Nachstellungsbeleg ist nicht `ready`; der Delivery-Preflight stellt nicht selbst nach, sondern liefert `blocked-needs-refinement`. Der Auftrag nennt die Ziel-Capability des späteren OpenSpec-Changes; Regel: Abschnitt „OpenSpec“ in [code-review.instructions.md](../../instructions/code-review.instructions.md). Hält ein Issue „Kein OpenSpec-Change“ fest, ist es nicht `ready`; der Delivery-Preflight liefert `blocked-needs-refinement`.

Liefere einen Arbeitsauftrag mit Problem/Ursache und Belegen, In-/Out-of-Scope, überprüfbaren Akzeptanzkriterien, betroffenen Bereichen, Abhängigkeiten und relevanten Prüfungen. Kleine technische Entscheidungen selbst treffen und festhalten. Nur materiell fehlende Produktentscheidungen erfragen; bis dahin unabhängige Untersuchung fortsetzen.

Für ausdrücklich betroffene Animationen, Übergänge, Gestenphysik oder reduzierte Bewegung [audit-animations](../audit-animations/SKILL.md) lesend und auf den Issue-Scope begrenzt aufrufen. Vorhandene aktuelle Audit-Belege wiederverwenden. Ergebnis in konkrete beobachtbare Akzeptanz-/Prüfkriterien übersetzen; reine statische UI- oder Backend-Aufgaben lösen kein Audit aus. Die Auswahl gemäß [specialist-routing.md](../specialist-routing.md) mit Beleg an den Aufrufer zurückgeben.

Bei UI-Aufgaben mit Entscheidungen zu visueller Hierarchie, Navigation, Formularen, Sheets, Gesten, Rückmeldung, Typografie oder Barrierefreiheit zusätzlich [apple-design](../apple-design/SKILL.md) im Refinement-Modus nutzen. Die Gestaltungsgrundsätze auf die vorhandenen Flutter-/Cupertino-Komponenten und Gainer-Konventionen anwenden; Web-/CSS-Beispiele nicht als Implementierungsvorgaben übernehmen. Relevante Erkenntnisse in beobachtbare Akzeptanzkriterien und passende Widget-/visuelle Prüfungen übersetzen, etwa Tastaturverhalten, große Schrift oder Lade-/Fehlerzustände. Nur den betroffenen Scope betrachten; keine neuen Designfunktionen oder Animationen erfinden. Backend-Arbeit und reine Textkorrekturen ohne Darstellungs-/Interaktionsentscheidung lösen diesen Aufruf nicht aus.

Ergebnis `ready`, `needs-input` (nur schreibendes Refinement in hybrid), `blocked-needs-refinement` (agentic sowie jeder Delivery-Readiness-Preflight), `blocked-by-dependency` oder `already-done`. Bei `already-done` den Beleg liefern, keinen leeren PR erzeugen. Das Original-Issue nur ändern, wenn beauftragt. Eigenständige neue Issues nur bei entsprechendem Auftrag über [create-issue](../create-issue/SKILL.md). Refinement selbst implementiert nichts.

