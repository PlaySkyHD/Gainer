# Tasks

## 1. Aufräumen im Deploy

- [x] 1.1 In `deploy/scripts/deploy-release.sh` eine Funktion ergänzen, die nach `trap - ERR` die Tags `<namespace>/gainer-*` außer aktuellen und vorherigen (Env-Datei, Env-Sicherung, `sha-<vorheriges Release>`) ohne `-f` entfernt und Fehler als `WARNING` meldet. Prüfung: Tests aus 1.2, `bash -n`, `shellcheck`.
- [x] 1.2 In `scripts/Test-DeployReleasePreMigration.sh` den `docker`-Stub um `image ls`/`image rm` erweitern und Fälle ergänzen: Erfolg entfernt nur `sha-older` der vier Repositories; `image rm` scheitert mit Exit 0 und `WARNING`; Health-Check scheitert ohne `image rm`. Bestehende Fälle bleiben grün. Prüfung: `bash scripts/Test-DeployReleasePreMigration.sh`.

## 2. Runbook und Prüfungen

- [x] 2.1 `deploy/RUNBOOK.md`: Aufbewahrung (aktuell und vorherig), Rollback-Folgen und Abschnitt „Platte voll“ ohne `--volumes`. Prüfung: `git grep -n -e '--volumes' -e 'volume prune' -e 'down -v' -- deploy/scripts` leer, Lesen des Abschnitts.
- [x] 2.2 `openspec validate prune-release-images --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
