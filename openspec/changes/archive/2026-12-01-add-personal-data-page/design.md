# Design

## Eine Quelle je Konto

`PersonalData` gehört zur Kontositzung (`AccountScope`) und endet mit ihr. Sie liest das lokale Profil, die alten Gerätewerte und den Übernahme-Stand und folgt jeder lokalen Profiländerung über `LocalSyncStore.committedMutations`. Gezogene Änderungen liest `onSyncFinished` nach jedem Sync-Lauf. Ein Beobachten der Tabelle `localResources` hätte bei jedem Schreiben irgendeiner Ressource neu abgefragt.

`CardioPreferences` und `TrainingPreferences` legen die Profilwerte über ihre bisherigen Werte. Dadurch folgen Zonen, Schätzung, Live-Ansicht, Live Activity, Training und Check-in ohne eigene Änderungen. Beide schreiben die alten Felder nie mehr; beim Speichern anderer Einstellungen bleibt der gespeicherte alte Wert unverändert, damit die Übernahme ihn lesen kann.

## Bestätigter Profilstand

Ein Profil gilt als bestätigt, wenn der lokale Stand eine Serverversion trägt oder in dieser Sitzung ein Pull bis zum aktuellen Serverstand durchlief. Das meldet `SyncRunReport.pullCompleted` ausdrücklich; aus dem Status allein ließe es sich nicht ablesen (ein gescheiterter Pull nach einem abgebrochenen Push endet ebenfalls mit `inactiveClient`). Erst dann meldet die App fehlende Pflichtangaben, zeigt die Karte und öffnet die Seite. Ein nur lokal angelegtes Profil oder ein Offline-Start ohne gespeichertes Profil meldet nichts. Nach „Sync & Gerät“ (eigener Pull, Konfliktauflösung, Übergabe) liest `refreshSyncStatus` das Profil neu.

## Übernahme

1. Die Übernahme liest die alten Werte roh: Max-HF und Ruhepuls nur, wenn gespeichert, die Einheit nur als `lbs`. Ein gespeichertes `kg` ist vom Standard nicht zu unterscheiden, den jede Trainingseinstellung mitschrieb.
2. Sie ruft `fillMissing` mit einer neuen Mutations-ID auf. Der Outbox-Eintrag ist der dauerhafte Auftrag samt Konto; `personal-data-migration` verweist mit Status `pending` darauf.
3. Abgeschlossen (`personal-data-migrated`) ist sie erst, wenn keine Profiländerung mehr in der Outbox wartet und der Profilstand bestätigt ist. Jeder Lauf ist wiederholbar: Nach Abbruch vor dem Schreiben füllt der nächste Lauf neu, nach dem Schreiben ist lokal nichts mehr füllbar. Läufe gehen nacheinander; ein Anlass während eines Laufs löst genau einen weiteren aus.
4. Jedes Konto hat eine eigene Datenbank. Die alten Werte gehören deshalb immer zum Konto, unter dem sie gespeichert wurden; globale Altwerte ohne Konto gibt es nicht. Ein Auftrag mit fremder Konto-ID wird nie fortgesetzt.

## Einmal öffnen

`PersonalDataPrompt` prüft nach jedem Bild, das ein Tabwechsel, ein Trainings- oder Cardio-Ende oder eine Profiländerung auslöst. Geöffnet wird nur auf der Übersicht, ohne aktives Training, ohne laufende Cardio-Einheit und ohne anderes Vollbild im Root-Navigator. Das Flag `personal-data-prompt-shown` setzt erst die sichtbare Seite. Ein Kontowechsel ersetzt `PersonalData` und verwirft den ausstehenden Hinweis.
