# Design

## Entscheidungen

- **Zwei Orte:** Die Installationsdatenbank bleibt der erste Ort des Auftrags, der Schlüsselbund ist der Ersatz bei einem Schreibfehler. Er ist unabhängig von Datenbank und Fotoordner; ist auch er nicht beschreibbar, könnte eine Anmeldung ihren Checkpoint ohnehin nicht speichern. Die Datenbank bleibt erster Ort, weil Einträge mit `ThisDeviceOnly` beim Umzug auf ein neues iPhone fehlen.
- **Schlüsselbund:** eigener Dienst `com.gainer.mobile.pending-removals.v1` mit einem JSON-Array kleingeschriebener Konto-UUIDs, `whenUnlockedThisDeviceOnly`. Lesen und Schreiben laufen unter einer Sperre. Ein nicht lesbarer Inhalt zählt als leer, sonst bliebe jede Anmeldung gesperrt.
- **Port:** `PendingRemovalPlatform` ist ein eigener Port und nur auf iOS gesetzt, wie die übrigen nativen Dienste ohne Ersatz in Tests.
- **Lesen, Hinzufügen, Entfernen:** Gelesen wird die Vereinigung; ist ein Ort nicht lesbar, zählt der andere. Vor dem Öffnen ohne Verbindung gilt das nicht: Fehlt der Auftrag am lesbaren Ort, bleibt das Konto geschlossen. Hinzufügen scheitert nur, wenn beide Orte scheitern. Entfernen versucht beide und meldet einen Fehler.
- **Beide Orte gescheitert:** Der Controller behält die Konto-ID im Arbeitsspeicher. Jede Anmeldung, Passkey-Anmeldung und Einladungsannahme schreibt sie nach, bevor sie den Checkpoint anfasst. Scheitert das erneut, endet sie mit der allgemeinen Fehlermeldung; Checkpoint und Einladungstoken bleiben.
- **Start:** Das Konto des Checkpoints nimmt die App vom Nachholen aus; darüber entscheidet die Antwort des Servers. Ist der Checkpoint nicht lesbar, entfernt dieser Start nichts. Ist er unbrauchbar oder fehlt er, gilt keine Ausnahme. Verwirft der Start den Checkpoint, weil der Server das Konto nicht mehr kennt, läuft der Auftrag noch in diesem Start.

## Verworfen

- Nur Arbeitsspeicher: Ein beendeter Prozess verliert den Auftrag nach der Anmeldung.
- Datei neben der Datenbank: fällt bei vollem oder gesperrtem Speicher wahrscheinlich mit aus.
- Nur Schlüsselbund: verliert den Auftrag beim Gerätewechsel.

## Grenzen

- Ist beim Melden der Löschung auch der Schlüsselbund nicht beschreibbar, startet die App danach ohne Verbindung neu und meldet sich dann jemand an, geht der Auftrag weiter verloren.
- Lässt sich der Merker eines wieder bestätigten Kontos nicht entfernen und meldet sich vor dem nächsten Start ein anderes Konto an, löscht dieser Start die Daten weiterhin. Ein Weg, auf dem ein gelöschtes Konto wieder gültig wird, ist nicht bekannt.
