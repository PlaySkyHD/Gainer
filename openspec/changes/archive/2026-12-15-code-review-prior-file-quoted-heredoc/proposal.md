# Proposal

## Why

`code-review` Schritt 6 verlangt, Befunde und Antworten jeder Runde in `review-<issue>-prior.md` zu schreiben, nennt aber keine Schreibweise. In PR #1056 schrieb der Aufrufer die Datei mit einem ungequoteten Bash-Heredoc, damit `$(git rev-parse HEAD)` eingesetzt wird. Der Befundtext enthielt Markdown-Code in Backticks (`` `openspec version --check` ``); die Shell führte ihn als Befehlsersetzung aus, fragte über eine global installierte CLI die npm-Registry an und schrieb deren Ausgabe statt des Befunds in die Datei (#1058). Ein ungequoteter Heredoc ersetzt `$(...)` und Backtick-Strecken, ein gequoteter (`<<'EOF'`) nicht (bash(1), „Here Documents“; nachgestellt mit GNU bash 5.2.37). Auch ein gequoteter Heredoc endet aber an der ersten Inhaltszeile, die genau dem Abschlusswort entspricht; die Shell führt den Rest als Befehle aus (Review-Runde 1, nachgestellt mit derselben Version). Schritt 4 lässt Auftrag, PR-Titel/-Body und offene Einwände an den Brief anhängen, ebenfalls ohne Schreibweise; PR-Bodies enthalten regelmäßig Backticks.

## What Changes

- `.agents/skills/code-review/SKILL.md` Schritt 6, nach dem Satz zu `review-<issue>-prior.md`: Die Datei mit dem Datei-Schreibwerkzeug oder einem gequoteten Heredoc (`<<'EOF'`) schreiben, dessen Abschlusswort keine Inhaltszeile allein bildet, und SHAs als Text einsetzen; Grund für beide Bedingungen.
- Schritt 4, im Satz zum Anhängen der Ergänzungen an den Brief: Verweis „(Schreibweise wie die Prior-Datei in Schritt 6)“. Die Regel steht nur in Schritt 6.
- Neue ADDED-Anforderung „Prior-Datei ohne Shell-Ersetzung schreiben“ in `agent-workflows`. Die bestehende Anforderung „Review-Stand je Runde als Datei sichern“ hat 495 Zeichen; ein MODIFIED würde die Grenze von 500 Zeichen überschreiten.

Non-Goals: allgemeine Shell-Regel in `agent-config.instructions.md`, ein Skript zum Schreiben der Prior-Datei, Änderungen an `review_brief.py` (liest `--prior` nur). Keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Phase: Agent-Werkzeuge, nicht die Kernjourney. Security: verhindert unbeabsichtigte Befehlsausführung aus Befundtext; sonst keine Auswirkung.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: `code-review` verlangt für die Prior-Datei und die Brief-Ergänzungen eine Schreibweise ohne Shell-Ersetzung.

## Impact

`.agents/skills/code-review/SKILL.md` (Schritte 4 und 6) und nach dem Archivieren die Hauptspec `openspec/specs/agent-workflows/spec.md`.
