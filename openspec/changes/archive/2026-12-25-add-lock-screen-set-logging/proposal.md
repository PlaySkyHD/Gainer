## Why

Ohne Apple Watch muss der Nutzer für jeden Satz das iPhone entsperren und die App öffnen (#1188). Die Live-Aktivität zeigt den Satz schon, nimmt aber keine Eingabe an.

## What Changes

- Bedienzeile auf der Sperrbildschirm-Karte und in der erweiterten Dynamic Island: Werte in Schritten anpassen, Satz abhaken, ohne die App zu öffnen.
- Der Befehl läuft über dieselben Prüfregeln wie „Satz erledigt“ der Uhr.
- Bestätigt die App nicht, zeigt die Karte das statt eines Erfolgs.
- Der automatische Pausenstart greift auch, wenn die vorige Pause bei angehaltener App abgelaufen ist.
- Startet iOS die App bei gesperrtem iPhone, bleibt der Nutzer nach dem Entsperren angemeldet.
- Die Fußzeile im Trainingsmenü beschreibt, was die Live-Aktivität zeigt und kann.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-session`: Satz und Werte auf dem Sperrbildschirm, unbestätigter Satz.
- `rest-timer`: Bedienzeile, Layout und Datenschutz der Live Activity, Pausenstart nach Ablauf.
- `ios-app`: eng begrenzte Ausnahme für fachliche Änderungen aus Systemoberflächen.

## Non-Goals

Pausentasten und Trainingsende auf der Karte, Rückgängig, RIR, Stoppuhr, Knöpfe in der Cardio-Aktivität, Erfassen bei beendeter App über eine zweite Flutter-Engine.
