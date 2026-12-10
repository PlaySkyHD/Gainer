# Design

## Context

Siehe proposal.md („Why“). Heute fragen sieben Stellen getrennt: `NativeHealthKit` (Gewicht lesen, Check-in, Workout schreiben, Cardio schreiben), `NativeHealthActivity` (Aktivitätsimport), `NativeHeartRateVariability` (HRV) und `WatchWorkoutManager` (Uhr). Jede Methode hat eine eigene Pigeon-Methode und einen eigenen Dart-Port; die Dart-Auslöser rufen sie direkt auf. Zwei Installationsmerker (`InstallationHealthImportAuthorizationFlag`, Schlüssel für Aktivitätsimport und Gewicht gelesen) schalten die automatischen Läufe erst nach einer Anfrage frei.

HealthKit zeigt das Blatt nur, wenn eine Anfrage einen noch nicht entschiedenen Typ enthält, und meldet über `statusForAuthorizationRequest(toShare:read:)` ohne Dialog, ob eine Anfrage noch etwas fragen würde (`.shouldRequest`). Ob Lesen erlaubt ist, verrät HealthKit nicht. Die Uhr fragt seit watchOS 6 selbst auf der Uhr.

## Goals / Non-Goals

**Goals:**
- Eine Quelle für alle angefragten Typen, aus der Dialog und Statusprüfungen lesen.
- Genau ein `requestAuthorization(toShare:read:)` im Runner und eines im Watch-Target.
- Ein Dart-Dienst als einziger Weg zur Anfrage, mit einem laufenden Future für gleichzeitige Auslöser.

**Non-Goals:**
- Kein neuer Typ, keine Änderung der Lese- und Schreibwege, der Schalter oder der Importlogik.
- Kein Sync, kein Server, keine Datenbankmigration (die Merker liegen schon in `installationMetadata`).

## Decisions

### Typvertrag als Swift-`enum` mit vier Mengen und benannten Teilmengen

`GainerHealthTypes` liegt in `ios/Shared/` wie `GainerWatchContracts.swift` und ist in den Sources-Phasen von Runner und GainerWatch eingetragen. Die vier öffentlichen Mengen sind `phoneRead`, `phoneShare`, `watchRead` und `watchShare`. `phoneRead` und `phoneShare` entstehen als Vereinigung benannter Teilmengen der Funktionen (Check-in lesen/schreiben, Aktivitätsimport lesen, HRV lesen, Cardio schreiben). So ist jede Teilmenge per Konstruktion enthalten, und `cardioShare` dient weiter dem Status-Check `workoutSyncAuthorizationPending`. Die Typen entstehen über die nicht-optionalen Initialisierer (`HKQuantityType(.heartRate)`, `HKCategoryType(.sleepAnalysis)`, `HKObjectType.workoutType()`), die ab iOS 15/watchOS 8 bestehen; das Deployment-Ziel ist iOS 17.

Alternative: Mengen weiter je Funktion und eine Vereinigung zur Laufzeit. Verworfen, weil Dialog und Prüfung dann wieder an mehreren Orten entstehen.

### Native Anfrage in `NativeHealthKit`, alte Anfragemethoden entfallen

`NativeHealthKit.requestHealthAuthorization()` fragt `phoneShare`/`phoneRead` in einem Aufruf an; `healthAuthorizationPending()` liefert `statusForAuthorizationRequest(toShare: phoneShare, read: phoneRead) == .shouldRequest` und ohne Apple Health `false`. Die Pigeon-Methoden `requestBodyMassReadAuthorization`, `requestCheckInAuthorization`, `requestWorkoutWriteAuthorization`, `requestCardioWriteAuthorization`, `requestHeartRateVariabilityAuthorization` (MobilePlatformApi) und `requestActivityImportAuthorization` (HealthActivityApi) entfallen samt nativer Implementierung. App und nativer Code erscheinen immer gemeinsam, deshalb ist keine Übergangsfrist nötig. `workoutWriteAccess` und `workoutSyncAuthorizationPending` bleiben als dialogfreie Statusprüfungen.

Alternative: die alten Methoden behalten und intern auf die neue umleiten. Verworfen, weil dann sechs gleichwertige Wege bestehen blieben, die das Akzeptanzkriterium zum einzigen `requestAuthorization`-Aufruf nicht verletzen, aber Dart-Auslöser weiter am Dienst vorbei fragen könnten.

### Dart-Dienst `HealthAuthorization`

`lib/data/repositories/health/health_authorization.dart` nimmt einen neuen Port `HealthAuthorizationPlatform` (`isAvailable`, `healthAuthorizationPending`, `requestHealthAuthorization`) und besitzt die beiden vorhandenen Installationsmerker als `activityImportRequested` und `weightReadRequested`. Aktivitätsimport und Gewichtsübernahme lesen ihren Merker dort und verlieren ihren eigenen Merker-Parameter; ohne übergebene Merker (Tests, Screenshots) gelten flüchtige.

- `request()` liefert `false` ohne Apple Health. Sonst fragt es nur, wenn `pending()` wahr ist, setzt danach beide Merker und liefert `true`. Gleichzeitige Aufrufe teilen sich ein laufendes Future (Regel „Prüfen-dann-Anlegen serialisieren“). Ein Plattformfehler geht an den Aufrufer; ein Fehler beim Merken nicht, er verhindert nur die automatischen Läufe.
- `status()` liefert `unavailable`, `connected` (nichts offen), `notConnected` (offen, kein Merker gesetzt) oder `newTypes` (offen, mindestens ein Merker gesetzt). Ein gesetzter Merker belegt eine frühere Anfrage, auch aus einer älteren App-Version.
- Der Dienst ist ein `ChangeNotifier` und meldet sich nach jeder Anfrage, auch nach einem Fehler. So liest „Mehr → Apple Health“ seinen Stand auch dann neu, wenn ein anderer Auslöser gefragt hat (etwa „Gewichte laden“); iOS meldet nach dem Blatt nicht verlässlich eine Rückkehr in die App. Er lebt so lange wie das Konto-Scope und wird nicht verworfen, damit eine noch laufende Anfrage nicht an einen verworfenen Notifier meldet.

