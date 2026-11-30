# Tasks

## 1. Sync

- [x] 1.1 Wächter in `SyncMutationProcessor.StaleBaseVersionAsync`: Version nur bei eigenen Versionen über der Basis. Prüfung: Integrationstests für verlorene Antwort (Version genannt) und Serveränderung (keine Version).
- [x] 1.2 Protokoll 6 in `SyncProtocol`, `SyncResourceProtocol` und `nativeSyncProtocolVersion`; Apps mit Protokoll 5 bleiben zugelassen. Prüfung: Sync-Integrationstests grün.
- [x] 1.3 App: Drei-Wege-Merge fremder Änderungen in `_applyUpsert` mit generischen Regeln, Zähler für Wasser und Normalisierung über das Domänenmodell; wartende Einträge und Konflikt ersetzen, zweite Senderunde. Prüfung: Unit-Tests je Regel, Sync-Test „Push, Ablehnung, Pull, Push ohne Konflikt“.

## 2. Schreibrecht

- [x] 2.1 Scopes `gainer:read`/`gainer:write`, Häkchen auf der Freigabeseite, Recht durch Code, Session (`ConnectorCanWrite`, Migration), Refresh und Token-Claim; Token-Antwort und Metadaten nennen Scopes.
- [x] 2.2 Request-Filter: Schreib-Tools nur mit Schreibrecht in `tools/list` und `tools/call`.
- [x] 2.3 `canWrite` an `GET /api/v1/auth/connectors`; App zeigt „darf eintragen“ und passt die Anleitung an.

## 3. Schreiben

- [x] 3.1 `IConnectorWriter` mit Sperre, Gerätewechsel- und Protokollprüfung, Handler mit `ChangeCollector`, Batch ohne Ursprungsmutation.
- [x] 3.2 Bestätigung per MRTR-Elicitation oder Vorschau mit Token; Deduplizierung anhängender Aufrufe.
- [x] 3.3 Tools `search_foods`, `get_food_by_barcode`, `list_recent_foods`.
- [x] 3.4 Ernährungs-Tools `log_food`, `update_nutrition_entry`, `delete_nutrition_entry`, `set_day_kind`, `apply_day_template`, `save_day_template`, `delete_day_template`, `save_saved_meal`, `archive_saved_meal`, `set_nutrition_targets`.
- [x] 3.5 `log_water`, `save_check_in`, `set_body_goal`, `update_strava_settings`.
- [x] 3.6 Server-Anweisungen und Skill `fitness-data-principles` für das Schreiben anpassen.

## 4. Tests und Abschluss

- [x] 4.1 `ConnectorFlowTests` mit zwei Nutzern: Scope und Sichtbarkeit, jedes Schreib-Tool, fremde IDs, Bestätigung in beiden Wegen, Deduplizierung, Gerätewechsel, alte App.
- [x] 4.2 OpenAPI-Vertrag aktualisieren, `dotnet format`, `flutter analyze`, betroffene Flutter-Tests.
- [x] 4.3 `openspec validate add-mcp-write-tools --strict`, archivieren, `openspec validate --specs --strict`.
