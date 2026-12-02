# Skills pflegen

Fachliche Einstiege gemäß [domain-completion.md](domain-completion.md) über den L5-Abschlussablauf mit Retro ausführen. Empfehlungen für den nächsten fachlichen Schritt sind keine automatischen Skill- oder Session-Aufrufe.

Lies [architecture.md](architecture.md), bevor du Skills erstellst, änderst oder aus dieser Landschaft aufrufst. Die Regeln gelten für alle Skills in diesem Verzeichnis.

Nur registrierte, strikt tiefere Schichten dürfen aufgerufen werden; L1 ruft keine Skills auf. Pflege metadata.layer sowie die getrennten Listen metadata.direct_skills und metadata.direct_scripts im Skill-Frontmatter. Deklariere nur direkte Aufrufe und regeneriere layers.json mit `python3 scripts/check_skill_layers.py --write-registry`; das Manifest nicht von Hand bearbeiten. Verwende lokale SKILL.md-Links für Skill-Aufrufe; reine Hinweise auf den nächsten Nutzerauftrag sind keine Aufrufe. Keine Skills als Referenz laden, um die Regel zu umgehen.

Erhalte eigenständige Aufträge und bereits erteilte Nutzerautorisierung. Nach Metadaten-/Vorlagenänderungen mit `python3 scripts/check_skill_layers.py --write-registry` Manifest und `docs/skill-graph.html` gemeinsam regenerieren; beide Dateien nicht von Hand bearbeiten. Danach `python3 scripts/check_skill_layers.py` aus dem Repository-Root ausführen. Quelle ist .agents, Claude erhält Symlinks.
