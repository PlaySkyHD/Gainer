## ADDED Requirements

### Requirement: Edge leitet Teilen-Seiten ohne Zugriffsprotokoll weiter

Der Edge-Caddy SHALL `/s/*` mit denselben weitergeleiteten Headern wie `/api/v1/*` an die API leiten und MUST für diese Route `log_skip` setzen, damit kein Zugriffsprotokoll Tokens enthält. Das RUNBOOK MUST nennen, dass ein protokollierender Host-Caddy für `/s/*` ebenfalls `log_skip` braucht. `caddy validate` mit dem Image aus `deploy/Dockerfile.edge` MUST grün sein.

#### Scenario: Konfiguration gültig
- **WHEN** `docker run --rm --network none -v "$PWD/deploy/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2.11.9-alpine caddy validate --config /etc/caddy/Caddyfile` läuft
- **THEN** meldet Caddy „Valid configuration“ und `caddy adapt` zeigt für die Route `/s/*` `"log_skip": true`
