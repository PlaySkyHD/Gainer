# Design

## D1 – Kindtabelle statt Satztyp

Mobilitätseinträge liegen in `workout_mobility_entries`, nicht in `workout_sets`. Alle Kennzahlen lesen nur Sätze; damit sind Volumen, PRs, Vorwerte und Alternativen ohne Sonderfälle ausgeschlossen. Die Einträge gehören dem Nutzer (`IUserOwnedEntity`, globaler Filter) und hängen am Training; beim Löschen eines Trainings werden sie wie Sätze entfernt.

## D2 – Wire-Format

Eintrag: `{ "mobilityEntryId": uuid, "mobilityExerciseId": uuid, "durationSeconds": int, "perSide": bool }`, Position = Reihenfolge der Liste. `perSide` kopiert die App beim Hinzufügen aus dem Katalog (wie `exerciseNameSnapshot` bei Übungsblöcken); der Server speichert den gesendeten Wert. Namen liefert der Katalog, nicht der Snapshot.

## D3 – `null` gegenüber Liste

Fehlt `mobilityEntries`, lässt der Server die Einträge stehen und gibt sie im Snapshot zurück. So verlieren ältere Apps und die bestehenden MCP-Schreib-Tools (`log_workout`, `update_workout`) nichts. Die neue App sendet immer eine Liste. Ein Body aus der Outbox einer älteren App-Version enthält das Feld nicht und wird ohne Feld gesendet. Jeder Snapshot (Speichern, Verlauf, Übungs-Zusammenführung) lädt die gespeicherten Einträge, damit kein Pull sie leert.

## D4 – Ersetzen in einer Transaktion

Wie bei Übungsblöcken und Sätzen: vorhandene Einträge entfernen, `SaveChanges`, dann neue Zeilen einfügen und speichern, alles in einer Transaktion. Der eindeutige Index auf Training + Position bleibt dabei nie doppelt belegt.

## D5 – Timer

Der Countdown nutzt die vorhandene Timer-Komponente des Trainings. Bei „je Seite“ folgen zwei Phasen gleicher Dauer; beim Wechsel löst `GainerHaptics` eine Haptik aus. Es gibt keine eigene Live Activity.

## D6 – Nicht im Umfang

Eigenständige Mobilitätseinheiten, Schreiben per MCP und das Übernehmen des Blocks beim Wiederholen eines Trainings oder in Pläne.
