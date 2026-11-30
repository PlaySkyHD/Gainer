---
name: refine-issue
description: Prüfe ein Issue auf umsetzbare Akzeptanzkriterien, belegte Ursache, Scope und Abhängigkeiten. Nutze vor Delivery oder für Backlog-Refinement.
metadata:
  layer: "2"
---

# Refine Issue

Übernimm den Modus aus dem Aufrufer (Standard hybrid), siehe [Modusvertrag](../batch-delivery.md). In hybrid können fehlende oder neue fachliche Entscheidungen interaktiv geklärt werden. In agentic nur validieren: fehlt eine Entscheidung, liefere `blocked-needs-refinement` mit konkreten offenen Fragen statt sie zu erfinden oder eine interaktive Schleife zu beginnen. Beide Modi erfordern vollständiges Refinement vor Implementierung.

Lies [die Architektur](../architecture.md). Nutze [read-issue](../read-issue/SKILL.md), falls ein bestehendes Issue, aber kein aktueller vollständiger Issue-Snapshot vorliegt. Ein strukturierter Ideenentwurf aus dem Aufrufer ist ebenfalls eine gültige Eingabe; keine Issue-Nummer erfinden und kein Issue allein für diese Prüfung erzeugen.

Prüfe den Vorschlag gegen den aktuellen Zielstand: betroffene Produzenten, Aufrufer, Verträge und Tests ermitteln, nicht nur die im Issue genannte Datei. Bei neuen Produktideen vorhandenes Verhalten und gewünschte Ergänzungen belegen, ohne eine Fehlerursache zu erfinden. Beachte die Graphify-Regeln des Repositories; fehlende Werkzeuge als Einschränkung benennen. Für Retro-Issues insbesondere Pfade, Zahlen und Regeln gegenprüfen.

Liefere einen Arbeitsauftrag mit Problem/Ursache und Belegen, In-/Out-of-Scope, überprüfbaren Akzeptanzkriterien, betroffenen Bereichen, Abhängigkeiten und relevanten Prüfungen. Kleine technische Entscheidungen selbst treffen und festhalten. Nur materiell fehlende Produktentscheidungen erfragen; bis dahin unabhängige Untersuchung fortsetzen.

Für ausdrücklich betroffene Animationen, Übergänge, Gestenphysik oder reduzierte Bewegung [audit-animations](../audit-animations/SKILL.md) lesend und auf den Issue-Scope begrenzt aufrufen. Vorhandene aktuelle Audit-Belege wiederverwenden. Ergebnis in konkrete beobachtbare Akzeptanz-/Prüfkriterien übersetzen; reine statische UI- oder Backend-Aufgaben lösen kein Audit aus. Die Auswahl gemäß [specialist-routing.md](../specialist-routing.md) mit Beleg an den Aufrufer zurückgeben.

Bei UI-Aufgaben mit Entscheidungen zu visueller Hierarchie, Navigation, Formularen, Sheets, Gesten, Rückmeldung, Typografie oder Barrierefreiheit zusätzlich [apple-design](../apple-design/SKILL.md) im Refinement-Modus nutzen. Die Gestaltungsgrundsätze auf die vorhandenen Flutter-/Cupertino-Komponenten und Gainer-Konventionen anwenden; Web-/CSS-Beispiele nicht als Implementierungsvorgaben übernehmen. Relevante Erkenntnisse in beobachtbare Akzeptanzkriterien und passende Widget-/visuelle Prüfungen übersetzen, etwa Tastaturverhalten, große Schrift oder Lade-/Fehlerzustände. Nur den betroffenen Scope betrachten; keine neuen Designfunktionen oder Animationen erfinden. Backend-Arbeit und reine Textkorrekturen ohne Darstellungs-/Interaktionsentscheidung lösen diesen Aufruf nicht aus.

Ergebnis `ready`, `needs-input` (hybrid), `blocked-needs-refinement` (agentic), `blocked-by-dependency` oder `already-done`. Bei `already-done` den Beleg liefern, keinen leeren PR erzeugen. Das Original-Issue nur ändern, wenn beauftragt. Eigenständige neue Issues nur bei entsprechendem Auftrag über [create-issue](../create-issue/SKILL.md). Refinement selbst implementiert nichts.

