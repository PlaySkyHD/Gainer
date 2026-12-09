## ADDED Requirements

### Requirement: Begrenzte Container-Logs
Jeder Service in `deploy/compose.yaml` SHALL den Log-Treiber `json-file` mit `max-size` 10m und `max-file` 5 verwenden, also höchstens 50 MB Logs je Container. Logs SHALL NOT abgeschaltet werden; `docker compose logs` bleibt nutzbar. Die CI-Topologieprüfung SHALL fehlschlagen, wenn ein Service im gerenderten Compose-Modell keine solche Rotation hat.

#### Scenario: Alle Services rotieren ihre Logs
- **GIVEN** das gerenderte Compose-Modell mit Profil `operations`
- **WHEN** die Topologieprüfung läuft
- **THEN** hat jeder Service Treiber `json-file`, `max-size` 10m und `max-file` 5, und die Prüfung ist grün

#### Scenario: Neuer Service ohne Rotation
- **GIVEN** ein Service in `deploy/compose.yaml` ohne `logging`
- **WHEN** die Topologieprüfung läuft
- **THEN** schlägt sie fehl und nennt den Service
