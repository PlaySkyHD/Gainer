# Proposal

## Why

Ein verbundener Assistent (ChatGPT, Claude) kann Gainer-Daten bisher nur lesen. Der Nutzer möchte alles, was er in der App erfassen kann, auch über den Assistenten eintragen und ändern lassen: „trag 200 g Skyr zum Frühstück ein“, „setz mein Ziel ab Montag auf 2.300 kcal“, „ich wiege heute 81,4 kg“. Version 1 des Connectors schrieb bewusst nichts, weil das Einzelschreiber-Modell des Syncs einen zweiten Schreiber nicht vorsah: Eine Serveränderung, die das Telefon noch nicht gezogen hat, überschrieb die App beim nächsten Senden still (`_rebaseOnServerVersion` hält jede neuere Version für die eigene, deren Antwort verloren ging), und nach dem Pull wurde sie zu einem Konflikt, dessen beide Auflösungen Daten verwerfen.

Diese Änderung macht den Server nach dem Vorbild von Git zu einem zweiten Schreiber: Push nur noch als Fast-Forward, Zusammenführen beim Client mit drei Ständen. Darauf setzen die ersten Schreib-Tools für Ernährung, Wasser, Körper und Strava auf. Training und Übungen folgen im nächsten Change.

## What Changes

- **Schreibrecht als eigener Scope.** Neben `gainer:read` gibt es `gainer:write`. Die Freigabeseite bietet Schreiben als eigenes, anfangs nicht gesetztes Häkchen an, wenn der Assistent es anfragt. Die Session speichert das Recht, das Token trägt es als Claim, die Token-Antwort nennt die gewährten Scopes. Bestehende Verbindungen bleiben lesend. Tokens ohne Schreibrecht sehen keine Schreib-Tools.
- **Kein Force-Push mehr.** Bei `stale_base_version` nennt der Server die aktuelle Version nur noch, wenn alle Versionen seit der Basis vom selben Gerät stammen. Fremde Versionen (Assistent, Muskelkorrektur) überschreibt die App damit nicht mehr beim Senden.
- **Drei-Wege-Merge in der App (Protokoll 6).** Zieht die App eine fremde Änderung einer Ressource, für die sie noch wartende Änderungen hat, führt sie Serverstand vor der Änderung (Basis), eigenen Stand und neuen Serverstand zusammen: je Feld und je Listeneintrag über seine ID, Wassermengen addiert. Nur wenn beide Seiten dasselbe Feld oder denselben Eintrag verschieden geändert haben, bleibt es ein Konflikt.
- **Schreiben nur mit aktueller App.** Ist das Schreibgerät mit einem Protokoll unter 6 registriert, lehnen die Schreib-Tools ab und bitten um ein App-Update. Ohne Schreibgerät dürfen sie schreiben.
- **Schreib-Tools** für Ernährung (`log_food`, `update_nutrition_entry`, `delete_nutrition_entry`, `set_day_kind`, `apply_day_template`, `save_day_template`, `delete_day_template`, `save_saved_meal`, `archive_saved_meal`, `set_nutrition_targets`), Wasser (`log_water`), Körper (`save_check_in`, `set_body_goal`) und Strava (`update_strava_settings`). Sie schreiben über dieselben Handler wie der Sync, prüfen dieselben Regeln, sperren den Sync-Zustand, lehnen während eines Gerätewechsels ab und landen als Änderung ohne Ursprungsmutation im Änderungsfeed.
- **Bestätigung vor Ändern und Löschen.** Tools, die Bestehendes ändern oder löschen, tragen `destructiveHint`. Unterstützt der Client Rückfragen in zustandslosen Aufrufen (MRTR mit Elicitation), fragt der Server den Nutzer direkt. Sonst liefert der erste Aufruf eine Vorschau und ein Bestätigungstoken (5 Minuten, gebunden an Nutzer, Tool und Argumente); erst der zweite Aufruf mit dem Token schreibt.
- **Keine Doppeleinträge.** Ein gleicher anhängender Aufruf derselben Verbindung innerhalb von 2 Minuten liefert das vorhandene Ergebnis.
- **Lese-Tools** `search_foods`, `get_food_by_barcode` und `list_recent_foods`.
- Server-Anweisungen, Skill `fitness-data-principles` und der Screen „Verbundene Apps“ (Hinweis „darf eintragen“, Anleitung) beschreiben das Schreiben.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ai-connector`: Schreibrecht, Schreib-Tools, Bestätigung, Lebensmittelsuche, Anweisungen und Skill.
- `offline-sync`: Selbstheilung nur bei eigenen Versionen, Drei-Wege-Merge fremder Änderungen, Protokoll 6.
- `account-access`: verbundene Apps zeigen ihr Schreibrecht, die Anleitung nennt es.

## Impact

- Backend: `Gainer.Api` (OAuth, Freigabeseite, Tool-Filter, neue Tools, Bestätigung, Deduplizierung), `Gainer.Core` (Schnittstelle für Serverschreiben, Session-Recht), `Gainer.Infrastructure` (Schreiber, Wächter in `SyncMutationProcessor`, Spalte `ConnectorCanWrite` an `DeviceSessions` mit Migration), Protokollkonstanten, OpenAPI (`canWrite` an verbundenen Apps).
- App: Protokoll 6, Drei-Wege-Merge im Pull, Hinweis und Anleitung unter „Verbundene Apps“.
- Alte Apps (Protokoll 5) synchronisieren weiter; fremde Änderungen werden bei ihnen zum sichtbaren Konflikt statt still überschrieben, und der Assistent schreibt nicht, solange sie Schreibgerät sind.
