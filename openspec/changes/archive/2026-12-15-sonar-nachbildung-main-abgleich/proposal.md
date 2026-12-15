# Proposal

## Why

Beim Refinement von #1078/#1081 traf ein Prototyp der geplanten lokalen S7494-Nachbildung eine Bestandszeile, die die main-Analyse nicht meldete. Der Abgleich mit Sonar kostete Umwege: `api/issues/search?componentKeys=PlaySkyHD_Gainer…` nutzte einen falschen Projekt-Key und lieferte still `{"total":0,…}`, was wie „Sonar meldet nichts“ aussah. Erst `api/components/search?organization=playskyhd` zeigte die richtigen Keys; `api/components/show` meldet bei falschem Key `Component key … not found`. `refinement-readiness.md` nennt weder diesen Abgleich noch die Projekt-Keys (#1083).

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt „Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab“: nach dem Satz zum Dart-Analyzer ein Satz zur lokalen Sonar-Nachbildung. Ihre Treffer auf `origin/main` werden per `api/issues/search` mit `componentKeys=<key>:<pfad>` gegen die main-Analyse geprüft, Keys `playskyhd_gainer_backend` oder `playskyhd_gainer_app`; Key und Pfad vorher per `api/components/show` belegt, weil ein unbekannter Key still `total 0` liefert. Eine Abweichung hält das Issue samt Entscheidung fest.

Non-Goals: keine Änderung an `read-sonar-issues`, `pr-delivery/references/merge-gate.md` oder `scripts/check_sonar_python.py`. Der Ausgangsfall ist seit #1089 erledigt.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Produktjourneys betroffen; reine Agent-Workflow-Regel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ADDED „Lokale Sonar-Nachbildung gegen die main-Analyse“.

## Impact

Betroffen ist nur `.agents/skills/refinement-readiness.md`. Code, CI-Workflows und Tests bleiben unverändert.
