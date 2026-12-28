# Proposal: Körperwerte aus Apple Health in SECURITY und README

## Why

`SECURITY.md` und `README.md` zählen auf, was Gainer aus Apple Health übernimmt. Gewicht, Körperfett, fettfreie Masse und seit #1217 die Taille fehlen dort, obwohl die App sie automatisch übernimmt (#1339).

## What Changes

- `SECURITY.md` nennt die vier Körperwerte bei den aus Apple Health übernommenen Daten.
- `README.md` nennt ihre automatische Übernahme unter „Check-in und Fortschritt“.

**Non-Goals:** App- und Servercode, `Info.plist`, Datenschutzseite und Privacy Manifeste. Die Cardio-Liste der README bleibt unverändert. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderung „Apple-Health-Daten in SECURITY und README“.

## Impact

- Nur `SECURITY.md` und `README.md`. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit und Datenschutz: Datenarten, Zwecke und Empfänger ändern sich nicht. Die Datenschutzseite nennt alle vier Werte bereits.
- Einordnung: Dokumentation der privaten Kernjourney.
