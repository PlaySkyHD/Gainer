## Context

Issue #823 ist refined (Basis origin/main 2a17eea8), der visuelle Entwurf mit zehn Ansichten ist vom Nutzer am 2026-12-10 bestätigt. Umsetzungsbasis ist origin/main 08a51dc6 mit #815 (Health-Typen), #820 (Energievertrag `speed`/`met`), #821 (Uhrzustand mit `distanceMeters`), #831 (Uhrdistanz), #835/#836 (MCP) und #819. Das Sync-Protokoll steht dort bei 16.

Ist: Cardio-Einheiten haben keine Standortdaten; die Sportartenliste steht in `CardioActivityTypes` (Server), `CardioActivityType` (App), `EnergyActivityKinds`/`energy_calculator.dart`, `ActivitySuggestions`, MCP-Beschreibungen, `NativeHealthKit.cardioWorkoutKind`, `NativeWatchConnectivity` und `StravaActivityContent`. Die Live-Abfrage läuft wie beim Puls über Pigeon im Sekundentakt; der Controller hält einen Entwurf (`CardioDraft`) in den Sync-Metadaten.

## Goals / Non-Goals

**Goals:** GPS-Aufzeichnung am iPhone mit Pausen, Auto-Pause und Neustart; Live-Werte und -Karte; Auswertung (Distanz, Splits, Höhe, Bestzeiten) gleich in App, Server und MCP; Strecke auf dem Server; Export nach Apple Health mit Route und nach Strava mit GPS; Datenschutzangaben.

