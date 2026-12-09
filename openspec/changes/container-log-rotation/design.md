# Design

## Kontext

Die fünf Services in `deploy/compose.yaml` haben keinen `logging`-Schlüssel; das Repo liefert keine `/etc/docker/daemon.json` aus. Es gilt der Daemon-Standard `json-file` ohne Begrenzung. `scripts/Test-DeploymentTopology.ps1` rendert in CI (`ci.yml`) `docker compose --profile operations config --format json` und prüft daran die Topologie.

## Entscheidungen

- **Erweiterung `x-logging` mit YAML-Anker** (`&default_logging`), an jedem Service `logging: *default_logging`. Compose löst den Anker auf; `docker inspect … .HostConfig.LogConfig` zeigt danach `{"Type":"json-file","Config":{"max-file":"5","max-size":"10m"}}` (im Refinement mit Docker 29.9.1 / Compose v5.6.0 geprüft).
- **Obergrenze 10 MB × 5 Dateien** = 50 MB je Container, bei fünf Containern höchstens 250 MB. Genug Verlauf für Diagnose nach einem Vorfall.
- **`json-file` bleibt**, damit `docker compose logs` und vertraute Werkzeuge unverändert funktionieren.
- **Prüfung im gerenderten Modell:** Das Topologie-Skript iteriert über alle Services (einschließlich Profil `operations`) und verlangt `logging.driver = json-file` sowie nicht leere `options.max-size` und `options.max-file`. So fällt auch ein neuer Service ohne Anker auf.

## Verworfen

- Treiber `local`: anderes Format, kein Mehrwert hier.
- Globale `daemon.json`: Host-Konfiguration außerhalb des Repos, betrifft fremde Container.

## Risiken

- Eine geänderte Logging-Konfiguration erstellt Container bei `up -d` neu. Der erste Deploy danach startet daher auch `postgres` kurz neu; Health-Check und Rollback des Deploys sichern das ab. RUNBOOK nennt das.
