# Proposal

## Why

Dependabot-Sicherheitsupdates für `/tools/openspec` schlugen am 2026-12-01 dreimal fehl (Runs 46597208564, 46675853107, 46751282978): `@fission-ai/openspec@1.14.2` pinnt `cross-spawn@7.0.6` exakt, ein Security-Update hätte OpenSpec auf 1.3.1 zurückgestuft. `.github/dependabot.yml` hat keinen `npm`-Eintrag für `/tools/openspec`, daher bekommt die gepinnte OpenSpec-CLI keine regelmäßigen Version-Updates. Der Weg kam erst mit PR #617 als unangekündigter Major-Sprung auf 2.3.0 (Issue #620).

## What Changes

- `.github/dependabot.yml`: neuer `npm`-Eintrag für `/tools/openspec`, monatlich, Gruppe `openspec` nur für Minor/Patch; Majors öffnet Dependabot als eigenen PR. Kommentar begründet die Regel.
- Neuer Offline-Test `tests/skills/test_dependabot_config.py` prüft den Eintrag ohne PyYAML.

Non-Goals: keine Version-Updates für weitere Werkzeug-Manifeste (z. B. `tools/skills/requirements.txt`), keine Änderung an `openspec.yml` oder `dependabot-lockfiles.yml`, kein OpenSpec-Update selbst (PR #617).

Security: Regelmäßige Updates halten die CI-Werkzeugkette aktuell und machen Security-Updates bei exakt gepinnten transitiven Paketen wieder möglich. Breaking Changes: keine.

## Capabilities

### New Capabilities

### Modified Capabilities
- `operations`: neue Anforderung zu regelmäßigen Dependabot-Updates der OpenSpec-CLI.

## Impact

- `.github/dependabot.yml`
- `tests/skills/test_dependabot_config.py` (neu, läuft in `skills.yml` über `unittest discover`)
- Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; Betrieb außerhalb der privaten Kernjourney.
