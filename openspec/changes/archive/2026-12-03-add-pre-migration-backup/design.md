## Context

Der Migrator läuft beim `up` als Abhängigkeit der API (`service_completed_successfully`). Bisher gab es nur einen Modus: migrieren, danach den Stand prüfen. Backups laufen täglich per systemd-Timer gegen einen S3-Bucket (Backblaze B2).

## Decisions

- **Backup nur bei ausstehenden Migrationen.** Reine Code-Deploys bleiben ohne zusätzliche Wartezeit. Entscheidung des Nutzers vom 02.12.2026.
- **Prüfung mit dem neuen Image.** `docker compose run --rm migrator --check-pending` nutzt das gerade gezogene Image. Es kennt also genau die Migrationen, die `up` anwenden würde. Die Logik liegt in `PendingMigrationCheck` (Infrastructure), damit der Integrationstest sie ohne Prozessaufruf abdeckt. `Program.cs` entfernt den Schalter vor dem Host-Bau, weil der Kommandozeilen-Provider keinen Schalter ohne Wert verarbeitet. Im Prüfmodus gehen Logs nach stderr, damit stdout nur IDs enthält.
- **Exit 3 statt 1 für „ausstehend“.** Ein Fehler (keine Verbindung, Ausnahme) endet mit einem anderen Code und bricht den Deploy ab. Er wird nie als „nichts ausstehend“ gelesen.
- **Fehler bricht ab.** Ein gescheitertes Backup beendet den Deploy, bevor sich etwas ändert. Der Notfall-Schalter steht bewusst nur in der Env-Datei auf dem VPS und muss danach wieder entfernt werden.
- **Normale Retention.** Der Tag `pre-migration` kommt zusätzlich zu `gainer-vps`. `forget` filtert weiter auf `gainer-vps`, also gilt für Vor-Migrations-Snapshots die normale Aufbewahrung. Verworfen: `--keep-tag pre-migration`, das würde unbegrenzt wachsen.
- **`--retry-lock 10m`.** Timer und Deploy-Backup können gleichzeitig laufen. Auch die Repository-Prüfung vor `restic init` wartet; sonst hielte sie ein gesperrtes Repository für fehlend (Review-Befund).
- **Kontrollflusstest ohne echte Infrastruktur.** `deploy-release.sh` arbeitet auf festen Host-Pfaden. Der Test führt es deshalb in einem Wegwerf-Container mit `docker`- und `curl`-Stubs aus. Das Produktionsskript bekommt so keine zusätzlichen Pfad-Variablen.

## Risks

- Ein Deploy mit Migration dauert um Dump und Upload länger. Deshalb steigt der Job-Timeout auf 30 Minuten.
- Ein Job-Timeout während des Backups löst kein Zurückrollen aus. Das war schon vorher so und liegt außerhalb des Umfangs.
