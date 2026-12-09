## 1. iPhone

- [x] 1.1 `NativeHeartRateMonitor`: Watch-Werte bis 60 s annehmen, Verbindungszustand nach letzter Empfangszeit (15 s); Zonenalarm und Live Activity zur Empfangszeit
- [x] 1.2 `NativeWatchConnectivity`: Mirroring-Handler, gespiegelte Sitzung halten, Daten wie WatchConnectivity-Nachrichten prüfen
- [x] 1.3 `AppDelegate`: Mirroring-Handler beim Start setzen (kein iOS-Hintergrundmodus, `workout-processing` gibt es nur unter watchOS)

## 2. Uhr

- [x] 2.1 `WatchWorkoutManager`: Sitzung nach dem Start spiegeln, Verbindungsstatus melden, Daten über die gespiegelte Sitzung senden
- [x] 2.2 `WatchPhoneLink`: Transportwahl mit WatchConnectivity als Rückfall, Erreichbarkeit aus beiden Verbindungen

## 3. Prüfung

- [x] 3.1 XCTests: Annahme bis 60 s, Verwerfen älter/zukünftig/rückwärts, Verbindungszustand nach Empfangszeit, Dekodierung gespiegelter Daten
