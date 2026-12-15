## ADDED Requirements

### Requirement: Prior-Datei ohne Shell-Ersetzung schreiben
`code-review` Schritt 6 SHALL verlangen, `review-<issue>-prior.md` mit dem Datei-Schreibwerkzeug oder einem gequoteten Heredoc (`<<'EOF'`) zu schreiben, dessen Abschlusswort keine Inhaltszeile allein bildet, und SHAs als Text einzusetzen. Grund: Ein ungequoteter Heredoc führt Markdown-Backticks als Befehl aus, eine Inhaltszeile gleich dem Abschlusswort beendet auch den gequoteten vorzeitig. Schritt 4 SHALL für die an den Brief angehängten Ergänzungen auf diese Schreibweise verweisen.

#### Scenario: Befund mit Backticks
- **GIVEN** ein Befund enthält den Markdown-Code `` `openspec version --check` ``
- **WHEN** der Aufrufer die Prior-Datei nach Schritt 6 schreibt
- **THEN** steht der Befund wörtlich in der Datei, und kein Befehl wird ausgeführt

#### Scenario: Abschlusswort im Inhalt
- **GIVEN** ein Befund enthält eine Zeile, die genau `EOF` lautet
- **WHEN** der Aufrufer die Prior-Datei per gequotetem Heredoc schreibt
- **THEN** wählt er ein Abschlusswort, das keine Inhaltszeile allein bildet, oder das Datei-Schreibwerkzeug, und der Befund steht vollständig in der Datei

#### Scenario: PR-Body mit Backticks am Brief
- **GIVEN** der PR-Body enthält Code in Backticks
- **WHEN** der Aufrufer ihn nach Schritt 4 an die Brief-Datei anhängt
- **THEN** schreibt er ihn wie die Prior-Datei, und der Body steht wörtlich im Brief
