## 1. CI

- [x] 1.1 Gemeinsame Action löst nur gesperrt auf oder überspringt das Auflösen
- [x] 1.2 Dependabot-Pub-Job löst in eigenem Schritt ohne Lock-Datei auf
- [x] 1.3 Sonar-Ausnahme `e8` für S8550 auf `dependabot-lockfiles.yml` mit Begründung

## 2. Prüfung

- [x] 2.1 `openspec validate lock-dependabot-pub-resolution --strict`
- [ ] 2.2 Sonar-Gate des PRs ohne offenen Befund
