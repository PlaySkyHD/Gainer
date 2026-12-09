# Design

## Kontext

`deploy-release.sh` setzt je Deploy die Tags `sha-<release>` für vier Gainer-Images in `/etc/gainer/deployment.env` und zieht sie. Leser der Image-Referenzen sind die Env-Datei, `rollback()` (über die Env-Sicherung, also die Tags des vorherigen Release), der Backup-Timer und das manuelle Backup (`GAINER_BACKUP_IMAGE`).

## Entscheidungen

- **Aufräumen am Ende von `deploy-release.sh`**, nach `trap - ERR` und dem Umschalten von `current`. Damit läuft es nur nach erfolgreichem Health-Check und nie im Rollback.
- **Behalten:** alle Tags, die in der neuen Env-Datei oder der Env-Sicherung des vorherigen Stands als `GAINER_*_IMAGE` stehen, sowie `sha-<basename vorheriges Release>`. Die Env-Werte decken auch abweichende Tags (Modus `local`, eigener `image_tag`) ab; der Release-Tag deckt eine Env-Datei ohne Image-Zeilen ab. Die Env-Sicherung wird dafür vor ihrem Löschen gelesen.
- **Kandidaten:** `docker image ls --filter "reference=<namespace>/gainer-*" --format '{{.Repository}}:{{.Tag}}'` ohne `<none>` und ohne behaltene Tags. Der Filter wurde mit Docker 29.9.1 geprüft: `gainer-*` trifft nur die Gainer-Repositories des Namespace, nicht `<namespace>/other`.
- **Entfernen:** je Kandidat `docker image rm <ref>` ohne `-f`. `rm` eines Tags bei mehrfach getaggtem Image entfernt nur den Tag, auch wenn ein Container das Image nutzt; deshalb stehen die behaltenen Tags nie in der Liste. Ein Fehler ergibt `WARNING: could not remove image <ref>.` und der Deploy endet mit Exit 0. Scheitert schon die Liste, gibt es eine Warnung und kein Entfernen.

## Verworfen

- `docker image prune --filter until=…`: filtert nach dem Erstellungszeitpunkt des Images, nicht nach dem Pull. Frisch deployte Images können älter wirken und würden entfernt.
- Globales `docker image prune -a`: entfernt auch Images anderer Projekte auf dem Host.
- Aufräumen im Workflow `deploy.yml`: der Workflow kennt Env-Sicherung und vorheriges Release nicht; das Skript schon.

## Risiken

- Ein manueller Rollback um zwei oder mehr Releases braucht einen Pull aus GHCR. Das RUNBOOK nennt das.
