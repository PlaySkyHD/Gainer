## ADDED Requirements

### Requirement: Archiv-Revert nach Union-Merge bereinigt Hauptspecs
Nach dem `git revert` eines Archiv-Commits SHALL `implement-issue` `git diff --exit-code origin/main...HEAD -- openspec/specs` ausführen. Bei Exit 1 (`merge=union` hat nach einem Main-Merge Eigenes behalten) SHALL es bei leerem `git status --porcelain -- openspec/specs` die Specs aus `git merge-base origin/main HEAD` wiederherstellen und vor dem Push per Amend in den Revert-Commit aufnehmen, sonst anhalten. Andere Exit-Codes als 0 oder 1 SHALL es als unbekannt werten, nicht als leer.

#### Scenario: Revert ohne vorherigen Main-Merge
- **GIVEN** zwischen Archiv-Commit und Revert liegt kein Main-Merge
- **WHEN** `implement-issue` nach dem Revert die Prüfung ausführt
- **THEN** endet sie mit Exit 0, und es ist keine Nacharbeit nötig

#### Scenario: Revert nach Main-Merge lässt Anforderung stehen
- **GIVEN** nach dem Archiv-Commit wurde main mit einer Änderung am Ende derselben Hauptspec gemergt, der Revert behält die eigene Anforderung, und `openspec/specs` hat keine uncommitteten Änderungen
- **WHEN** `implement-issue` nach dem Revert die Prüfung ausführt
- **THEN** endet sie mit Exit 1, `openspec/specs` wird aus der Merge-Base wiederhergestellt und per Amend in den Revert-Commit aufgenommen, und die Prüfung endet danach mit Exit 0

#### Scenario: Basis nicht auflösbar
- **GIVEN** `origin/main` ist nicht auflösbar
- **WHEN** `implement-issue` die Prüfung ausführt
- **THEN** endet sie mit Exit 128, das Ergebnis gilt als unbekannt, und es wird nicht als leer weitergearbeitet

### Requirement: Bereinigung nach Main-Merge im Merge-Commit
Bereinigt der Agent nach einem lokalen Main-Merge Hauptspecs, etwa doppelte Zeilen oder von `spec-blank-lines` gemeldete Leerzeilen, SHALL er die Bereinigung vor dem Push per `git commit --amend --no-edit` in den Merge-Commit aufnehmen, damit der Head ein Merge mit den Eltern Vor-Head und Basis bleibt und `review_brief.py --merge-of` die Merge-Nachprüfung statt der vollen Runde erzeugt. `batch-delivery.md` SHALL das im Absatz zu `merge=union` festlegen.

#### Scenario: Leerzeilen-Fix per Amend
- **GIVEN** `spec-blank-lines` meldet nach einem Main-Merge eine fehlende Leerzeile in einer Hauptspec
- **WHEN** der Agent sie behebt und per Amend in den Merge-Commit aufnimmt
- **THEN** erzeugt `review_brief.py --merge-of` „## Merge-Nachprüfung“, und die bereinigte Datei steht im Delta-Scope

#### Scenario: Fix als eigener Commit
- **GIVEN** der Agent hält dieselbe Bereinigung als eigenen Commit nach dem Merge fest
- **WHEN** `review_brief.py --merge-of` den Brief erzeugt
- **THEN** meldet er „Merge-Nachprüfung nicht möglich: Head ist kein Merge-Commit mit zwei Eltern“, und es folgt die volle Runde
