## Why

Ein manueller TestFlight- oder Signier-Dispatch von einem anderen Branch als `main` endet grün, ohne etwas hochzuladen (#373). Der Job `signed-ipa` wird über sein `if:` still übersprungen; die Hauptschutzprüfung im Job wird nie erreicht. Der Fehler fiel erst nach rund 50 Minuten auf.

## What Changes

Ein kleiner Job `dispatch-guard` in `.github/workflows/mobile.yml` läuft nur bei einem manuellen Dispatch mit `build_signed_ipa` oder `upload_testflight` außerhalb von `main`. Er liest keine Secrets, braucht kein `needs` und schlägt sofort mit dem Hinweis fehl, den Lauf mit `--ref main` auszulösen. Der Lauf endet damit rot statt grün. Die bestehende `main`-Bedingung und die Prüfungen im Signier-Job bleiben unverändert.

Non-Goals: andere Jobs abbrechen oder umhängen, Änderungen an Signierung, Environment `ios-beta` oder Secrets. Keine neuen Dependencies, keine Breaking Changes. Security: Der Signier-Job bleibt auf `main` beschränkt; der neue Job hat keinen Zugriff auf Secrets oder das Environment.

## Capabilities

### Modified Capabilities
- ios-app: Ein Signier- oder TestFlight-Dispatch außerhalb von `main` schlägt sichtbar fehl.
