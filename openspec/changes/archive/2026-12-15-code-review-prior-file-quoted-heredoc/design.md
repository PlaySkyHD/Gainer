# Design

## Context

Die Prior-Datei (Schritt 6) und die Ergänzungen am Brief (Schritt 4) sind Markdown mit Backticks. Agenten schreiben sie oft per Bash-Heredoc. Ungequotet ersetzt die Shell `$(...)` und Backtick-Strecken; der Text wird verstümmelt und ein Befehl läuft ungewollt. Gequotet (`<<'EOF'`) bleibt der Text wörtlich, Variablen werden dann aber auch nicht ersetzt; daher SHAs vorher ermitteln und als Text einsetzen. Auch gequotet endet der Heredoc an der ersten Inhaltszeile gleich dem Abschlusswort; der Rest läuft als Befehl. Befunde oder PR-Bodies, die Heredocs beschreiben, enthalten solche Zeilen. Daher ein Abschlusswort wählen, das keine Inhaltszeile allein bildet, oder das Datei-Schreibwerkzeug nehmen.

## Goals / Non-Goals

Ziel: eine knappe Regel an der Stelle, an der die Datei entsteht, plus Verweis aus Schritt 4. Kein Ziel: allgemeine Shell-Regeln für alle Skills oder ein Hilfsskript.

## Decisions

- Regel in Schritt 6, Verweis in Schritt 4, damit sie nur an einer Stelle steht.
- Verworfen: Regel in `agent-config.instructions.md`; die Datei wird immer geladen, das Problem betrifft nur diesen Ablauf.
- Verworfen: Skript, das die Prior-Datei schreibt; größer als nötig.
- Neue ADDED-Anforderung statt MODIFIED, weil die bestehende Anforderung mit 495 Zeichen sonst über 500 käme.

## Risks / Trade-offs

Die Regel ist eine Anweisung, keine technische Sperre; ein Agent kann sie übersehen. Der Claude-Reviewer der Folgerunde liest die Prior-Datei und bemerkt einen verstümmelten Befund wie in #1058.
