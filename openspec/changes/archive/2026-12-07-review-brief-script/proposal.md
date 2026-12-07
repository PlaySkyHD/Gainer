# Proposal

## Why

In PR #735 schrieb der Agent vier Review-Briefs für `delegate_task` von Hand. Jeder wiederholte Pflichtpfade, Dateiliste, Basis, Head und den Pfad der OpenSpec-CLI. Der Folgebrief am Head `4c320b3d` verlangte nur „Gesamtdiff kurz gegenlesen“, der Reviewer las nur den neuen Commit, und eine zweite Runde am selben Head war nötig. In PR #737 las der Reviewer trotz Hinweis auf den vollständigen Diff nur eine von sieben Dateien und übernahm die übrigen aus der Vorrunde an einem anderen Head. Ursache: `code-review/SKILL.md` beschreibt die Pflichtteile, aber die Pflichtpfade entstehen erst durch Abgleich der `paths:`-Globs unter `.agents/instructions/` mit den geänderten Dateien. Es gibt keine gepflegte Quelle für den Brief (Issue #736).

## What Changes

- Neues Skript `.agents/skills/code-review/scripts/review_brief.py` (nur Standardbibliothek): löst `--base` und `--head` über stdin zu SHAs auf, liest `git diff --name-only`, gleicht die `paths:`-Globs aller `.agents/instructions/*.instructions.md` ab und gibt einen Markdown-Brief in fester Reihenfolge aus: Ziel mit SHAs, Issue und Level samt Befundgrenze, Pflicht zum vollständigen Diff und zum Lesen jeder Datei am Head, Dateiliste, Pflichtpfade mit Existenzvermerk, OpenSpec-CLI, graphify-Regel, Berichtsformat mit Bestätigung je Datei und je Pflichtpfad, optional bisherige Befunde aus `--prior`.
- `.agents/skills/code-review/SKILL.md`: Schritt 4 nennt den Skriptaufruf, Schritt 6 die Folgerunde mit `--prior`; Frontmatter `direct_scripts` führt das Skript. `layers.json` und `docs/skill-graph.html` werden neu erzeugt.
- Neuer Test `tests/skills/test_review_brief.py`.

Non-Goals: keine Änderung an aufrufenden Skills (`pr-delivery`, `implement-issue`, `full-send`), kein automatisches `delegate_task`, kein Lesen von PR-Titel oder -Body über `gh`, kein gemeinsames Glob-Modul, keine Lockerung der Regel „Belege verschiedener Heads nicht zusammensetzen“.

Security-Auswirkungen: keine Laufzeitwirkung. Das Skript greift nicht aufs Netz zu, übergibt Revisionen nur über stdin an Git (Sonar S8705) und liest `--prior` nur unterhalb von Arbeits- oder Temp-Verzeichnis (S8707). Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reines Agent-Werkzeug, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Review-Brief per Skript“.

## Impact

Betroffen sind `code-review/SKILL.md`, das neue Skript, sein Test und die generierte Skill-Registry. App, Backend, Datenverarbeitung, Privacy-Artefakte und Oberfläche bleiben unverändert.
