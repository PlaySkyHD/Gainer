# Proposal

## Why

Die bestehende Issue-Orchestrierung bündelt Lesen, Delegation, Review, PR, Sonar, Merge und Retro in einem langen Skill. Einzelne Operationen sind schwer wiederzuverwenden; Aufrufgrenzen und autonome Modi sind nicht explizit.

## What Changes

- Gerichtete Schichten L1–L5 mit registriertem Aufrufgraph, statischer Prüfung und Claude-Symlinks.
- Einzelne Basis-Skills für Issue-, Worktree-, PR- und Sonar-Operationen mit wiederverwendbaren Helfern.
- create-idea (L2) erstellt GitHub-Issues mit Refinement-Empfehlung; refinement (L3) klärt diese bis zum vollständigen Arbeitsauftrag und empfiehlt danach Delivery in einer neuen Session.
- run-with-retro (L5) schließt eigenständige fachliche Skills mit einer Retro ab; höhere Workflow-Aufrufer verantworten die Retros ihrer fachlichen Schritte ohne doppelte Ausführung.
- Refinement/Implementierung L2, PR-Abschluss/Retro L3, deliver-issue L4 und Batch-Einstiege einschließlich deliver-retro-issues L5.
- Hybrid und agentic mit vollständigem Refinement und unterschiedlichem Verhalten bei neuen Fragen.
- Frühere Batch-Orchestrierung vollständig in deliver-issues übernehmen und den doppelten Einstieg entfernen; widersprüchliche Proposal-/Retro-Hook-Regeln anpassen.
- Graphify samt Referenzen zentralisieren und die Prüfung auf bisher unregistrierte Claude-Skills erweitern.
- Animationsaudit, Audit-Koordination und Planumsetzung trennen; TDD-Freigaben mit vollständigem Refinement und hybrid/agentic abgleichen.
- Spezialskills bedingt in den tatsächlichen Issue-Ablauf integrieren: Graph-Navigation im höheren Workflow, Motion-Audit bei betroffenem Refinement, gezielte Animationstasks und Motion-Review am aktuellen PR-Diff.
- Apple Design bei fachlichen UI-Entscheidungen im Refinement aufrufen und in native Gainer-Akzeptanzkriterien übersetzen.
- Unabhängiges Claude-Code-Review vor Push und nach PR-Erstellung erhalten; gainer-review bleibt ergänzende Regelquelle.
- Native Issue-Statuses durch alle fachlichen Abläufe pflegen; Delivery prüft Zuständigkeit und übernimmt freie Issues durch Selbstzuweisung.
- Refinement verwendet intern OpenSpec Explore, speichert Kontext und pflegt native blocked-by/blocking- sowie Parent/Sub-Issue-Beziehungen. Eine endliche Auswahl von Folge-Issues wird einzeln refined; Delivery wiederholt Explore nicht.

## Capabilities

### New Capabilities
- `agent-workflows`: Wiederverwendbare, geschichtete Delivery-Abläufe und Modusverträge der Entwicklungsumgebung.

### Modified Capabilities
Keine Produkt-Capabilities.

## Impact

Agent-Skills, Claude-Verknüpfungen/Hook, Lessons, Architekturprüfung, Offline-Tests und eigener CI-Workflow. Keine Änderung der App oder API; kein Deployment. Der aktuelle Checkout des Nutzers bleibt erhalten.
