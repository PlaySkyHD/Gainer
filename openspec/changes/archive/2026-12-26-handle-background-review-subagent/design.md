# Design

## Entscheidungen

- **Führende Stelle:** Die vollständige Regel steht in `code-review/SKILL.md` Schritt 2, `deliver-issues/SKILL.md` verweist darauf. Der Text nennt keine Einstellung des Werkzeugs, damit er für jede Laufzeit gilt.
- **Turn-Ende nur mit eigenem Thread:** Dort weckt die Abschlussmeldung den Lauf. Ist der Lauf selbst ein Subagent, kann die Meldung an die Hauptsitzung gehen und die Lieferung bliebe stehen; er hält seinen Turn deshalb offen.
- **30 Minuten:** Das entspricht der Grenze für einen begonnenen Codex-Task in derselben Datei; das beobachtete Review dauerte rund 10 Minuten.

## Verworfen

- Turn-Ende für alle Läufe: Ohne eigenen Thread kann der Bericht beim Auftraggeber landen.
- Hintergrundstart im Repository abschalten: Einstellung der eigenen Umgebung, nicht des Repos (`agent-config.instructions.md`).
- Bei Hintergrundstart auf `delegate_task` wechseln: ergäbe eine zweite Claude-Review derselben Runde.
