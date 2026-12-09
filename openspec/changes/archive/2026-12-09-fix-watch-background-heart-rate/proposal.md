# Proposal

## Why

Mit der Apple Watch als Pulsquelle bekommt das iPhone keine Pulswerte mehr, sobald das Display der Uhr ausgeht (beobachtet auf einer Apple Watch SE ohne Always-On bei der Ruhemessung, Issue #802). Die Uhr misst weiter, das iPhone zeigt „Kein Signal“. Pulswerte gehen bisher nur per `WCSession.sendMessage` ans iPhone, und das iPhone verwirft jeden Wert, der älter als 10 s ist.

## What Changes

- Die Uhr spiegelt ihre Workout-Sitzung aufs iPhone (`startMirroringToCompanionDevice`, watchOS 10) und sendet Puls und Befehle über `sendToRemoteWorkoutSession(data:)`. Ohne gespiegelte Verbindung bleibt `WCSession.sendMessage` der Rückfall. Für die Bedienelemente der Uhr gilt das iPhone als erreichbar, wenn eine der beiden Verbindungen besteht.
- Das iPhone setzt beim Start `workoutSessionMirroringStartHandler`, übernimmt die gespiegelte Sitzung (auch nach einem Reconnect) und wertet ihre Daten mit derselben Prüfung wie WatchConnectivity-Nachrichten aus. Einen eigenen Hintergrundmodus braucht das iPhone dafür nicht; `workout-processing` ist unter iOS ungültig (App-Store-Validierung, Fehler 90112).
- Das iPhone nimmt Uhr-Werte bis 60 s Alter an statt bis 10 s. „Verbunden“ gilt, solange der letzte Empfang höchstens 15 s zurückliegt. Nie in der Zukunft, nie rückwärts bleibt.
- Unverändert: Wire-Format, Zustand iPhone → Uhr über Application Context und `sendMessage`, kein Workout der Uhr in Apple Health, Server und Sync-Protokoll.
- Gegenüber dem Design in #802 bewusst weggelassen: Die Uhr sendet weiterhin pro Builder-Rückruf den jüngsten Wert, keine Liste aller Proben. Lücken bleiben Lücken wie beim Gurt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: neue Anforderungen „Pulswerte der Uhr bei ausgeschaltetem Display“ und „Verspätete Pulswerte der Uhr“.
