## Context

refinement auf L3 verwendet Explore und refine-issue auf L2; deliver-issue auf L4 ruft nur den Readiness-Modus von refine-issue auf. Beide Pfade teilen denselben Bereitschaftsbegriff, dürfen aber keine Aufrufe zur gleichen oder höheren Schicht erzeugen.

## Goals / Non-Goals

Ziel ist ein ohne alten Chat umsetzbares Issue mit proportionalem fachlichem und technischem Design. Nicht Ziel sind vorgeschriebene Dateinamen, pauschale Mockups für Backend-Arbeit oder eine Garantie, dass nie neue Fragen entstehen.

## Decisions

- Ein gemeinsames Referenzdokument definiert die Designphase und den Readiness-Nachweis; es ist kein neuer Skill und erzeugt keine Kanten im Aufrufgraph.
- Refinement speichert relevante Lösung, betroffene Verträge, UI-Zustände falls betroffen, Entscheidungen, geordnete Umsetzung und Akzeptanz-/Prüfzuordnung. Kleine Änderungen bekommen ein entsprechend kurzes Design.
- Delivery validiert aktuelle veröffentlichte Evidenz einschließlich neuer Kommentare und Voraussetzungen. Materielle Änderungen machen eine erneute Bewertung nötig; reine Metadatenänderungen invalidieren nichts automatisch.
- Fehlendes initiales Refinement blockiert beide Modi vor Übernahme/Worktree/Code. Hybrid darf neu auftretende Fragen während einer bereits bereiten Delivery klären; Agentic blockiert solche Entscheidungen.
- OpenSpec-Proposal bleibt vor Code in implement-issue, übernimmt aber das gespeicherte Design und ersetzt kein fehlendes Refinement. Keine erneute Exploration in Delivery.

## Risks / Trade-offs

Die semantische Prüfung bleibt Agent-Verhalten. Eine Überschrift, ein Status oder ein Label beweist keine Qualität; die statische Schichtenprüfung erzwingt sie nicht. Routineentscheidungen bleiben beim Implementierungsagenten, um unnötige Rückfragen zu vermeiden.
