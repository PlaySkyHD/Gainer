## ADDED Requirements

### Requirement: Ursache einer gescheiterten manuellen Issue-Verknüpfung
Scheitert in `issue_linkage.py link` die Verifikation der manuellen Verknüpfung, SHALL das Skript die schließenden Referenzen des PRs ohne `userLinkedOnly` abfragen. Enthält diese Liste das Issue, SHALL die Fehlermeldung nennen, dass der PR-Body das Issue per Schlüsselwort schließt, und `Issue: #<n>` als Ersatz vorschlagen. Ohne Treffer bleibt die bisherige Meldung. Der Exit-Code bleibt 1.

#### Scenario: Schlüsselwort im Body verhindert die manuelle Verknüpfung
- **GIVEN** der PR-Body enthält `Closes #<n>` und die Mutation wird nicht als manuelle Verknüpfung sichtbar
- **WHEN** `issue_linkage.py link` für dieses Issue läuft
- **THEN** endet es mit Exit 1 und einer Meldung, die `Issue: #<n>` als Ersatz nennt

#### Scenario: Ohne Schlüsselwort bleibt die Meldung
- **GIVEN** die Verifikation scheitert und die ungefilterte Liste enthält das Issue nicht
- **WHEN** `issue_linkage.py link` läuft
- **THEN** endet es mit Exit 1 und der Meldung „Manual Development linkage was not verified“
