## ADDED Requirements

### Requirement: Retro prüft Namen gegen origin/main
`retro` SHALL in einem Befund genannte Namen und Pfade gegen `origin/main` prüfen. Stammen sie aus einem noch offenen PR, SHALL der Issue-Body einen Abschnitt **Abhängigkeit** mit dem PR und dessen Issue enthalten, und retro SHALL nach dem Anlegen über `link-issue-relations` die native Abhängigkeit `blocked-by` auf dieses Issue setzen. Hat der PR kein Issue, SHALL nur der PR genannt werden.

#### Scenario: Befund zu Code aus offenem PR
- **GIVEN** ein Retro-Befund nennt eine Testnaht, die nur im offenen PR #552 zu Issue #551 existiert
- **WHEN** retro das Issue anlegt
- **THEN** nennt der Body unter **Abhängigkeit** PR #552 und Issue #551, und das neue Issue ist nativ `blocked-by` #551

### Requirement: Readiness weist Namen auf origin/main nach
`refine-issue` SHALL im Issue genannte Typen, Member und Pfade auf `origin/main` nachweisen. Fehlen sie, weil sie aus einem offenen PR stammen, SHALL das Ergebnis `blocked-by-dependency` statt `ready` sein; im schreibenden Refinement SHALL die native Abhängigkeit über `link-issue-relations` auf das Issue des PRs gesetzt werden.

#### Scenario: Preflight mit Code aus offenem PR
- **GIVEN** ein Issue beschreibt eine Naht, die auf `origin/main` fehlt und nur im offenen PR #552 existiert
- **WHEN** der Readiness-Preflight läuft
- **THEN** lautet das Ergebnis `blocked-by-dependency`, nicht `ready`

### Requirement: Ausnahme für gestapelte PRs
`deliver-issues` SHALL gestapelte PRs standardmäßig verbieten. Eine Ausnahme SHALL nur in hybrid mit ausdrücklicher Nutzerfreigabe für den konkreten PR und nur per `gh stack link` gelten, nie per bloßem `gh pr create --base <feature-branch>`. Gemergt SHALL erst nach dem Basis-PR werden, wenn die Basis `main` ist. In agentic SHALL es keine Ausnahme geben. `create-pull-request` SHALL nur auf diese Regel verweisen.

#### Scenario: Stapel in agentic
- **GIVEN** ein Issue braucht Code aus einem offenen PR und der Lauf ist agentic
- **WHEN** deliver-issues den PR anlegen würde
- **THEN** legt es keinen gestapelten PR an und das Issue bleibt `blocked-by-dependency`

#### Scenario: Freigegebener Stapel in hybrid
- **GIVEN** der Nutzer gibt in hybrid einen konkreten PR als Stapel frei und `gh stack` ist installiert
- **WHEN** der PR angelegt wird
- **THEN** geschieht das per `gh stack link <basis-pr> <branch>`, und gemergt wird erst nach dem Basis-PR mit Basis `main`
