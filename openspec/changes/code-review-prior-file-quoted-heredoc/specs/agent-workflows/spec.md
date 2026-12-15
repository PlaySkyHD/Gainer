## ADDED Requirements

### Requirement: Prior-Datei ohne Shell-Ersetzung schreiben
`code-review` Schritt 6 SHALL verlangen, `review-<issue>-prior.md` mit dem Datei-Schreibwerkzeug oder einem gequoteten Heredoc (`<<'EOF'`) zu schreiben und SHAs als Text einzusetzen, weil ein ungequoteter Heredoc Markdown-Backticks als Befehl ausführt. Schritt 4 SHALL für die an den Brief angehängten Ergänzungen auf diese Schreibweise verweisen.

#### Scenario: Befund mit Backticks
- **GIVEN** ein Befund enthält den Markdown-Code `` `openspec version --check` ``
- **WHEN** der Aufrufer die Prior-Datei nach Schritt 6 schreibt
- **THEN** steht der Befund wörtlich in der Datei, und kein Befehl wird ausgeführt

#### Scenario: PR-Body mit Backticks am Brief
- **GIVEN** der PR-Body enthält Code in Backticks
- **WHEN** der Aufrufer ihn nach Schritt 4 an die Brief-Datei anhängt
- **THEN** schreibt er ihn wie die Prior-Datei, und der Body steht wörtlich im Brief
