# Tasks

## 1. Notes-Format

- [x] 1.1 `scripts/release_app_notes.py` mit `app_notes(body, version)` und `whats_new_text(notes)`; Prüfung: `tests/skills/test_release_app_notes.py` (Abschnittsauswahl und Reihenfolge, Folgezeilen, Auszeichnung, Marker/HTML-Kommentar, nur `Intern`, leere Eingabe, Kürzung an 4000 an ganzen Punkten).

## 2. Release-Workflow

- [x] 2.1 `release_guard.py` schreibt im Validierungsmodus `app_notes` (einzeiliges JSON) und `has_app_notes`; Prüfung: Erweiterung von `tests/skills/test_release_guard.py`.
- [x] 2.2 `release.yml`: Outputs von `validate`, `release_notes` an `ios`, neuer Job `testflight-notes` (`needs: [validate, ios]`, `ios-beta`, Bedingung `has_app_notes`, Secrets nur in `env:`), `publish` unverändert; Prüfung: `tests/skills/test_release_workflow.py`.
- [x] 2.3 `mobile.yml`: `workflow_call`-Input `release_notes`, Schritt zum Prüfen und Schreiben des Assets vor `flutter build ios --config-only`, Job-Output `build_number` aus `build-version` und `workflow_call`-Output; Prüfung: Struktur- und Schritt-Tests in `tests/skills/test_release_workflow.py` (gültige Notes, ungültiges JSON, falsche Version, kein `${{ inputs.release_notes }}` in `run:`).

## 3. TestFlight-Skript

- [x] 3.1 `scripts/testflight_whats_new.py` mit JWT per `openssl`, Warten auf `VALID`, PATCH/POST/409, Rücklesen, Wiederholung bei 429/5xx; Prüfung: `tests/skills/test_testflight_whats_new.py` mit injiziertem Transport, Uhr und Schlaf, Wegwerf-Schlüssel und `openssl dgst -verify`, keine Schlüsseldaten in der Ausgabe.

## 4. App

- [x] 4.1 Asset `apps/mobile/assets/release_notes/release_notes.json` mit `{}` und Eintrag in `pubspec.yaml`; Modell `ReleaseNotes`, Lader und Versionsvergleich; Prüfung: Unit-Tests in `apps/mobile/test/domain/release_notes_test.dart`.
- [x] 4.2 `InstallationReleaseNotesSeenStore` und `restoredAccountAtStartup` im `MobileAuthController`; Prüfung: Widget-Tests der Entscheidungstabelle.
- [x] 4.3 `ReleaseNotesPrompt` und Sheet in `lib/ui/features/release_notes/`, Einbau in `_home()`; Prüfung: Widget-Tests in `apps/mobile/test/ui/release_notes/` für alle Zeilen der Entscheidungstabelle, Schließen per Button, X, Wischen und Hintergrund, Einladung offen und Einladung bei offenem Sheet, Kontowechsel, Semantics der Überschriften und größte Textgröße (3,1) mit Scrollen und erreichbarem Button. Abweichung: kein Golden, weil die Referenz-PNGs nur auf x86-64-Linux entstehen dürfen und die Umsetzung auf ARM lief; das Layout bei größter Schrift prüfen die Widget-Tests, die Bewertung erfolgt auf dem Gerät.

## 5. Dokumentation und Abschluss

- [x] 5.1 `deploy/RUNBOOK.md` (Abschnitt „Release“) und `.agents/skills/release/SKILL.md` ergänzen; Prüfung: `python3 scripts/check_skill_layers.py` und Skill-Tests.
- [x] 5.2 Lokale Prüfungen: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `flutter analyze`, `dart format --set-exit-if-changed lib test`, betroffene Flutter-Tests (`test/ui`, `test/mobile_shell_test.dart`, `test/data/services/mobile_auth_controller_test.dart` ohne Goldens; Beleg: 3138 Tests grün, 1 übersprungen). Die grünen PR-Checks einschließlich Goldens belegt die PR-Delivery.