**Non-Goals:** GPS auf der Uhr ohne iPhone (#845), Teilen-Link (#844), Routen aus Apple Health importieren, Routenplanung, Segmente, Färbung nach Puls, Änderungen an Live Activity, Tempo auf der Uhr.

## Decisions

### 1. Sportarten

`Hiking` („Wandern“) und `OutdoorCycling` („Rad draußen“), beide `hasPower = false`, nicht stationär. GPS-fähig sind `Running`, `Walking`, `Hiking`, `OutdoorCycling` (App: `CardioActivityType.supportsGps`). „Rad“ im Sinne der Grenzwerte (Mindestabstand, Sprung, Auto-Pause, Tempo in km/h, Bestzeiten) ist nur `OutdoorCycling`; die drei anderen gelten als „zu Fuß“.

Mapping: Health-Export `.hiking` / `.cycling` (Ort `.outdoor` bei Strecke); Health-Import `hiking` → `Hiking`, `cycling` ohne Indoor-Kennzeichen → `OutdoorCycling` (mit Kennzeichen wie bisher `IndoorCycling`); Uhr `Hiking` → `.hiking`, `OutdoorCycling` → `.cycling`, Ort bleibt `.indoor` (#831); Strava TCX-Sport `Other` für Wandern und `Biking` für Rad draußen, `sport_type` `Hike` bzw. `Ride`, keine Trainer-Aktivität; MET `Hiking` 3,8 / 5,3 / 6,0 (17081 / 17082 / 17080), `OutdoorCycling` 4,3 / 7,0 / 9,0 (01015 / 01016 / 01017); `ActivitySuggestions` „Wanderung“/„Wanderungen“, „Radtour“/„Radtouren“. Cardio-Blöcke im Trainingsplan übernehmen die Arten über dieselbe Liste.

### 2. Aufzeichnung (nativ, `GpsTrackRecorder.swift`)

- `CLLocationManager` mit `activityType = .fitness`, `desiredAccuracy = kCLLocationAccuracyBest`, `distanceFilter = kCLDistanceFilterNone`, `pausesLocationUpdatesAutomatically = false`, `allowsBackgroundLocationUpdates = true` und `showsBackgroundLocationIndicator = true` nur zwischen Start und Stopp.
- Abweichung vom Issue-Text „`distanceFilter` 5 m (Rad 10 m)“: Der Mindestabstand (5 m zu Fuß, 10 m Rad) gilt im Filter des Recorders statt im System. So liefert iOS auch im Stand etwa sekündlich Orte, und Auto-Pause und Live-Tempo sehen sofort, dass der Nutzer steht. Die Entscheidung „Mindestabstand 5 m / 10 m“ bleibt erfüllt.
- Filter je Ort: `horizontalAccuracy` < 0 oder > 25 m verworfen; Abstand zum letzten gespeicherten Punkt unter dem Mindestabstand verworfen; Geschwindigkeit zum letzten gespeicherten Punkt (Abstand durch Zeitdifferenz) über 12 m/s zu Fuß bzw. 25 m/s Rad verworfen (Sprung); Zeit nicht nach dem letzten Punkt verworfen. Höhe nur bei `verticalAccuracy` 0–15 m und zwischen −500 und 9.000 m (Grenzen von Server und Health-Export), sonst als fehlend gespeichert. Der erste Punkt nach einer Pause wird ohne Abstands- und Geschwindigkeitsprüfung zum letzten Punkt übernommen (neues Segment); eine Fahrt in der Pause ist kein Sprung, und die Segmentgrenze zählt keine Distanz.
- In der Pause (von Hand oder automatisch) nimmt der Recorder keine Punkte an, meldet aber weiter Genauigkeit, Geschwindigkeit und Zeit des letzten Orts (für das automatische Fortsetzen).
- Punkte: `offsetMs` (ab Start der Einheit, Wanduhr), `latitudeE6`, `longitudeE6` (Grad · 10⁶, gerundet), `altitudeDm` (Meter · 10, gerundet, oder fehlend). Der Recorder begrenzt die Punktzahl nicht; die App dünnt beim Speichern auf 15.000 aus (Entscheidung 4).
- Puffer: Datei `Application Support/gainer-gps/<sessionId>.json` mit Startzeit, Sportart, Pausenzustand und Punkten; geschrieben alle 10 neuen Punkte, beim Wechsel in den Hintergrund und bei Pause/Stopp. `startGpsTrack` mit derselben Session-ID lädt einen vorhandenen Puffer und zeichnet weiter (Neustart der App). `discardGpsTrack` löscht ihn; beim App-Start löscht der Recorder Puffer, die älter als 48 h sind.
- Sprechansage: `speakCardioAnnouncement(text)` nutzt die vorhandene Sprachausgabe (`NativeCardioVoice`, leiser stellen anderer Audiowiedergabe).

### 3. Pigeon (`pigeons/mobile_platform_api.dart`)

```dart
class PlatformGpsTrackStatus {
  String? sessionId;            // Einheit, die gerade aufzeichnet; null ohne Aufzeichnung
  String authorization;         // notDetermined | denied | restricted | whenInUse | always
  bool preciseLocation;         // accuracyAuthorization == .fullAccuracy
  bool paused;
  double? horizontalAccuracyMeters;   // letzter Ort (auch verworfen), null ohne Ort
  double? speedMetersPerSecond;       // letzter Ort, null wenn ungültig
  int? latestAtUtcEpochMilliseconds;  // Zeit des letzten Orts
  int pointCount;               // gespeicherte Punkte insgesamt
  int fromIndex;                // Index des ersten gelieferten Punkts
  List<int> offsetsMs;
  List<int> latitudesE6;
  List<int> longitudesE6;
  List<int?> altitudesDm;
}
@async String requestLocationPermission();   // fragt „Beim Verwenden“ an, liefert authorization; bei reduzierter Genauigkeit `reducedAccuracy`
@async String locationAuthorization();       // ohne Dialog, Werte wie oben plus `reducedAccuracy`
@async void startGpsTrack(String sessionId, String activityType, int startedAtUtcEpochMilliseconds, bool paused);
@async void pauseGpsTrack(String sessionId);
@async void resumeGpsTrack(String sessionId);
@async void stopGpsTrack(String sessionId);      // Updates aus, Puffer bleibt (Abmelden, Beenden vor dem Speichern)
@async void discardGpsTrack(String sessionId);   // Puffer löschen
@async PlatformGpsTrackStatus readGpsTrack(String sessionId, int fromIndex);
@async void speakCardioAnnouncement(String text);
```

`PlatformCardioExport` bekommt optional `trackOffsetsMs`, `trackLatitudesE6`, `trackLongitudesE6`, `trackAltitudesDm` (Liste `int?`) und `pauses` bleibt. `PlatformWorkoutExportResult` bekommt `routeSaved` (bool?, null ohne Strecke). Health-Import: `HealthWorkoutKind.hiking` in `pigeons/health_activity_api.dart`.

### 4. Werte (reine Dart-Funktionen, `lib/domain/models/cardio/gps_track.dart`)

Eingaben: Punkte (wie oben), Pausen der Einheit (`CardioPause`, Sekunden ab Start), Sportart, optional Pulsreihe mit Intervall.

- **Segmente:** Liegt eine Pause ganz oder teilweise zwischen zwei aufeinanderfolgenden Punkten, beginnt der zweite ein neues Segment, und zwischen ihnen zählt keine Distanz. Ein Punkt, der wegen der auf Sekunden gerundeten Pausen in einer Pause liegt, bildet so ein eigenes Segment.
- **Aktive Zeit eines Punkts:** Offset minus Summe der davor liegenden Pausen (eine Pause, in der der Punkt liegen würde, zählt bis zum Punkt).
- **Distanz:** Haversine mit R = 6.371.008,8 m über aufeinanderfolgende Punkte desselben Segments, in `double`; gespeichert wird `round(Meter)` als `distanceKm = Meter / 1000` (3 Nachkommastellen).
- **Höhe:** Fehlende Höhen linear aus den nächsten vorhandenen Nachbarn (nach Index), an den Rändern der nächste Wert; ohne jede Höhe keine Höhenwerte (null). Danach gleitender Median über 5 Punkte (Fenster am Rand verkürzt). Anstieg/Abstieg: Anker = erster Punkt; ändert sich die geglättete Höhe gegenüber dem Anker um mindestens 3 m, zählt die Differenz zu Anstieg bzw. Abstieg und der Punkt wird neuer Anker. Gerundet auf ganze Meter.
- **Splits:** Je vollem Kilometer plus Rest (Rest nur, wenn > 0 m). `distanceM` = 1000 bzw. Rest der gerundeten Gesamtmeter. Zeitpunkt der Grenze: aktive Zeit linear zwischen den beiden Punkten interpoliert, zwischen denen die kumulierte Distanz die Grenze erreicht. `activeSeconds_i = round(T_i) − round(T_{i−1})` mit T_0 = 0 und T_letzter = aktive Zeit des letzten Punkts; dadurch ist die Summe ≤ aktive Dauer. Anstieg/Abstieg je Split: Zuwachs wird dem Split des Punkts zugeordnet, an dem er gezählt wird (null ohne Höhe). Ø-Puls: Mittel der Pulswerte ≠ 0 der Intervalle `k`, deren Beginn `k · Intervall` (Wanduhr) zwischen Wanduhr-Beginn und -Ende des Splits liegt und nicht in einer Pause, gerundet; null ohne Werte. `index` beginnt bei 1. Höchstens 1.000 Splits.
- **Bestzeiten:** Distanzen Laufen 1.000, 5.000, 10.000, 21.097, 42.195 m; Rad draußen 10.000, 20.000, 40.000 m; Gehen und Wandern keine (das Issue nennt nur Laufen und Rad). Je Distanz D ≤ Gesamtdistanz: kürzeste aktive Zeit über ein zusammenhängendes Stück der Länge D (Zwei-Zeiger über kumulierte Distanz/aktive Zeit, Anfang und Ende linear interpoliert), `seconds` = round, `startOffsetSeconds` = round(aktive Zeit am Anfang).
- **„Neue Bestzeit“:** `seconds` kleiner als jede Bestzeit derselben Distanz in früher gestarteten Einheiten derselben Sportart; ohne frühere Bestzeit gilt sie als neu. Gleich schnell ist keine neue Bestzeit.
- **Live-Tempo:** zu Fuß aktive Zeit der letzten 200 m (interpoliert) als s/km, erst ab 200 m Strecke; Rad km/h aus Distanz und aktiver Zeit der letzten 10 s. Ø-Tempo aus aktiver Zeit und Distanz. Kein Wert, wenn der letzte Punkt älter als 10 s ist (Stillstand) oder in der Pause.
- **Ausdünnen:** `thin(track, maxPoints)` gibt die Strecke unverändert zurück, solange sie höchstens `maxPoints` Punkte hat. Sonst Ramer-Douglas-Peucker je Segment mit Toleranz 1 m, 2 m, 3 m … (Abstand zur Strecke zwischen Anfang und Ende des Teilstücks in einer lokalen äquidistanten Projektion um den ersten Punkt der Strecke: x = Δλ·cos(φ₀)·R, y = Δφ·R), bis die Grenze erreicht ist; Anfang und Ende jedes Segments bleiben. Die Umsetzung bestimmt die kleinste passende Toleranz direkt aus dem RDP-Baum (gleiches Ergebnis wie die Schleife). Die App dünnt beim Speichern auf 15.000 aus und rechnet alle Werte auf der ausgedünnten Strecke; der Server nutzt denselben Algorithmus für MCP mit 1.000.
- **Fixture:** `contracts/fixtures/gps-track.json` enthält Fälle mit Punkten, Pausen, Puls und erwarteten Werten (Distanz in Metern, Anstieg/Abstieg, Splits, Bestzeiten, Live-Tempo) und Fälle `thin` mit kleinem `maxPoints` und erwarteten verbleibenden Indizes. Dart prüft alle Fälle, C# die `thin`-Fälle und die Routenzusammenfassung.

### 5. Sync-Vertrag der Einheit

Neue optionale Felder an `CardioSession` (Wire camelCase): `trackRecorded` (bool), `elevationGainM`, `elevationLossM` (int), `splits` (Liste `{index, distanceM, activeSeconds, elevationGainM?, elevationLossM?, averageHeartRateBpm?}`), `bestEfforts` (Liste `{distanceM, seconds, startOffsetSeconds}`).

Server-Prüfung (`validation_failed`):
- `trackRecorded` nur bei GPS-fähigen Sportarten und ohne `source`.
- Splits: höchstens 1.000, `index` 1, 2, 3 … lückenlos, jede `distanceM` 1–1.000 und alle außer dem letzten genau 1.000; Summe = `round(distanceKm · 1000)` ± 1; `activeSeconds` ≥ 0, Summe ≤ aktive Dauer (Ende − Start − Pausen) + 1; Puls 25–250; Anstieg/Abstieg 0–10.000. Höhe, Splits und Bestzeiten nur mit `trackRecorded = true`; die App sendet alle Streckenfelder zusammen oder keines.
- Bestzeiten: Distanz aus der Liste der Sportart, ≤ Distanz der Einheit + 1 m, jede Distanz höchstens einmal, `seconds` > 0 und ≤ aktive Dauer + 1, `startOffsetSeconds` ≥ 0 und `startOffsetSeconds + seconds` ≤ aktive Dauer + 1.
- Anstieg/Abstieg 0–20.000.
- Ein Speichern ohne `trackRecorded` (Feld fehlt) behält die gespeicherten Streckenfelder (wie bei den Pausen). `trackRecorded: false` für eine mit `true` gespeicherte Einheit und eine andere `distanceKm` als gespeichert bei `trackRecorded = true` lehnt der Server ab. Die Streckenfelder sind nach dem ersten Speichern unveränderlich (andere Werte → `validation_failed`).

Protokoll: `SyncResourceProtocol` bekommt die nächste freie Nummer (heute 17) und `CardioSession` verlangt sie; `SyncContracts.CurrentVersion` und `nativeSyncProtocolVersion` steigen gleich. Ältere Apps bekommen `upgrade_required`. Beim Merge gilt die dann nächste freie Nummer: #834 hat 17 vergeben (nachgetragene Cardio-Einheiten), deshalb verlangt `CardioSession` hier 18.

### 6. Strecke auf dem Server

Entität `CardioTrack` (`IUserOwnedEntity`), Tabelle `cardio_tracks`: `SessionId` (Schlüssel, Fremdschlüssel auf `cardio_sessions` mit Kaskade), `UserId`, `OffsetsMs int[]`, `LatitudesE6 int[]`, `LongitudesE6 int[]`, `AltitudesDm int?[]?` (null ohne jede Höhe; einzelne fehlende Höhen als NULL-Element), `CreatedAtUtc`.

- `PUT /api/v1/cardio-sessions/{id}/track` (Bearer, App-Token wie die übrigen App-Endpunkte), Body `{offsetsMs, latitudesE6, longitudesE6, altitudesDm?}`: eigene Einheit mit `trackRecorded = true` → `204`; dieselbe Strecke erneut → `204`; andere Strecke → `409` mit Code `track_immutable`; fremde, gelöschte oder unbekannte Einheit → `404`; Einheit ohne `trackRecorded` oder ungültiger Body → `400` (`validation_failed`). Gültig: 1–15.000 Punkte, gleiche Längen, Offsets streng steigend, 0 ≤ Offset ≤ (Ende − Start) + 1.000 ms, Breite ±90·10⁶, Länge ±180·10⁶, Höhe −5.000 bis 90.000 dm.
- `GET /api/v1/cardio-sessions/{id}/track` → `200` mit demselben Body oder `404`.
- Löschen der Einheit (Sync) löscht die Strecke. Der Kontolöschdienst bekommt einen Schritt für `CardioTrack` (`AccountDeletionCoverageTests`). Der Datenexport bekommt den Abschnitt `cardioTracks` (Liste je Einheit mit `sessionId` und den Arrays), Schemaversion steigt.
- MCP-Parität: Die Strecke ist keine eigene `ResourceKind`; `ConnectorFlowTests.Parity` bleibt unverändert, `ConnectorFlowTests.CardioTrack.cs` prüft die Lese-Parität mit zwei Nutzern.

### 7. App: Daten und Ablauf

- **Start-Sheet:** Für GPS-fähige Sportarten Zeile „Strecke aufzeichnen“ (Untertitel „GPS · nur während der Einheit“, Schalter, Standard an, je Sportart in `CardioPreferences` gemerkt), Fußnote „Für das Laufband ausschalten. Gainer merkt sich die Wahl je Sportart.“. Andere Sportarten zeigen die Zeile nicht. „Gerät“ bietet „Wandern“ und „Rad draußen“ an.
- **Berechtigung:** Beim Start mit Schalter an fragt die App `requestLocationPermission` (nur bei `notDetermined` mit Dialog). Ergebnis nicht `whenInUse`/`always` oder `reducedAccuracy`: Der Schalter geht aus, das Sheet zeigt „Standort nicht freigegeben“, „Ohne Standortfreigabe zeichnet Gainer keine Strecke auf.“, „Einstellungen öffnen“, den Hinweis „Für Strecken braucht Gainer „Genauer Standort“.“ und den Knopf „Ohne Strecke starten“.
- **Entwurf:** `CardioDraft` bekommt `trackRecording` (bool) und `autoPaused` (bool). Die Punkte liegen nur im nativen Puffer; der Controller hält eine Kopie im Speicher (`readGpsTrack(sessionId, fromIndex)`), nach einem Neustart ab Index 0.
- **Abfrage im Hintergrund:** Während einer Einheit mit Strecke fragt der Controller auch im Hintergrund jede Sekunde ab (die Standortaktualisierung hält die App wach), damit Auto-Pause, Kilometeransage und Uhrdistanz bei gesperrtem Bildschirm wirken. Ohne Strecke bleibt es beim bisherigen Verhalten.
- **GPS-Zustand:** „GPS sucht …“ ohne Ort, Ort älter als 10 s oder Genauigkeit > 25 m; „GPS schwach“ bei 10–25 m; „GPS gut“ ≤ 10 m.
- **Auto-Pause** (Einstellung `autoPauseEnabled`, Abschnitt „Draußen“ vor „Sprache“, Standard aus): Effektive Geschwindigkeit = `speedMetersPerSecond` des letzten Orts, wenn er höchstens 3 s alt ist, sonst 0. Pausiert, wenn sie 8 s lang ununterbrochen unter 0,6 m/s (zu Fuß) bzw. 1,5 m/s (Rad) liegt; die Pause beginnt in diesem Moment (nicht rückwirkend). Setzt fort, wenn sie 3 s lang ununterbrochen darüber liegt. Nutzt die vorhandenen Pausen (#789) und meldet sie an Recorder und Überwachung. Eine Pause von Hand setzt Auto-Pause nie automatisch fort. Anzeige „Automatisch pausiert · seit m:ss“.
- **Kilometeransage:** Mit eingeschalteten Sprachansagen bei jedem vollen Kilometer der Strecke: zu Fuß „Kilometer 3, 5:12 pro Kilometer, Puls 152.“ (Tempo des gerade beendeten Kilometers, Puls ohne Signal weggelassen), Rad „Kilometer 10, 28 km/h.“ (Ø-Geschwindigkeit des Kilometers, gerundet). Jeder Kilometer höchstens einmal, auch nach Neustart (gemerkt im Entwurf als `announcedKilometers`).
- **Beenden:** Der Controller liest die restlichen Punkte, dünnt auf 15.000 aus, berechnet Distanz, Höhe, Splits und Bestzeiten und speichert die Einheit mit `trackRecorded = true` und GPS-Distanz zusammen mit der Strecke in der lokalen Tabelle `cardio_tracks` (Drift, Schemaversion +1) in einer Transaktion mit `commitMutation`. Danach `discardGpsTrack`. Hat die Strecke keinen Punkt, speichert die App die Einheit ohne Strecke (`trackRecorded` false, Uhrdistanz wie bisher).
- **Distanzregel:** Mit Strecke gilt die GPS-Distanz; die Uhrdistanz (#831) wird nicht übernommen. Die Uhr zeigt während der Einheit die GPS-Distanz (`liveMeasuredDistanceMeters` nimmt sie vor der Uhrdistanz).
- **Upload:** Die lokale Tabelle merkt je Strecke `uploadState` (`pending`, `uploaded`, `rejected`) mit Versuchen und nächstem Versuch. Nach jedem erfolgreichen Sync-Lauf (auch ohne eigene Änderungen, damit die Warteschlange nach einem Neustart weiterläuft) lädt die App ausstehende Strecken hoch, deren Einheit der Server bestätigt hat (`serverVersion` > 0); `204` und `409` beenden den Upload, `400` beendet ihn als `rejected` (dieselbe Anfrage scheitert immer; die Strecke bleibt lokal), Netzfehler, 5xx und `404` versuchen es mit Backoff (30 s, verdoppelt, höchstens 1 h) erneut (eine auf dem Server gelöschte Einheit entfernt der nächste Pull samt Strecke); die Warteschlange liegt in der Datenbank und übersteht Neustarts.
- **Abruf:** Das Detail lädt eine fehlende Strecke einer Einheit mit `trackRecorded` per `GET` und speichert sie lokal (`uploaded`).
- **Löschen:** Löschen der Einheit löscht die lokale Strecke.

### 8. App: Ansichten

- **Live „Werte“:** GPS-Zustand oben rechts; Dauer groß; vier Kacheln „Distanz“, „Tempo“ (aktuell; Rad „km/h“), „Ø Tempo“ (Rad „Ø km/h“), „Puls“ mit Zone; Zonenband wie heute; Zeile „Letzter Kilometer · km 4 · 5:02“ (Rad „· 28 km/h“); Seitenpunkte; „Pause“ und „Beenden“ wie heute. Ab Textgröße 1,3 stehen die Kacheln untereinander (wie `_LiveStats`). VoiceOver „Tempo 5 Minuten 12 pro Kilometer“, „GPS gut“.
- **Live „Karte“:** `GainerTrackMap` live (Linie, aktuelle Position, folgt bis zum ersten Verschieben, dann Knopf „Zurück zur Position“); meldet die Karte einen Ladefehler oder fehlt sie (Tests), zeigt die App die Linie als Flutter-Zeichnung auf leerem Grund und „Karte ohne Verbindung. Die Aufzeichnung läuft weiter.“; darunter Distanz, Tempo, Puls.
- **Auto-Pause:** „Automatisch pausiert · seit 0:24“, Dauer ausgegraut, Tempo „–“, „Fortsetzen“ und „Beenden“.
- **Detail:** Kopf mit Kennzahlen „km · GPS“, aktive Zeit, „Ø /km“ (Rad „Ø km/h“), „Anstieg“, „Ø Puls“, Energie mit Herkunft; Karte (`GainerTrackMap` detail: Linie nach Tempo gefärbt vom langsamsten bis schnellsten Zehntel, Kilometermarken, Start und Ziel, Legende „langsamer – schneller“, Antippen öffnet Vollbild), Hinweis „Distanz gemessen per GPS“; ohne lokale und abrufbare Strecke „Strecke ohne Verbindung nicht verfügbar“; Splits (km, Tempo, Balken, Puls, Anstieg; schnellster Kilometer hervorgehoben, Rest als letzte Zeile); Höhenprofil (Höhe über Distanz mit „Anstieg N m · Abstieg N m“); Bestzeiten mit „Neue Bestzeit“; Pulskurve und Zonen wie heute; Export „In Apple Health gesichert (mit Strecke)“ bzw. „(ohne Strecke)“.
- **Bearbeiten:** Bei `trackRecorded` ist die Distanz nicht änderbar (Hinweis „Gemessen per GPS“); Energie und Notiz wie heute.
- **Einstellungen:** Abschnitt „Draußen“ mit „Auto-Pause“ (Erklärung „Pausiert, wenn du draußen stehen bleibst, und setzt fort, sobald du weiterläufst oder -fährst.“); unter „Sprache“ Fußnote zur Kilometeransage.
- **Karte nativ:** Platform View `gainer/track-map` (`MKMapView`) mit Creation-Params `{mode: 'live'|'detail', latitudesE6, longitudesE6, segmentStarts (Indizes), colors (ARGB je Punkt, nur detail), markers ([{latitudeE6, longitudeE6, label}]), interactive}` und Methodenkanal `gainer/track-map/<id>`: Dart → nativ `append` (neue Punkte live), `recenter`; nativ → Dart `loadFailed`, `loadFinished`, `userMoved`. Detail färbt je Segment mit `MKGradientPolylineRenderer.setColors(_:locations:)` (Anteile der Länge). Widget-Tests und Goldens nutzen die Flutter-Zeichnung.

### 9. Export und Import

- **Apple Health:** Einheiten mit Strecke bleiben beim bisherigen Speicherweg (Workout mit Proben, Pausen als Ereignisse), mit `HKMetadataKeyIndoorWorkout = false` und Sportart `.hiking`/`.cycling`/`.running`/`.walking`; danach ein eigener `HKWorkoutRouteBuilder` (`insertRouteData` mit `CLLocation`s in Teilen zu 500 Punkten, `finishRoute(with:metadata:)` mit Sync-Identifier und Version). Abweichung vom Issue-Text „über `HKWorkoutBuilder`“: Der Builder rechnet Distanz und Energie nur aus Proben, die er selbst hinzufügt; bei Uhrproben oder Uhrenergie schreibt Gainer keine eigenen Proben, das Workout hätte dann weder Distanz noch Energie (Spec verlangt beides). Ohne Route-Freigabe Workout ohne Route, `routeSaved = false`; scheitert das Speichern der Route, nimmt der Export Workout und Proben zurück und versucht es später erneut. Ersetzen einer Version löscht Gainers eigene Route der alten Version über die vorhandene Aufräumlogik mit. `HKSeriesType.workoutRoute()` nur in `phoneShare` von `GainerHealthTypes` (eigene Routen findet die Aufräumlogik auch ohne Leserecht; fremde Routen liest Gainer nicht), nicht in der Cardio-Freigabe (bestehende Nutzer exportieren ohne neue Freigabe weiter, dann ohne Strecke).
- **Strecke fehlt beim Export:** lokal nicht vorhanden und nicht abrufbar → Export fehlgeschlagen, wird wiederholt; 7 Tage nach Ende exportiert die App ohne Route.
- **Strava:** `ForCardio` schreibt je Trackpoint `Position` und `AltitudeMeters` und die Distanz aus der Strecke (kumuliert je Segment), Reihenfolge nach XSD (`Time`, `Position`, `AltitudeMeters`, `DistanceMeters`, `HeartRateBpm`). Puls je Trackpoint aus dem Puls-Intervall des Punkts. Eine Einheit mit `trackRecorded` wartet bis zu 7 Tage nach Ende auf die Strecke und geht danach ohne GPS hinaus.

### 10. MCP

- `get_cardio_session(sessionId, includeTrack = false)`: zusätzlich `hasTrack` (= `trackRecorded`), `elevationGainM`, `elevationLossM`, `splits`, `bestEfforts` (mit `isPersonalBest` wie in Entscheidung 4) und `routeSummary` (`pointCount`, `isLoop` bei Start-Ziel-Abstand < 200 m, `startToFinishMeters`, `maxDistanceFromStartMeters`; null, solange die Strecke nicht auf dem Server liegt). Mit `includeTrack: true` zusätzlich `track`: höchstens 1.000 Punkte `[offsetSeconds, latitude, longitude, altitudeM]` (Grad mit 6 Nachkommastellen, Höhe gerundet auf 0,1 m oder null), mit `thin(…, 1000)` vereinfacht.
- `list_cardio_sessions`: `hasTrack`, `elevationGainM`.
- Beschreibungen, `GainerMcpGuidance.Instructions` („Outdoor sessions recorded with GPS carry splits, elevation and best efforts; request coordinates with includeTrack only when the user asks about the route.“) und `fitness-data-principles` (Zeile „How was my cardio?“) ziehen mit. Die übrigen Treffer der Issue-Suche bleiben unverändert.

### 11. Datenschutz

Datenschutzerklärung (`deploy/Caddyfile`), Runner-`PrivacyInfo.xcprivacy` (`NSPrivacyCollectedDataTypePreciseLocation`, verknüpft, kein Tracking, App-Funktion; keine neue Required-Reason-API), Widget-Manifest unverändert (Widget und Live Activity zeigen keine Standortdaten), `Info.plist` (`NSLocationWhenInUseUsageDescription` „Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, für Karte, Distanz, Tempo und Splits.“, `UIBackgroundModes` + `location`, `NSHealthUpdateUsageDescription` nennt Strecken), App-Store-Angaben als Nachweis nach Merge. Inhalte wie im Issue unter „Datenschutz“.

## Risks / Trade-offs

- **Kein iOS-Build unter Linux** → Swift-Code nur per CI belegt; jede Swift-Änderung zeilenweise reviewt, XCTest für Recorder-Filter und Puffer.
- **Dart im Hintergrund** → Die Abfrage läuft nur weiter, solange iOS die App wegen der Standortaktualisierung nicht anhält; beendet iOS die App, fehlen Punkte bis zum nächsten Öffnen. Nachweis nach Merge prüft das.
- **Große Strecken im Sync** → bewusst nicht im Sync-Payload; eigener Upload mit 15.000 Punkten (~0,5 MB) unter 1 MB Request-Grenze.
- **Parallele PRs** (#832 Uhr, #833 Cardio-MCP, #824 Teilen) ändern dieselben Dateien; beim Merge `main` integrieren und die Protokollnummer neu wählen.

## Migration Plan

EF-Migration `AddCardioTracks` (neue Spalten an `cardio_sessions` und Tabelle `cardio_tracks`), Drift-Schemaversion +1 mit neuer Tabelle. Rückweg: Migration zurückrollen; Einheiten ohne Strecke bleiben gültig.

## Open Questions

Keine materiellen. Nachweis nach Merge (TestFlight, manuell): Lauf von 3 km mit gesperrtem Bildschirm, Pause und Flugmodus; danach App-Store-Datenschutzangaben „Genauer Standort“.
