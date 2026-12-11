# Tasks

## 1. CI

- [x] 1.1 `ci.yml` mit `changes`, `lint`, `backend` (Sonar), `checks`, `images`, `backup`, `mobile`; `scripts/ci_changes.py`. Prüfung: `test_ci_changes` (Sonar-Abdeckung, Dart, Swift, Skill-Text, CI-Definition).
- [x] 1.2 `mobile.yml` als aufgerufener Workflow mit `skip_native` und `sonar`, Flutter-Tests einmal mit Goldens und Coverage, `app-analysis`. Prüfung: actionlint, `test_release_workflow`, `test_workflow_checkout_refs`.
- [x] 1.3 Workflows `openspec`, `skills`, `sonar-backend`, `sonar-app`, `backup-drill`, `ios-signing-diagnostics` gelöscht; Schutzfunktionen in design.md.
- [x] 1.4 `timeout-minutes` ≤ 12 je PR-Job. Prüfung: `test_ci_budget`, gegenprobiert mit 60 Minuten.
- [x] 1.5 `pr_wait.py`: `PULL_REQUEST_WORKFLOWS`, Sonar über Jobs. Prüfung: `test_pr_wait`.

## 2. Statische Analyse

- [x] 2.1 `pyproject.toml`, `tools/lint/requirements.*`, `scripts/lint.sh`, Ruff-Format im Commit-Hook, Dependabot `pip`. Prüfung: `scripts/lint.sh` ohne Befund.
- [x] 2.2 zizmor-Befunde: `persist-credentials`, `secrets: inherit`, Bot-Bedingung, Template-Injection.

## 3. Tests und Regeln

- [x] 3.1 Testrichtlinie `.agents/instructions/testing.instructions.md`.
- [x] 3.2 Wortlaut-Tests unter `tests/skills` und Wortlaut-Greps im Edge-Smoke gelöscht.
- [x] 3.3 Instructions, Skills, READMEs und Runbook auf `ci.yml` umgestellt; Sonar-Regeln, die Ruff und complexipy prüfen, aus `agent-config.instructions.md` entfernt.

## 4. App

- [x] 4.1 Strengere Analyzer-Einstellungen für `lib` (`strict-casts`, `strict-inference`, `strict-raw-types`, `avoid_dynamic_calls`, `unawaited_futures` u. a.), Befunde behoben; für `test/` gelockert. Prüfung: `flutter analyze` ohne Befund.
- [x] 4.2 `tools/dart-complexity/lints.dart` mit Schichtgrenzen, Cupertino, Kopieren, Haptik, synchronisierten Tabellen, S3358, S107-Baseline und Erreichbarkeit in `Verify-Mobile.ps1`. Prüfung: Werkzeugtests, bewusste Verstöße in `lib` rot, Mutation der Regeln rot; 0 Verstöße im aktuellen `lib`.
- [x] 4.3 `unused.dart` als Bericht; vier ungenutzte Deklarationen gelöscht.
- [x] 4.4 Durch Prüfungen erzwungene Sätze aus `mobile.instructions.md` entfernt.
- [x] 4.5 App-UI-Tests entrümpelt (Ernährung, Körper, Profil, Privatsphäre, Wochenrückschau, Übersicht): 1321 → 1078 Tests, 115 → 51 Goldens; große Schrift prüft ein Widget-Test ohne Bild. Prüfung: Partition grün, `flutter analyze` ohne Befund.
- [x] 4.6 Training-, Cardio- und Kalendertests entrümpelt: 1709 → 1104 Tests, 165 → 89 Goldens, Testzeit −26 bis −29 %. Prüfung: Partition grün, jedes verbliebene PNG referenziert.
- [x] 4.7 Core-, Zugangs-, Daten- und Domänentests entrümpelt: 4977 → 3290 Testläufe, 240 → 46 Goldens; XCTests 202 → 197, drei bisher nie gelaufene Tests in `RunnerTests` verschoben. Prüfung: Partition grün, `check_ios_sources.py` ohne Befund.

## 5. Backend

- [x] 5.1 `AnalysisLevel latest-recommended`, Code-Style im Build, IDE0005/0051/0052/0059/0060, CA2016, CA1852 als Warnung; CA1305 und CA1001 behoben. Prüfung: `dotnet build` ohne Warnung, OpenAPI-Datei unverändert.
- [x] 5.2 Architekturtests für sealed, S107, S3218, `const decimal`, `UserId`-Setter und Query-Filter, Schichtabhängigkeiten, `NoStore`, Integrationstest-Regeln. Prüfung: je Prüfung ein bewusster Verstoß rot (12 rot, 8 grün), danach zurückgesetzt.
- [x] 5.3 Stryker.NET im Tool-Manifest, `tests/mutation/stryker-config.json`, `mutation.yml` wöchentlich und manuell. Prüfung: Probelauf über zwei Core-Dateien, Score 68,97 %.
- [x] 5.4 Durch Analyzer und Architekturtests erzwungene Sätze aus `backend.instructions.md` entfernt.
- [x] 5.5 Backend-Tests entrümpelt (Records, Spiegel, Wortlaut, Doppelungen, lange Tabellen): Unit 1136 → 1075, Integration 843 → 762 Läufe, Integration 170 s → 108 s; Property-Tests mit CsCheck für Energierechner, Hasher, Ernährungssummen, Cardio-Überlappung, GPS-Spur, Trainingsrhythmus und geteilte Strecke. Prüfung: fünf eingebaute Fehler im Produktionscode von den Property-Tests erkannt.
- [x] 5.6 Testprojekte unter denselben Analyzer-Regeln wie `src` (Ausnahme in `.editorconfig` gelöscht); ungenutztes `NutritionCalculator.Scale` entfernt. Prüfung: Build ohne Warnung, betroffene Integrationstests grün.

## 6. Formale Prüfung

- [x] 6.1 TLA+-Modell `formal/sync` mit fünf Konfigurationen, `scripts/check_tla.sh` mit Gegenproben für neun Schutzschalter, Job `formal` in `ci.yml`. Prüfung: alle Läufe wie erwartet (38 s lokal); zwei Befunde als #940 und #941 gemeldet.

## 7. Abschluss

- [x] 7.1 Python-Tests mit Coverage, `scripts/lint.sh`, `dotnet build`/`test`/`format`, `flutter analyze`/`test`, `openspec validate --specs --strict`.
- [x] 7.2 Erster Lauf von `ci.yml` am PR: Sonar Backend und App analysieren den Head, Laufzeit je Job ≤ 12 Minuten.
