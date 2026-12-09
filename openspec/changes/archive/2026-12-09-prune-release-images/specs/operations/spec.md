## ADDED Requirements

### Requirement: Alte Release-Images nach dem Deploy entfernen
Nach erfolgreichem Health-Check und Umschalten von `current` SHALL `deploy-release.sh` alle Tags der Repositories `<namespace>/gainer-*` mit `docker image rm` ohne `-f` entfernen, die weder zum aktuellen noch zum vorherigen Release gehören. Es SHALL keine Volumes, keine fremden Repositories und kein globales Prune anfassen. Ein Fehler beim Entfernen SHALL nur eine Warnung ins Log schreiben; der Deploy bleibt erfolgreich. Im Rollback SHALL nichts entfernt werden.

#### Scenario: Erfolgreicher Deploy entfernt alte Tags
- **GIVEN** lokal liegen die Gainer-Tags des aktuellen, des vorherigen und eines älteren Release sowie ein Tag eines fremden Repositorys
- **WHEN** `deploy-release.sh` erfolgreich endet
- **THEN** entfernt es nur die Tags des älteren Release aller Gainer-Repositories und behält aktuelle, vorherige und fremde Tags.

#### Scenario: Entfernen scheitert
- **GIVEN** `docker image rm` scheitert für einen alten Tag
- **WHEN** `deploy-release.sh` nach erfolgreichem Health-Check aufräumt
- **THEN** steht eine `WARNING`-Zeile mit dem Tag im Log, und das Skript endet mit Exit 0.

#### Scenario: Gescheiterter Deploy räumt nicht auf
- **GIVEN** der Health-Check des neuen Release scheitert
- **WHEN** `deploy-release.sh` die vorherige Version wieder startet
- **THEN** wird kein Image entfernt.
