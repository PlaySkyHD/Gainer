## Why

Der Pflicht-Check `Issue linkage` (`.github/workflows/issue-linkage.yml`) verlangt für jeden PR gegen `main` eine manuelle Development-Verknüpfung. Nur create-pull-request (Issue-Delivery) beschreibt sie. file-pr, der PR-Weg außerhalb der Issue-Delivery, nennt sie nicht; bei PR #523 schlug der Check deshalb erst nach `gh pr create` fehl, und Issue, Verknüpfung und eine weitere CI-Runde mussten nachgeholt werden (#525).

## What Changes

- file-pr verlangt vor dem Anlegen ein zugeordnetes Issue (bei Bedarf über create-issue), schreibt `Issue: #<n>` in den Body und verknüpft nach dem Anlegen über `issue_linkage.py link`. Der Check-Lauf des Heads wird abgewartet und ohne `success` neu gestartet; der Link schließt das Issue, Teiländerungen verknüpfen deshalb ein passendes Sub-Issue.
- file-pr deklariert create-issue in `direct_skills` und `.agents/skills/create-pull-request/scripts/issue_linkage.py` in `direct_scripts`; `layers.json` wird neu erzeugt.
- full-send legt PRs nur über file-pr an und bleibt unverändert.

Non-Goals: keine Änderung am Workflow, am Helfer oder an create-pull-request.

## Capabilities

### Modified Capabilities
- agent-workflows: Issue-Verknüpfung auch für PRs außerhalb der Issue-Delivery.
