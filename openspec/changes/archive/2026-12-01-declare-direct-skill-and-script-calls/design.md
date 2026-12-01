## Context
layers.json und check_skill_layers.py prüfen bereits Schichten, lokale Skill-Links und Claude-Aliase. Die neue Quelle liegt in jedem SKILL.md, damit Skill und Abhängigkeiten gemeinsam gepflegt werden.

## Goals / Non-Goals
Getrennte direkte Skill- und Skriptkanten, reproduzierbarer Export und driftfreies kompatibles Manifest. Keine Rekonstruktion tatsächlicher Laufzeitpfade, CLI-Tools oder importierter Skripte.

## Decisions
- metadata.direct_skills und metadata.direct_scripts sind explizite JSON-kompatible YAML-Flow-Listen. Auch leere Listen sind Pflicht. Das begrenzte Format lässt sich mit der Python-Standardbibliothek lesen; keine zusätzliche YAML-Dependency.
- Skripte sind eindeutige Repository-relative Einstiegspfade, keine Argumente, Globs, absoluten oder externen Pfade. Existenz und Auflösung innerhalb des Repository werden geprüft.
- Das bestehende Prüfskript bündelt Validierung, Manifest-Erzeugung und JSON-/Mermaid-Ausgabe. Sortierte Knoten und Kanten ohne Zeitstempel ergeben identische Bytes bei identischen Metadaten.
- Die CLI bindet ihre Repository-Wurzel an den Speicherort der eigenen Skriptdatei, statt LLM-gelieferte Zielverzeichnisse anzunehmen. Bibliotheksfunktionen bleiben für isolierte Tests mit expliziter Wurzel wiederverwendbar. CLI-Tests kopieren das Skript in das Fixture-Repository und prüfen, dass ein fremdes Ziel weder gewählt noch überschrieben werden kann.
- layers.json bleibt als generierte kompatible Sicht erhalten. CI lehnt Abweichungen ab. Exporte enthalten ausschließlich deklarierte direkte Kanten und getrennte Knotentypen.
- Die günstige Skill-Prüfung läuft ohne Pfadfilter für alle PRs nach main und alle main-Pushes. Damit werden auch gelöschte oder umbenannte deklarierte Skripte außerhalb des Skill-Verzeichnisses zuverlässig erkannt; neue Skriptziele brauchen keine manuelle Trigger-Erweiterung.

## Risks / Trade-offs
Deklarationen dokumentieren mögliche direkte Aufrufe einschließlich Bedingungen/Fallbacks, keine ausgeführten Calls. Die Prüfung findet ungültige deklarierte Ziele und lokale Skill-Links, kann aber nicht jeden natürlichsprachlichen Skriptauftrag beweisen. Bei der Migration direkte Einstiegspunkte aus den bestehenden Skills manuell zuordnen.
