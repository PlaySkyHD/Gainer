## Why

Ein UI-Audit des Mehr-Tabs und der Bereiche Zugang, Sync, Coach und Strava nach Apples Human Interface Guidelines fand stille Aktionen, Abmelden ohne Rückfrage, Konten, die sich ohne Rückfrage deaktivieren ließen, deaktivierte Zeilen, die wie aktive aussahen, und Ergebnisse, die außer Sicht oder ohne VoiceOver-Ansage blieben. Die gemeinsamen Bausteine dafür liegen seit `add-interaction-feedback` in `lib/ui/core/components`; dieser Change setzt sie in den Screens ein.

## What Changes

- Mehr: „Abmelden“ fragt rot nach; beide Abmelde-Zeilen sind rot, „Auf allen Geräten abmelden“ ist offline sichtbar deaktiviert. „Jetzt synchronisieren“ erklärt offline den Grund und meldet das Ergebnis mit Haptik und Ansage.
- Hinweis „Dieses iPhone lädt nichts hoch“ stapelt bei großer Schrift den Knopf unter den Text und bestätigt die Übernahme.
- Anmeldung: Spinner nur im gedrückten Knopf, Fußnote passend zum Modus, Fehler angesagt.
- Passkeys: Hinzufügen und Entfernen bestätigt, leeres Passwort erklärt statt still abgebrochen.
- Kontoverwaltung: Deaktivieren nur nach roter Rückfrage, Ladezustand im Knopf, „Einladung erstellt“ bestätigt.
- Verbundene Apps und Strava: Trennen bestätigt, „Verbindung trennen“ rot, nicht mögliche Aktionen sichtbar deaktiviert.
- Sync & Gerät: Auswählen in der Toolbar, Auswahl für VoiceOver als „ausgewählt“, neue Meldungen werden sichtbar gescrollt und angesagt, „Übergabe abbrechen“ rot, Spinner beim Gerätewechsel.
- Coach: „Frage senden“ als Gainer-Knopf, ohne Frage deaktiviert; die Antwort wird angesagt und ins Bild gescrollt. Kategorien im Notiz-Sheet sind Auswahlzeilen.
- Fehler in diesen Screens über `GainerErrorText`.

## Impact

- App: `lib/ui/core/shell/`, `lib/ui/features/{access,sync,coach,strava}`.
- Specs: account-access, offline-sync, ai-coach, strava-export (nur ADDED).
- Kein Backend, kein Sync-Protokoll, kein MCP betroffen: Es ändert sich nur die Darstellung vorhandener Daten.
