# Vorschlag

## Warum

Der bisherige Heartbeat-Vertrag erfasst nur Batches. Bei einer eigenständigen Delivery mit angekündigter Abwesenheit fehlt dadurch die unmittelbare Absicherung gegen Stillstand, wie in Issue #703 gegen `7062c1c9` belegt.

## Änderungen

- Den zentralen Abschnitt „Heartbeat und Stillstand“ um eigenständige Delivery bei angekündigter Abwesenheit erweitern; den Batch-Vertrag erhalten.
- Wiederverwendung, Laufdatensatz, sichere Übergabe ausdrücklich beauftragter Folgeschritte und Aufräumen konkretisieren.
- Im `deliver-issue`-Skill nur den Trigger und einen Verweis ergänzen.

## Capabilities

### Neue Capabilities

Keine.

### Geänderte Capabilities

- `agent-workflows`: „Heartbeat bei Batches“ unter demselben Namen um Einzel-Delivery und Übergabeszenarien erweitern.

## Auswirkungen

Betroffen sind `.agents/skills/batch-delivery.md`, `.agents/skills/deliver-issue/SKILL.md` und die bestehende Workflow-Spec. Es entstehen keine Breaking Changes, Dependencies oder Änderungen an APIs, Produktdatenmodellen oder Backend-Komponenten. Dies ist Pflege des Agent-Workflows, keine neue Funktion der privaten Kernjourney.

Nichtziele sind Scheduler-Implementierung, neue Watch-Schleifen, geänderte Zeitgrenzen und Release-Dispatch. Die Sicherheits- und Zustimmungsgrenzen der Zielskills bleiben erhalten; Produktdatenverarbeitung und Datenschutzartefakte sind unberührt. Geprüft wird statisch und mit bestehenden Tests, ohne produktiven Scheduler oder Release.
