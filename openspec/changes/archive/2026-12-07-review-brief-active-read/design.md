# Design

## Kontext

`review_brief.py` erzeugt den Brief jeder Review-Runde. `required_instructions()` listet die Pflichtpfade aus `.agents/instructions/` der Git-Wurzel, in der der Brief entsteht; jeder genannte Pfad existiert dort also. `.claude/rules/` verlinkt alle Instructions außer `code-review.instructions.md`, die laut Frontmatter nur für Reviews gilt.

## Entscheidungen

- **„im Repository, aus dem dieser Brief erzeugt wurde“ statt „am Head“.** Das Skript liest die Instructions aus der Git-Wurzel, nicht aus dem Head-Commit; die Aussage bleibt damit wahr.
- **„wird nie automatisch geladen“ ohne Agentennamen.** Die Regel bindet sich nicht an eine Harness-Eigenheit (`agent-config.instructions.md`).
- **Text als Konstante.** Der Einleitungstext steht in `RULES_INTRO`, damit `rules_section()` kurz bleibt und kein langes Literal mehrfach entsteht.
- **ADDED statt MODIFIED.** „Regelabdeckung des unabhängigen Reviews“ und „Review-Brief per Skript“ kämen mit dem Zusatz über 500 Zeichen; die neue Pflicht wird eine eigene Anforderung.
- **Test über `main(argv)` im Testprozess.** Der neue Test nutzt den Helfer `brief()`, damit das Coverage-Gate die geänderten Zeilen erfasst.

- **Vermerkte Einstiegsdateien ausgenommen.** Fehlende optionale Einstiegsdateien (`AGENTS.md`) stehen mit „fehlt (geprüft)“ in derselben Liste; die Existenzaussage gilt nur für Pfade ohne diesen Vermerk, damit der Brief sich nicht widerspricht.

## Risiken

Keine nennenswerten; reine Textänderung im erzeugten Brief.
