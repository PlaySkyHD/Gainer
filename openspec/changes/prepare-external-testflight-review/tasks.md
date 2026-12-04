# Tasks

## 1. Dokumentation

- [x] 1.1 `deploy/RUNBOOK.md`: Abschnitt „Externes TestFlight / Beta App Review“ nach „Release“ mit den sieben Punkten aus #636 (Doku-Review gegen Issue, `deploy/Caddyfile`, `deploy/compose.yaml` und die App-Texte aus #634)
- [x] 1.2 Review Notes kürzer als 4000 Byte (`wc -c` je Sprache)
- [x] 1.3 Kein Passwort, keine konkrete Mail-Adresse, kein Name im Abschnitt (`grep` nach `@` und Passwortwerten)

## 2. Abgleich

- [x] 2.1 `openspec validate prepare-external-testflight-review --strict`
