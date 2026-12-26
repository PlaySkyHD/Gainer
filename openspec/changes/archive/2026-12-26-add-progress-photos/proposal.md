## Why

Fotos zeigen Veränderungen, die Waage und Maßband nicht zeigen (#1216, Teil von #1191). Der Nutzer will sie mit fester Perspektive aufnehmen und zwei Tage vergleichen, ohne dass sie das iPhone verlassen.

## What Changes

- Fortschrittsfotos „Vorne“, „Seite“ und „Hinten“, je Tag und Perspektive eines, aus Kamera oder Mediathek.
- Seite „Fortschrittsfotos“ im Check-in-Tab, Einzelansicht mit Zoom, Vergleich zweier Tage, Ändern und Löschen.
- Ablage nur als Datei im App-Ordner des Kontos: ohne Metadaten, nur bei entsperrtem iPhone lesbar, im iPhone-Backup enthalten. Kein Sync, kein Server, keine KI, kein Teilen.
- Kontolöschung entfernt die Fotos vom iPhone.
- Datenschutzseite, Export-Seite, Kamera-Hinweis und Anweisungen für Assistenten nennen den Speicherort.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: Speichern, Hinzufügen, Ansehen, Ändern, Löschen und Vergleichen der Fotos.
- `account-access`: Trennung je Konto, Kontolöschung, Hinweis beim Datenexport.
- `ios-app`: Datenschutzseite und Kamera-Hinweis.
- `ai-connector`: Fotos als Ausnahme der Parität.

## Non-Goals

Face-ID-Sperre, Selbstauslöser, Schablone bei der Aufnahme, Teilen oder Export einzelner Fotos, Bearbeiten, Zuschneiden, Analyse, Android, iCloud-Sync.
