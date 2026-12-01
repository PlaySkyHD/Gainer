# Design

## D1 – Eigene Singleton-Ressource mit fester ID

`UserProfile` ist eine eigene Sync-Ressource (`ResourceKind` 15) mit Unique-Index auf `UserId`, Basisversion und Concurrency-Token wie `NutritionTargetSchedule`. Die ID ist je Konto fest: UUID Version 8 aus SHA-256 über einen festen Namensraum und die klein geschriebene Nutzer-ID. App und Server bilden sie gleich (Fixture `user-profile-id.json`); der Server lehnt beim Anlegen jede andere ID ab. So legen Telefon, zweites Gerät und Assistent das Profil nie unter zwei IDs an, und eine fremde ID kann kein Profil eines anderen Kontos berühren.

## D2 – Ausdrückliche Felder und Initialisierungsmarker

Eine normale Änderung nennt ihre Felder (`explicitFields`); nur diese ändern sich, auch auf leer. Fehlt die Liste, lehnt der Server mit `invalid_payload` ab, statt alle Felder zu überschreiben. Der Server speichert je Feld einen Marker (`InitializedFields`, Bitfeld), sobald es ausdrücklich gesetzt oder geleert wurde, und liefert die Marker im Snapshot. Marker im Payload ignoriert er. Ein leeres Profil anzulegen markiert nichts.

## D3 – Übernahme mit `fillMissingOnly`

Für die einmalige Übernahme lokaler Werte (#424) prüft der Handler keine Basisversion, sondern liest den aktuellen Stand in der Transaktion und füllt nur Felder, die leer und unmarkiert sind; gefüllte Felder werden markiert. Sync-Push und Connector-Schreiben sperren zuerst den Sync-Zustand des Nutzers in einer serialisierbaren Transaktion. Ein paralleler Schreiber liest deshalb beim Wiederholen den Stand des ersten, auch bei der ersten Anlage. Wiederholungen ändern keine Werte.

## D4 – App: keine Zusammenfassung, kein Erzwingen, Merge mit Feldern

Der Outbox-Body trägt Werte, Felder und Modus, die Arbeitskopie nicht. Das Profil gehört deshalb nicht zu den erzwingbaren Typen: Einträge werden weder zusammengefasst noch durch „Lokalen Stand erzwingen“ in eine Vollspeicherung verwandelt. Der Drei-Wege-Merge führt Profiländerungen je Feld zusammen; der Ersatzeintrag nennt genau die Felder der ersetzten Einträge. Übernahmen nehmen nie am Merge teil. Warten nur Übernahmen, ist eine fremde Änderung kein Konflikt: Der Serverstand rückt vor, die Einträge warten weiter und die Arbeitskopie zeigt den fremden Stand plus die noch füllbaren Werte.

## D5 – Protokoll 8

Ältere Apps brechen den Pull bei einem unbekannten Typ ab. `UserProfile` hat Mindestprotokoll 8; Registrierung und Pull antworten älteren Apps eines Kontos mit Profil mit `upgrade_required`. Der Assistent schreibt das Profil nur, wenn das Schreibgerät Protokoll 8 spricht.

## D6 – MCP

`get_profile` liefert die Werte, das Alter am heutigen Tag und die für den Rechner fehlenden Angaben. `set_profile` ändert nur genannte Werte; `clear` leert Felder. Das Füllen eines leeren Felds braucht keine Bestätigung, das Ändern oder Leeren eines gespeicherten Werts schon (Muster `set_body_goal`). Die Bestätigung ist an Profilversion und Änderung gebunden.
