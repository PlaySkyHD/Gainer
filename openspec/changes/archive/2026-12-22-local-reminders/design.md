# Design

## Context

`NativeTimerNotifications` und `NativeCardioAlerts` planen lokale Mitteilungen mit eigenem Präfix; `TimerNotificationDelegate` zeigt sie im Vordergrund, öffnet aber kein Ziel. `NativeRouteDispatcher` bringt Ziele aus Widget und Kurzbefehl nach Dart. Alle Fachdaten liegen lokal, die Planung braucht keinen Server.

## Goals / Non-Goals

**Goals:** Erinnern nur bei offenem Anlass; keine doppelten oder verwaisten Mitteilungen; feste Ortszeit.

**Non-Goals:** Push, Hintergrundaufgaben, Sync der Einstellungen.

## Decisions

- **Einstellungen** `ReminderPreferences` (je Erinnerung an/aus und Minute des Tages) als JSON unter `reminderPreferences` in den Metadaten des Kontos. Fehlende oder ungültige Werte ergeben die Standardwerte.
- **Planung** als reine Funktion `planReminders`: höchstens 14 Trainings, 14 Check-ins und eine Wochenrückschau. Sie liefert zusätzlich die Ids, deren zugestellte Mitteilung stehen bleibt, weil der Anlass noch offen ist. Alle anderen zugestellten Erinnerungen entfernt die App, auch solche vergangener Tage, denn „Heute steht Beine an“ stimmt dann nicht mehr.
- **Wochenrückschau:** Der nächste Montag ist der erste, dessen Uhrzeit noch bevorsteht. Die Rückschau gilt der Woche davor; läuft sie noch, zählen ihre Daten bis jetzt, und jede Änderung plant neu.
- **`ReminderScheduler`** je Konto. Auslöser sammelt er 2 Sekunden, vor dem Hintergrund führt er sie sofort aus; Läufe folgen aufeinander. Ist alles aus, liest er keine Anlässe und startet keine Timer; nur für die geöffnete Seite liest er den Rhythmus neu, damit die Sperre von „Training“ stimmt. Auch ein abgebrochener Sync ist ein Auslöser, denn übernommene Seiten bleiben gespeichert. Einen Datums- oder Zeitzonenwechsel bei offener App erkennt ein Vergleich von Tag und UTC-Versatz je Minute, denn iOS meldet ihn Dart nicht. Der Plan nutzt nur Ortsdatum und Ortszeit; Zonen mit gleichem Versatz ergeben denselben Plan.
- **Nativ:** `replaceAll` ersetzt nur Einträge mit dem Präfix `com.gainer.mobile.reminder.`. Der Trigger enthält Jahr bis Minute ohne Zeitzone und folgt damit der Ortszeit. Aufrufe laufen nacheinander, damit ein alter Lauf keine gleichnamige Mitteilung des neuen Kontos löscht.
- **Generation:** `beginSession` liefert je Kontoöffnung eine neue Generation und macht ältere ungültig. Sie lebt im Prozess: Mit ihm enden auch alle verspäteten Aufrufe. `clearAll` am Sitzungsende macht die eigene Generation ungültig und entfernt alles. Startet die App ohne Konto, etwa nach einer Sperre, räumt sie ebenfalls auf.
- **Erlaubnis:** Eine eigene Abfrage liest den Stand ohne Dialog. Ohne Erlaubnis entfernt der Lauf geplante Einträge, damit nach erneuter Freigabe nichts Überholtes kommt. Ist die Frage noch nie gestellt (neues Gerät aus einem Backup), zeigt die Seite die Schalter aus; Einschalten fragt.
- **Tippen:** Das Ziel steht im `userInfo`; der Delegate legt es mit Quelle `notification` ab. `overview` wählt die Übersicht mit heute.
- Verworfen: wiederholende Trigger (kämen auch nach erledigtem Check-in), Hintergrundaufgaben (iOS garantiert keinen Zeitpunkt), Push vom Server.

## Risks / Trade-offs

- [App 14 Tage nicht geöffnet] → danach keine Erinnerung; gewollt.
- [Check-in auf einem anderen Gerät] → eine überflüssige Erinnerung ist bis zum nächsten Sync möglich.
- [Zustellung auf dem Gerät] → XCTests nutzen ein gefälschtes Mitteilungszentrum; die echte Zustellung prüft der Gerätetest nach dem Merge.
