---
description: 'Community-Dateien, GitHub-Konfiguration, Hooks und Deployment-Dateien von Gainer.'
applyTo: 'README.md,ACCESSIBILITY.md,SECURITY.md,CONTRIBUTING.md,.github/**,.githooks/**,deploy/**'
paths:
  - "README.md"
  - "ACCESSIBILITY.md"
  - "SECURITY.md"
  - "CONTRIBUTING.md"
  - ".github/**"
  - ".githooks/**"
  - "deploy/**"
---

# Repository-Dateien

## Community-Profil

GitHub prüft das Community-Profil (`https://github.com/PlaySkyHD/Gainer/community`). Die Dateien veralten still, wenn Features sie nicht mitziehen; ein betroffener PR aktualisiert sie selbst:

- `ACCESSIBILITY.md`: neue Plattform, Sprache, Hilfstechnik, rein visuelle Elemente (Diagramme, Karten, Kamera), behobene oder neue Einschränkung.
- `SECURITY.md`: neue Drittdienste, Datenflüsse, Auth- oder Sync-Wege, unterstützte Versionen.
- `.github/ISSUE_TEMPLATE/bug_report.yml`: Die Auswahl „Bereich“ entspricht den Tabs und Bereichen der App.
- `.github/pull_request_template.md` folgt der Definition of Done in `CONTRIBUTING.md`.
- `README.md`: Funktionsliste und Architektur aktuell halten, Links auf die Community-Dateien behalten.
- Repo-Beschreibung (`gh repo edit --description`) bei grundlegender Änderung von Zweck, Plattform oder Stack.
- Keine persönlichen Kontaktdaten; Meldungen laufen über GitHub.

## Workflows

- Vor dem Löschen eines Workflows seine Schutzfunktionen auflisten (Concurrency-Gruppe, Warten auf laufende Deployments, Environment-Freigabe, Schritte wie Secret-Löschen). Bleibt der aufgerufene Befehl erreichbar, beschreiben `deploy/RUNBOOK.md` und `security.instructions.md` im selben PR den verbleibenden Aufrufweg.
- Für Pull Requests und `main` läuft nur `ci.yml` (dazu `issue-linkage.yml`). Ein neuer Prüfschritt wird dort ein Job oder ein Schritt, kein eigener Workflow; `scripts/ci_changes.py` entscheidet, welche Jobs eine Änderung braucht. Jeder Job, der für Pull Requests läuft, endet in höchstens 12 Minuten (`tests/skills/test_ci_budget.py`).
- Sonar (`playskyhd_gainer_backend`) analysiert alles außer `apps/**`, Migrationen und `docs/skill-graph.html`, also auch `.github/**`, `.githooks/**` und `deploy/**`. `scripts/ci_changes.py` startet den Job `backend` für jede so analysierte Datei; `tests/skills/test_ci_changes.py` gleicht das mit `sonar.exclusions` ab. `scripts/lint.sh` prüft Workflows lokal mit actionlint und zizmor. Shell-Regeln: `shell.instructions.md`.
- Jobs in Workflows mit main-Cache-Kontext (Trigger `push` auf `main` oder ohne Branch-Filter, `workflow_dispatch`, `schedule`, `repository_dispatch`, `workflow_call`) checken einen variablen Ref (`ref: ${{ … }}`) nur aus, wenn er vorher als Commit auf `main` geprüft ist (`compare/main...` oder `git merge-base --is-ancestor`): im selben Job vor dem Checkout (Vorbild: Schritt `Require the requested commit on main` in `mobile.yml`) oder in einem Prüfjob, dessen Output ausgecheckt wird (Vorbild: Job `resolve-ref` in `deploy.yml`). Ein so geprüfter `workflow_dispatch`-Input ist erlaubt. `tests/skills/test_workflow_checkout_refs.py` prüft das.
- CodeQL `actions/cache-poisoning` erkennt diese Prüfung nicht. Es meldet, wenn der `ref:`-Ausdruck nach ref, head, branch, sha oder commit benannt ist und der Job `actions/cache`, `actions/cache/save` oder nach dem Checkout eine lokale Action oder ein lokales Skript nutzt; Docker `cache-to: type=gha` ist nicht modelliert. Das Refinement plant diesen Alert ein; er wird mit Verweis auf den Prüfschritt und diese Regel als false positive geschlossen (Vorbild: Alerts 30–35, PR #592). Auch das Umbenennen oder Verschieben eines betroffenen Schritts kann den geschlossenen Alert unter neuer Nummer erneut auslösen (Alerts 39 und 45).
