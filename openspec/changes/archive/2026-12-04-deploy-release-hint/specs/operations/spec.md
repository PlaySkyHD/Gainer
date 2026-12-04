## ADDED Requirements

### Requirement: Manueller Deploy zeigt den Abgleich mit dem letzten Release
Ein direkt gestarteter `Deploy production`-Lauf SHALL nach der Revisionsprüfung in der Job-Zusammenfassung angeben, ob die deployte SHA dem Commit des letzten veröffentlichten Release entspricht. Bei Abweichung oder fehlgeschlagenem Abgleich SHALL er zusätzlich eine Warnung ausgeben. Der Hinweis SHALL den Deploy nie fehlschlagen lassen. Ein Aufruf aus dem Workflow `Release` SHALL keinen Hinweis schreiben.

#### Scenario: Deploy entspricht dem letzten Release
- **WHEN** `Deploy production` direkt mit der SHA gestartet wird, auf die der Tag des letzten veröffentlichten Release zeigt
- **THEN** nennt die Job-Zusammenfassung, dass der Deploy diesem Release entspricht, und es gibt keine Warnung

#### Scenario: Deploy weicht vom letzten Release ab
- **WHEN** `Deploy production` direkt mit einer anderen SHA gestartet wird
- **THEN** nennen Job-Zusammenfassung und Warnung den Tag des letzten Release und dessen kurze SHA, und der Deploy läuft weiter

#### Scenario: Noch kein veröffentlichtes Release
- **WHEN** die GitHub-API für das letzte Release 404 meldet
- **THEN** nennt die Job-Zusammenfassung, dass es noch kein veröffentlichtes Release gibt, und der Deploy läuft weiter

#### Scenario: Abgleich nicht möglich
- **WHEN** eine API-Anfrage fehlschlägt oder Repository oder SHA ungültig sind
- **THEN** nennen Job-Zusammenfassung und Warnung, dass der Abgleich nicht möglich war, und der Deploy läuft weiter

#### Scenario: Aufruf aus Release
- **WHEN** der Workflow `Release` `deploy.yml` aufruft
- **THEN** läuft der Hinweisschritt nicht
