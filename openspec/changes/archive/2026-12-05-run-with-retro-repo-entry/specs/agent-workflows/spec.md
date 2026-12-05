## ADDED Requirements

### Requirement: Repository-Einstieg in run-with-retro
`run-with-retro` SHALL vor dem Aufruf des Zielskills die vorhandenen Repository-Einstiegsdateien prüfen und neben automatisch geladenen Anweisungen die vorhandene `CLAUDE.md` lesen. Eine fehlende `AGENTS.md` SHALL diese Prüfung nicht ersetzen. Der Agent SHALL nur existierende Dateien laden, bereits gelesene oder automatisch geladene Fassungen wiederverwenden und keine zusätzliche Root-Datei oder Regelkopie anlegen.

#### Scenario: Repository mit CLAUDE.md ohne AGENTS.md
- **GIVEN** ein Repository mit `CLAUDE.md` im Root und ohne `AGENTS.md`
- **WHEN** ein Agent über `run-with-retro` einen fachlichen Skill ausführt
- **THEN** liest er die vorhandene `CLAUDE.md` vor fachlichen Aktionen, wertet die fehlende `AGENTS.md` nicht als fehlenden Einstieg und legt keine neue Einstiegsdatei an

#### Scenario: Einstieg bereits automatisch geladen
- **GIVEN** die Laufzeit hat `CLAUDE.md` bereits automatisch in den Kontext geladen
- **WHEN** der Agent den Repository-Einstieg prüft
- **THEN** verwendet er die geladene Fassung, ohne die Datei erneut zu lesen
