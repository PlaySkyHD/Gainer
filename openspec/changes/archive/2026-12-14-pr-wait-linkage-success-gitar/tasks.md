# Tasks

## 1. Tests und Fixtures (rot vor dem Fix)

- [x] 1.1 Fixtures `tests/skills/fixtures/gitar/approved_no_open_findings_pr982.md` und `…_pr985.md` aus den Gitar-Kommentaren 7675380121 und 7675520082 anlegen (nachgestellte Leerzeichen gekürzt, auf private Daten geprüft); Prüfung: Datei enthält „Approved; no open findings.“ am Ende des Review-Texts.
- [x] 1.2 Test in `tests/skills/test_pr_wait.py`: beendeter `pull_request`-Lauf mit `success` ohne Check „Issue linkage“ ergibt `pending` mit „succeeded, check not visible yet“ ohne `gh run rerun`; bestehender Test mit `failure`/`cancelled` und `startup_failure` bleibt; Prüfung: Test ohne Fix rot.
- [x] 1.3 Fixtures in `test_real_gitar_formats_with_green_checks_are_info_and_ready`, „Approved; no open findings.“ in `OBSERVED_FORMULAS` und kleingeschriebene Form in `test_qualified_clean_formulas_stay_action`; Prüfung: Freigabe-Tests ohne Regex-Änderung rot.

## 2. Umsetzung

- [x] 2.1 `issue_linkage_line` in `scripts/pr_wait.py`: bei `success` des jüngsten gestarteten Laufs Warte-Hinweis statt Rerun; Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` grün.
- [x] 2.2 `CLEAN_REVIEW` um `approved; no open findings` ergänzen; Prüfung: dieselbe Testdatei grün, „so far“, „but“ und kleiner Anfangsbuchstabe bleiben Handlung.

## 3. Prüfungen

- [x] 3.1 `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate pr-wait-linkage-success-gitar --strict` grün.

## Workflow follow-up

- Change archivieren, `openspec validate --specs --strict`, PR über pr-delivery.
