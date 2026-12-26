## ADDED Requirements

### Requirement: Lesen in Teilen im Review-Brief
Der Review-Brief SHALL verlangen, Diff und Dateien in Teilen von höchstens 20.000 Bytes zu lesen, den Diff je Datei und nie alles in einem Befehl, gekürzte oder ausgelagerte Ausgaben nachzulesen und eine Datei erst als gelesen zu werten, wenn jeder Teil ungekürzt vorlag. Der Diff-Befehl SHALL die SHAs der Runde enthalten: Basis und Head, in der Fix-Nachprüfung Vor-Head und Head, in der Merge-Nachprüfung den Remerge-Diff des Heads.

#### Scenario: Volle Runde
- **GIVEN** eine Basis und ein Head
- **WHEN** der Agent den Brief einer vollen Runde erzeugt
- **THEN** nennt der Abschnitt „Review-Scope“ die Grenze von 20.000 Bytes und `git diff <basis-sha> <head-sha> -- <datei>` mit eingesetzten SHAs

#### Scenario: Fix- oder Merge-Nachprüfung
- **GIVEN** eine gültige Fix- oder Merge-Nachprüfung
- **WHEN** der Agent den Brief erzeugt
- **THEN** steht dieselbe Vorgabe im Auftrag der Nachprüfung, mit dem Diff Vor-Head..Head beziehungsweise `git show --remerge-diff <head-sha>`
