# Proposal

## Why

Gainer zeichnet Outdoor-Einheiten mit Strecke nur am iPhone auf (#823); die Uhr spiegelt nur eine iPhone-Einheit. Wer ohne iPhone läuft, geht, wandert oder Rad fährt, kann mit Gainer nichts aufzeichnen (#845). Die Watch-App soll solche Einheiten selbst aufzeichnen und danach ans iPhone geben, das sie wie eine eigene Aufzeichnung speichert.

## What Changes

- Die Watch-App bietet im Leerlauf „Laufen“, „Gehen“, „Wandern“ und „Rad draußen“ an und zeichnet selbst auf: Workout-Sitzung draußen, Strecke per GPS mit demselben Filter wie am iPhone, Puls und Energie. Pause, Fortsetzen und Beenden laufen auf der Uhr; unter 1 Minute fragt sie „Speichern“ oder „Verwerfen“.
- Die Uhr zeigt nur Werte (Dauer, Distanz, Tempo bzw. km/h, Ø, Puls, kcal, GPS-Zustand), keine Karte und keine Zonen.
- Die Uhr sichert jede Einheit laufend als Datei, überträgt sie mit `WCSession.transferFile` und löscht sie erst nach der Bestätigung des iPhones; unbestätigte Einheiten zeigt sie im Leerlauf an.
- Das iPhone nimmt die Datei auch im Hintergrund an, Dart legt daraus über dieselbe Session-Bildung wie bei einer iPhone-Aufzeichnung eine Cardio-Einheit an (`source` null, `energyMethod` `watch`, Strecke mit Splits und Höhe) und bestätigt. Sync, Strecken-Upload, Apple-Health-Export mit Route und Strava laufen wie bisher.
- Die Uhr schreibt weiter kein eigenes Workout in Apple Health.
- Watch-Info.plist (Standorttext, Hintergrund-Standort), Watch-Privacy-Manifest (genaue Standortdaten), Datenschutzseite und MCP-Tool-Texte nennen die Aufzeichnung auf der Uhr.
- Kein Breaking Change: Server, Sync-Vertrag und `nativeSyncProtocolVersion` bleiben unverändert. Eine ältere iPhone-App ignoriert die Datei; die Uhr behält sie dann, bis eine neue App sie bestätigt.

Non-Goals: Karte, Pulszonen, Auto-Pause, Kilometeransagen, Indoor-Geräte, Vorlagen und Krafttraining auf der Uhr; Live-Anzeige einer Uhraufzeichnung am iPhone; Upload direkt von der Uhr; Health-Schreiben durch die Uhr.

Phase: private Kernjourney (Cardio-Aufzeichnung).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: Start und Aufzeichnung draußen auf der Uhr, Anzeige, Ende, Übergabe und Import auf dem iPhone; „Watch-App während Cardio“ und „Aufbau der Watch-App“ ändern sich (Start auf der Uhr, neuer Leerlauf).
- `ios-app`: Watch-Info.plist mit Standort, Watch-Privacy-Manifest mit genauen Standortdaten, Datenschutzseite nennt die Aufzeichnung auf der Uhr.

## Impact

- **Watch-App** (`apps/mobile/ios/GainerWatch/`): neuer Recorder mit `CLLocationManager`, Speicher und Übergabe; neue Ansichten; `WatchPhoneLink` empfängt Bestätigungen; `Info.plist`, `PrivacyInfo.xcprivacy`.
- **Geteilter Swift-Code** (`apps/mobile/ios/Shared/`): GPS-Filter aus `GpsTrackRecorder.swift` verschoben, neues Dateiformat `GainerWatchRecording`.
- **iPhone nativ** (`NativeWatchConnectivity.swift`): Empfang von Dateien in einen Eingang, Bestätigung per `transferUserInfo`; Pigeon-API `takeWatchRecordings`, `confirmWatchRecording`, `watchRecordingsAvailable`.
- **Dart**: gemeinsame Session-Bildung aus `CardioSessionController._finishedSession`, neuer Import, Verdrahtung im Konto-Scope.
- **Backend**: nur MCP-Beschreibungen (`GainerCardioTools`, `GainerMcpGuidance`, Skill `fitness-data-principles`); keine API- oder Datenmodelländerung.
- **Datenschutz**: `deploy/Caddyfile` (`/datenschutz`).
- **Security:** Die Einheit gehört dem in der App angemeldeten Konto, in das Dart sie importiert; ohne Anmeldung wartet sie im Eingang. Koordinaten und Inhalte erscheinen in keinem Log. Die Datei liegt nur in den App-Containern von Uhr und iPhone.
