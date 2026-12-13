# Design

## Context

`required_instructions` wertet `frontmatter_paths(...) is None` als „gilt immer“. Die Funktion setzt `globs = []` nur bei einer Zeile, die genau `paths:` lautet, und sammelt danach Listeneinträge. `paths: [...]` passt auf keine der beiden Formen und bleibt `None`.

## Goals / Non-Goals

**Goals:** Inline- und Block-Liste gleich behandeln; jede andere Form von `paths:` laut ablehnen statt still als „gilt immer“ zu werten; die echten Instructions und ihre Symlinks unter Test stellen.

**Non-Goals:** eine YAML-Bibliothek, Globs mit Komma, Änderungen an Instructions oder Claude-Code-Ladelogik.

## Decisions

- **Eigener Parser statt YAML-Bibliothek.** Zwei Formen rechtfertigen keine neue Abhängigkeit im Skill-Skript.
- **Regex `PATHS_KEY = re.compile(r"paths:(.*)")` auf der gestrippten Zeile, Rest per `strip`.** Keine benachbarten Quantoren (Sonar S8786/S6019); die Inline-Liste wird über `startswith("[")`/`endswith("]")` erkannt und per `split(",")` zerlegt, jeder Wert mit `strip().strip("\"'")` bereinigt.
- **Ungültiger Wert ist ein Fehler, keine Pflicht-Instruction.** `frontmatter_paths` wirft `BriefError("unsupported paths: value ...")`; `required_instructions` ergänzt den Dateinamen. Verworfen: stilles `None` (Ursache des Bugs) oder Ignorieren (würde die Instruction nie verlangen).
- **Symlink-Prüfung im Test statt im Skript.** Sie sichert die Konvention aus `agent-config.instructions.md`; der Brief braucht sie zur Laufzeit nicht.

## Risks / Trade-offs

- Eine künftige Instruction mit Komma im Glob würde falsch zerlegt → in Non-Goals dokumentiert; der Test über echte Instructions zeigt nur nicht leere Listen, kein Fehlalarm für diese Form.
