# Proposal

## Why

Persönliche Angaben (Alter, maximale Herzfrequenz, Ruhepuls, Gewichtseinheit) liegen verstreut in den Cardio- und Trainingseinstellungen und nur auf dem Gerät. #413 hat das synchronisierte Profil gebaut, aber keine Oberfläche. Der Kalorienrechner (#416) braucht Geburtsdatum, Größe und Geschlecht an einer festen Stelle (#424).

## What Changes

- Neue Seite „Persönliche Daten“ unter Mehr (Konto-Karte und Gruppe „Über dich“) mit Basisdaten, Herz und Einheiten. Jede Änderung geht sofort über das Profil-Repository, offline lokal.
- Fehlen Pflichtangaben eines bestätigten Profilstands, öffnet sich die Seite einmal je Konto von selbst (Vollbild mit „Später“), nie über einem Training, einer Cardio-Einheit oder einem anderen Vollbild. Danach zeigen die Übersicht eine Hinweiskarte und Mehr einen roten Punkt, bis alles eingetragen ist.
- Einmalige Übernahme der lokalen Max-HF, des Ruhepulses und einer gewählten Einheit lbs je Konto, nur über `fillMissingOnly`. Abgeschlossen erst nach Serverbestätigung; bis dahin gelten die lokalen Werte als Rückfall. Das alte Alter wird nur ein Hinweis mit passendem Startjahr im Datumswähler.
- Cardio (Zonen, Schätzung, Live, HRV-Übernahme) liest Max-HF, Ruhepuls und Alter aus dem Profil; die Cardio-Einstellungen verlieren die drei Eingaben und zeigen „Herzdaten“. Training und Check-in lesen die Gewichtseinheit aus dem Profil; die Trainingsmenüs verweisen auf die Seite.
- Regel in `mobile.instructions.md`: neue persönliche Angaben gehören in `UserProfile` und die Seite.

## Capabilities

### Modified Capabilities

- `body-tracking`: geändert „Persönliche Daten“ (Szenario zur Seite); neu „Seite Persönliche Daten“, „Hinweis bei fehlenden persönlichen Daten“ und „Übernahme lokaler persönlicher Daten“.
- `cardio`: geändert „Zonen-Empfehlung“ (Quelle Profil, keine Eingaben mehr in den Cardio-Einstellungen).
- `training-session`: geändert „Gewichtseinheit“ (Quelle Profil, Verweis aus dem Training).

## Impact

- App: `data/repositories/profile` (`PersonalData`, `profile_migration.dart`), `ui/features/profile`, Mehr-Screen, Übersicht, Cardio- und Trainingseinstellungen, `CardioPreferences` und `TrainingPreferences` (schreiben die alten Felder nicht mehr), Trainingszusammenfassung, `MobileAuthController`, `SyncRunReport.pullCompleted`.
- Kein Backend-, OpenAPI- oder MCP-Umbau: Profil, `fillMissingOnly` und MCP kamen mit #413.
