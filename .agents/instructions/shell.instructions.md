---
description: 'Shell-Skripte von Gainer.'
applyTo: '**/*.sh'
paths:
  - "**/*.sh"
---

# Shell-Skripte

- Sonar (`playskyhd_gainer_backend`, Profil „Sonar way comprehensive“) analysiert jedes `*.sh` außer unter `apps/**`. Diese Befunde meldet lokal kein Werkzeug, auch shellcheck nicht:
  - `shell:S7679`: In Funktionen Positionsparameter zuerst einer `local`-Variable mit sprechendem Namen zuweisen (`local env_file="$1"`), nie `$1` direkt verwenden.
  - `shell:S131`: Jedes `case` bekommt einen `*)`-Zweig, notfalls `*) ;;`.
  - `shell:S6506`: `curl` mit `--proto '=https' --proto-redir '=https'`.
  - `shell:S7688`: Bedingungen mit `[[ ]]` statt `[ ]` oder `test`.
  - `shell:S1066`: Verschachtelte `if` ohne eigenen `else`-Zweig zu einer Bedingung zusammenfassen.
  - Vorbild für S7679, S131 und S6506: `scripts/check_tla.sh`.
- Nach Änderungen `scripts/lint.sh` ausführen (shellcheck); es läuft auch im CI-Job `lint`.
