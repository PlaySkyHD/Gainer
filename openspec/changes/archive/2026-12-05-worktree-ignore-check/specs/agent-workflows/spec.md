## ADDED Requirements

### Requirement: Worktree-Ziel im Repository nur ignoriert
Der Worktree-Helfer SHALL ein Ziel innerhalb der Git-Wurzel nur anlegen, wenn `git check-ignore --no-index` dessen aufgelösten relativen Pfad über stdin mit Exit 0 bestätigt. Die Prüfung SHALL vor dem Fetch erfolgen. Jedes andere Ergebnis, ein Timeout oder fehlendes Git MUST abbrechen, ohne Fetch, Branch oder Ziel anzulegen. Externe Ziele SHALL ohne diese Prüfung angelegt werden.

#### Scenario: Unignoriertes Ziel im Repository
- **GIVEN** ein Nutzercheckout mit lokalen Änderungen und einem Ziel unter `.worktrees/`, das keine Ignore-Regel abdeckt
- **WHEN** der Helfer aufgerufen wird
- **THEN** endet die CLI mit Exit 1 und „must be git-ignored“, ohne Fetch, Branch oder Ziel; Status und Nutzeränderungen bleiben unverändert.

#### Scenario: Ignoriertes oder externes Ziel
- **GIVEN** das Ziel liegt unter einer ignorierten Regel, auch mit Leerzeichen im Pfad oder über einen Symlink aufgelöst, oder außerhalb des Repositorys
- **WHEN** der Helfer aufgerufen wird
- **THEN** legt er den Worktree vom frisch geholten origin/main an.

#### Scenario: Werkzeugfehler bei der Ignore-Prüfung
- **GIVEN** `git check-ignore` endet mit Code 128 oder überschreitet das Timeout
- **WHEN** der Helfer ein internes Ziel prüft
- **THEN** bricht er vor dem Fetch ab und weist den Fehler als Werkzeugfehler aus.
