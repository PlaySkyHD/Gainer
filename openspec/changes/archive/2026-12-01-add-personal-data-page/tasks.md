# Tasks

## 1. Daten

- [x] 1.1 `PersonalData` je Konto (Profil, Rückfall auf alte Werte, bestätigter Profilstand, Hinweis-Flag) und Verdrahtung in `MobileAuthController`/`AccountScope`. Prüfung: `test/data/profile`, `test/data/services/mobile_auth_controller_test.dart` grün.
- [x] 1.2 Übernahme `profile_migration.dart` nur über `fillMissing`, Abschluss nach Serverbestätigung. Prüfung: `test/data/profile/profile_migration_test.dart` grün (offline, Abbruch vor/nach Queue, Wiederholung, zwei Geräte, Profilwert vorhanden, Standard kg, Alter, geleertes Feld, fremdes Konto).
- [x] 1.3 `CardioPreferences` und `TrainingPreferences` lesen aus dem Profil und schreiben die alten Felder nicht mehr; HRV-Übernahme schreibt ins Profil. Prüfung: `test/data/training`, `test/ui/cardio` grün.

## 2. Oberfläche

- [x] 2.1 Seite „Persönliche Daten“ mit ViewModel, Sheets und Datumswähler. Prüfung: `test/ui/profile/personal_data_screen_test.dart` grün, Goldens hell und dunkel, Textgröße 1,3 und 2.
- [x] 2.2 Mehr (Konto-Karte, „Über dich“, roter Punkt), Hinweiskarte auf der Übersicht, einmaliges Öffnen. Prüfung: `test/ui/profile/personal_data_shell_test.dart`, `personal_data_prompt_test.dart` grün.
- [x] 2.3 Cardio-Einstellungen mit „Herzdaten“, Hinweise auf fehlende Zonen, Verweis in den Trainingsmenüs. Prüfung: `test/ui/cardio`, betroffene `test/ui/training`-Dateien grün.

## 3. Regeln und Spec

- [x] 3.1 Zeile in `.agents/instructions/mobile.instructions.md`.
- [x] 3.2 `openspec validate add-personal-data-page --strict` und nach dem Archivieren `openspec validate --specs --strict` grün.