`HealthPlatform` implementiert `HealthAuthorizationPlatform`, damit der vorhandene `PigeonNativeFeaturesPlatform` und die Test-Fakes beide Rollen tragen. Eine Instanz je Konto-Scope entsteht im `MobileAuthController`, liegt als `AccountScope.healthAuthorization` bereit und geht an Check-in-Koordinator, `HealthReviewCoordinator` (Gewichtsimport, Workout-Export), `HealthWeightSync` (Schalter), `HealthActivityImporter` (`requestAccessAndRun`), `CardioHealthExporter` (manueller Export) und `WatchSessionCoordinator` (`beginMeasurement`). `HealthWorkoutAutoExporter` (`afterUserFinished`) nutzt die Instanz seines `HealthReviewCoordinator`. Die Ports `HealthActivityPlatform`, `CardioHealthPlatform`, `HealthWorkoutSyncPlatform` und `WatchPlatform` verlieren ihre Anfragemethoden.

Keine Parameterliste wächst (Sonar S107): Importer und Gewichtsübernahme tauschen ihren Merker gegen den Dienst, der Auto-Export bekommt keinen neuen Parameter, und `WatchSessionCoordinator` bündelt seine beiden Navigations-Callbacks in einem Record (`open: (cardio: …, workout: …)`).

Jeder Auslöser behält seine eigenen Vorbedingungen: Der Check-in fragt nur mit verfügbarem Health, der Auto-Export nur mit eingeschaltetem Schalter und nicht verweigertem Workout-Schreibrecht, der Abbruch des Export-Dialogs fragt nicht. Automatische Läufe (Start, Rückkehr, Sync) rufen `request()` nie auf.

Alternative: Merker durch einen neuen dritten Merker ersetzen. Verworfen, weil die vorhandenen Merker die automatischen Läufe schon steuern und ältere Installationen so ohne Migration weiterlaufen.

### Abschnitt „Verbindung“ als eigenes Widget

`HealthConnectionSection` (eigene Datei unter `lib/ui/features/body/health/`) liest `status()` beim Aufbau, nach jeder Meldung des Dienstes und über einen `AppLifecycleListener` bei jeder Rückkehr, ohne Dialog; nur das zuletzt gestartete Lesen gilt. Die Aktion („Apple Health verbinden“ bzw. „Freigaben ergänzen“) ruft `request()`, den neuen Stand liest die Meldung danach; während der Anfrage zeigt die Zeile einen Ladeindikator, ein Fehler erscheint als `GainerErrorText` unter dem Abschnitt. Der Statustext steht als `value` einer `GainerListRow` („Status“ · „Verbunden“/„Neue Daten“). `unavailable` und ein noch unbekannter Stand zeigen nichts. Der Screen bekommt die Instanz als optionalen Parameter; ohne sie (andere Plattformen, ältere Tests) fehlt der Abschnitt. Nach jeder Meldung liest auch der Screen die Freigabe-Stände der übrigen Abschnitte neu (Beschriftung von „Aktivität übernehmen“, Fußtexte), ohne zu fragen.

### Watch-App

`WatchWorkoutManager.start` fragt `GainerHealthTypes.watchShare`/`watchRead` an (heute dieselben Typen: Workout schreiben, Puls lesen). Es bleibt der einzige `requestAuthorization`-Aufruf im Watch-Target.

## Risks / Trade-offs

- [Das erste Blatt zeigt auch Typen ohne Bezug zur gerade genutzten Funktion] → bewusste Produktentscheidung 815-1 = A; der Fußtext unter „Apple Health verbinden“ erklärt, dass sich Einzelnes abwählen lässt.
- [Nutzer älterer Versionen sehen nach dem Update einmal ein Blatt mit den Typen, nach denen Gainer sie noch nie gefragt hat] → gewollt („Neue Typen nach einem Update“); der Abschnitt zeigt dafür „Neue Daten“.
- [Wer bisher nur Workout-Export, Cardio-Export oder die Ruhemessung genutzt hat, sieht nach dem Update „Apple Health verbinden“ statt „Neue Daten“] → bekannte Grenze: Diese alten Einzelanfragen setzten keinen Merker, und `status()` erkennt eine frühere Anfrage nur an den beiden Merkern. Es betrifft nur Text und Fußtext; die Anfrage selbst ist dieselbe.
- [Jede gebündelte Anfrage schaltet auch den automatischen Aktivitätsimport frei, der keinen eigenen Schalter hat] → gewollt nach Soll 4 und AK5 des Issues („einmal und dann fertig“); Änderungen an Schaltern und Importlogik liegen außerhalb des Umfangs. Abstellen lässt sich der Import über die iOS-Freigabe.
- [„Verbunden“ heißt nur „alles gefragt“, nicht „alles erlaubt“] → der Fußtext sagt, dass iOS Leserechte nicht verrät; ein verweigertes Schreibrecht erklärt weiter „Trainings sichern“.
- [Swift baut unter Linux nicht] → `swiftc -parse` lokal, Build und XCTest in der CI; Swift-Diff zeilenweise reviewen.

## Migration Plan

Keine Datenmigration. Nach dem Update gelten die vorhandenen Merker weiter. Rückweg: Revert des PRs; die getrennten Anfragen kehren zurück, gesetzte Merker bleiben gültig.
