## 1. Secrets weitergeben

- [x] 1.1 `deploy.yml`: `on.workflow_call.secrets` mit `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY`, `VPS_KNOWN_HOSTS` (`required: true`); Prüfung: Gegenprobe, `scripts/lint.sh` meldet über actionlint den Aufruf in `release.yml` ohne Weitergabe
- [x] 1.2 `release.yml`: `backend` gibt die vier VPS-Secrets, `ios` die acht iOS-Secrets namentlich weiter; `testflight-refresh.yml` ebenso an `mobile.yml`; Kommentar in `mobile.yml` korrigiert; Prüfung: `scripts/lint.sh` (actionlint, zizmor) grün, Laufbeleg im CI-Job `lint` und als Nachweis nach Merge im Release-Lauf
- [x] 1.3 `tools/openspec/openspec.sh validate release-secrets-weitergeben --strict` grün
