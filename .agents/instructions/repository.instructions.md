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
- Sonar (`playskyhd_gainer_backend`) analysiert alles außer `apps/**`, Migrationen und `docs/skill-graph.html`, also auch `.github/**`, `.githooks/**` und `deploy/**`; lokal meldet nichts diese Befunde. Wer den `paths`-Filter von `sonar-backend.yml` ändert, gleicht ihn mit `sonar.exclusions` ab; `tests/skills/test_sonar_backend_paths.py` prüft das.
