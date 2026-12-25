## Why

Schlaf kommt nur über das Check-in-Formular, Ruhepuls und HRV nur über die geführte Messung (#1187). Die Schlafbremse wirkt deshalb nur nach einem gespeicherten Check-in, und niemand sieht, ob ein Wert vom eigenen Schnitt abweicht.

## What Changes

- Die App übernimmt Schlaf, Ruhepuls und HRV (SDNN) je Tag automatisch aus Apple Health, in eine eigene Sync-Ressource `DailyRecoveryDay`. Check-ins bleiben unberührt.
- App und Server vergleichen jeden Wert getrennt mit dem eigenen Schnitt (`recovery-baseline-v1`); kein gemeinsamer Score.
- Der Check-in-Tab zeigt die Gruppe „Erholung“, die Übersicht die übernommenen Werte.
- Trainingsanalyse v4: Die Schlafbremse nutzt auch Schlaf aus Apple Health. Sind Ruhepuls und HRV am selben Tag beide auffällig schlechter, wird „Gewicht erhöhen“ zu „Gewicht halten“.
- MCP: neues Tool `get_recovery`, Bremswerte in `get_training_analysis`, angepasste Skills.
- Health-Freigabe, Berechtigungstext und `/datenschutz` nennen den Ruhepuls und den Zweck.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `body-tracking`: Übernahme, Speicherung, Vergleich und Anzeige der Erholungswerte.
- `training-statistics`: Schlaf aus Apple Health, Erholungsbremse, Version v4.
- `overview`: Erholungswerte des Tages, neuer Hinweis in „Heute wichtig“.
- `training-session`: Hinweiszeile mit Erholungsbremse, Ausblick ohne Bremsen.
- `ai-connector`: `get_recovery`, Bremswerte und Version v4 in der Analyse.
- `offline-sync`: neue Ressource mit Mindestprotokoll; neu angelegte Tage aus Apple Health führen zwei Geräte ohne Basis zusammen (auch Tagesaktivität).
- `ios-app`: Datenschutzseite.

## Non-Goals

Gemeinsamer Score, Herkunft der Check-in-Werte (#889), Verlaufsdiagramm, Hintergrund-Übernahme, geteilte Seiten, Watch und Widget.
