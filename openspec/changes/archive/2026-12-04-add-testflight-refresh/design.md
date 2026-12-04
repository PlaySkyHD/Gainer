# Design

## Context

`mobile.yml` lädt über den Job `signed-ipa` (Environment `ios-beta`) nach TestFlight hoch, bisher nur bei `workflow_dispatch` auf `main`. Bei `workflow_call` gilt der `github`-Kontext des Aufrufers, ein Aufruf aus einem `schedule`-Lauf würde `signed-ipa` deshalb überspringen. `scripts/testflight_whats_new.py` enthält einen JWT-Client für die App Store Connect API (`Client`, `find_app`, `wait_for_build`, `write_whats_new`, `verify`), den `release.yml` nutzt. Die Entscheidungen stammen aus dem Refinement von #635.

## Goals / Non-Goals

**Goals:**
- Rechtzeitiger Upload vor dem 90-Tage-Ablauf, frühestens 60 und spätestens etwa 67 Tage nach dem letzten Build.
- Zuweisung an die externe Gruppe und Einreichung zur Beta-Prüfung.
- Lesender Trockenlauf als Nachweis ohne Apple-Schreibzugriff.

**Non-Goals:**
- Keine eigene Signier- oder Upload-Logik; `mobile.yml` bleibt die einzige.
- Kein Anlegen von Gruppen, Variablen oder Beta-Beschreibungen.

## Decisions

- **Wiederverwendung per `workflow_call`.** `testflight-refresh.yml` ruft `mobile.yml` mit `upload_testflight: true`, der ermittelten `build_number` und `ref: ${{ github.sha }}` auf. In `mobile.yml` lassen `dispatch-guard` und `signed-ipa` zusätzlich `github.event_name == 'schedule'` zu; Main- und Ancestor-Prüfungen bleiben. Ein `schedule`-Lauf läuft immer auf dem Default-Branch. Verworfen: `gh workflow run` aus dem Cron (entkoppelt Status und Ausgaben).
- **Ein Skript, zwei Unterbefehle.** `scripts/testflight_refresh.py decide|distribute` importiert den Client aus `testflight_whats_new.py`; eine Verschiebung in ein eigenes Modul ist nicht nötig. `decide` sendet ausschließlich GET-Anfragen und schreibt `due`, `upload`, `build_number`, `age_days`, `version` und `group` nach `$GITHUB_OUTPUT` und in die Summary.
- **Upload-Entscheidung.** `upload` ist bei `schedule` gleich `due`, bei `workflow_dispatch` mit `dry_run=false` immer true (ohne Altersprüfung), bei `dry_run=true` immer false. Der Job `upload` prüft zusätzlich im Workflow, dass das Ereignis `schedule` oder ein Dispatch mit `dry_run == false` auf `main` ist, sodass ein Trockenlauf auch bei einem Skriptfehler keinen Build startet.
- **Kein Build vorhanden gilt als fällig.** Ohne testbaren Build gibt es für Tester nichts zu installieren; der Fall ist praktisch nur bei einer neuen App relevant.
- **Alter in ganzen Tagen.** `age_days = floor((jetzt - uploadedDate) / 86400)`, fällig ab 60.
- **Build-Nummer.** Alle Builds der Ziel-Version werden über `GET /v1/builds` mit `filter[preReleaseVersion.version]` gelesen (Paginierung über `links.next`). Der größte erste Teil plus eins; über 9999 Fehler vor dem Upload.
- **Ziel-Version.** Höchster `v*`-Tag aus `git ls-remote --tags --refs origin`, sonst `pubspec.yaml`, wie im Schritt „Resolve marketing version“ von `mobile.yml`. `marketing_version` bleibt beim Aufruf leer, sodass `mobile.yml` dieselbe Version ermittelt; `distribute` bekommt die Version aus `decide`.
- **Gruppe früh prüfen.** `decide` löst `TESTFLIGHT_EXTERNAL_GROUP` per `filter[name]` mit exaktem Namensvergleich auf und bricht bei interner oder fehlender Gruppe ab, bevor ein Build startet. `distribute` löst sie erneut auf. Leere Variable: Hinweis, keine Zuweisung, keine Einreichung.
- **Einreichung.** `POST /v1/betaAppReviewSubmissions` erwartet 201. Bei 409 prüft das Skript über `GET /v1/builds/{id}/betaAppReviewSubmission`, ob schon eine Einreichung besteht; nur dann gilt der Lauf als Erfolg, sonst scheitert er mit der API-Meldung (etwa fehlende Beta-Beschreibung).
- **Concurrency.** Gruppe `testflight-refresh` ohne Abbruch, damit ein laufender Upload nicht abgebrochen wird.

## Risks / Trade-offs

- GitHub deaktiviert Schedules in öffentlichen Repos nach 60 Tagen ohne Aktivität. Das RUNBOOK beschreibt die Wiederaktivierung.
- Jeder Refresh hebt die Build-Nummer der Version; ein späterer manueller Upload derselben Version braucht eine größere Nummer (RUNBOOK-Hinweis).
- Zwischen `decide` und `mobile.yml` könnte ein neuer `v*`-Tag entstehen; dann passt die Build-Nummer womöglich nicht zur Version. Das Fenster ist kurz, und ein Release setzt die Uhr ohnehin zurück; `distribute` findet den Build dann nicht und der Lauf endet rot.
