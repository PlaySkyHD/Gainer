# Tasks

## 1. Workflow

- [x] 1.1 In `.github/workflows/mobile.yml` dem Job `ios-simulator` `needs: ios-build` geben, „Wait for the iOS Simulator build“ entfernen, „Download the built app and tests“ vor „Boot iOS 17+ Simulator“ ziehen und „Shut down the iOS Simulator“ als letzten Schritt ergänzen. Prüfung: `scripts/lint.sh` (actionlint, zizmor), `tests/skills/test_ci_budget.py`; CI-Job „Mobile / iOS Simulator XCTest“ am PR-Head.
- [x] 1.2 Kommentare in `mobile.yml` und `scripts/Verify-Mobile.ps1` sowie den Absatz in `apps/mobile/README.md` anpassen. Prüfung: `git grep -n -i -e 'boots while' -e 'simulator meanwhile' -e 'waits for the build' -e 'during the build' -e 'while the first one built' -- .github/workflows/mobile.yml scripts/Verify-Mobile.ps1 apps/mobile/README.md` endet mit Exit 1.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `scripts/lint.sh` sind grün.
- [x] 2.2 `tools/openspec/openspec.sh validate keep-xctest-job-in-limit --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive keep-xctest-job-in-limit -y`) und `openspec validate --specs --strict` ausführen.
- Nachweis nach Merge: zehn aufeinanderfolgende Läufe des Jobs ohne Abbruch durch das Job-Limit (Befehl in Issue #1207).
