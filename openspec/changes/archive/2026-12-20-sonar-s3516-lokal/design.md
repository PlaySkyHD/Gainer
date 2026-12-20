# Design

## Context

`scripts/check_sonar_python.py` bildet einzelne SonarPython-Regeln per `ast` nach (S5778, S3358, S5899, S7494) und läuft in `scripts/lint.sh` als Schritt `sonar-python`. SonarPython `InvariantReturnCheck` (S3516) arbeitet auf dem Kontrollflussgraphen: Es sammelt die erreichbaren Vorgänger des End-Blocks. Meldung nur, wenn es mindestens zwei sind, jeder mit einer `return`-Anweisung endet, keiner `return` ohne Wert oder `return None` ist und alle Ausdrücke denselben Wert haben (gleicher Literaltext, `True`/`False`, dasselbe Symbol mit derselben eindeutigen Bindung, unäre und binäre Ausdrücke daraus).

## Goals / Non-Goals

**Goals:** den beobachteten Fall (`missing()` in `93735dc0:scripts/apple_doc.py`) lokal melden, ohne Fehlalarme auf `git ls-files '*.py'`.

**Non-Goals:** Kontrollflussgraph, Symbolbindungen, binäre Ausdrücke, unerreichbarer Code.

## Decisions

- **Engere Annäherung.** Je `FunctionDef`/`AsyncFunctionDef` die `Return`-Knoten des eigenen Rumpfs über eine iterative Arbeitsliste sammeln (S2190), ohne verschachtelte Funktionen, Lambdas und Klassen. Melden nur, wenn es mindestens zwei sind, die letzte Anweisung des Rumpfs ein `return` ist, jeder einen Wert hat und alle Werte dasselbe Literal sind.
- **Abweichung vom Issue-Vorschlag: `raise` schließt aus.** Der Vorschlag ließ als letzte Anweisung auch `raise` zu. In Sonar führt ein `raise` außerhalb eines `try` direkt zum End-Block; dieser Ausgang endet nicht mit `return`, also meldet Sonar die Funktion nicht. Auch ein `raise` innerhalb eines `try` kann den End-Block erreichen. Damit die Prüfung sicher enger bleibt, meldet sie keine Funktion, deren eigener Rumpf ein `raise` enthält, und verlangt `return` als letzte Anweisung.
- **Literalgleichheit.** Ein Wert zählt, wenn er ein Zahl-, String-, Bytes- oder Bool-Literal ist (`ast.Constant` ohne `None` und Ellipsis), auch unter einem unären Operator (`-`, `+`, `~`, `not`). Gleich heißt: gleicher Operator und gleicher Quelltext des Literals (`ast.get_source_segment`), denn Sonar vergleicht Tokens; `0x10` und `0o20` oder `'a'` und `"a"` sind verschieden. Ellipsis meldet Sonar nie. Namen, f-Strings, Tupel und andere Ausdrücke gelten als verschieden. Nachgeführt nach Review-Runde 1, das zuvor Wert, Typ und Länge des Quelltexts verglich.
- **Meldung:** `<datei>:<zeile>: function always returns the same value (python:S3516)` mit der Zeile der `def`, wie Sonar am Funktionsnamen.

## Risks / Trade-offs

- Sonar meldet weitere Fälle (Variablen mit eindeutiger Bindung, Funktionen mit `if/else` am Ende, unerreichbare Returns), die lokal unentdeckt bleiben. Das ist gewollt; die Instruction nennt die Regel weiter mit Abhilfe.
- Unerreichbare Returns zählt die Prüfung mit. Bei ausschließlich gleichen Werten ist ein solcher Code ohnehin ein Befund für Ruff oder Review.
