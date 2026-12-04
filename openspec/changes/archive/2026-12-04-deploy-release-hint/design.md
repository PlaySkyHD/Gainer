# Design

## Context

`deploy.yml` läuft per `workflow_dispatch` oder als `workflow_call` aus `release.yml`. Im aufgerufenen Workflow gehört der `github`-Kontext zum Aufrufer (GitHub-Doku `reusing-workflow-configurations.md`: „the `github` context is always associated with the caller workflow“), daher ist `github.event_name` in beiden Fällen `workflow_dispatch`. Der Job `resolve-ref` hat `contents: read` und prüft die SHA. `scripts/github_api.py` kapselt `gh api`.

## Goals / Non-Goals

**Goals:** Release als dokumentierter Standardweg; sichtbarer, nicht blockierender Hinweis bei manuellem Deploy.

**Non-Goals:** Automatischer Deploy bei Push, Blockieren abweichender Deploys, Änderungen an `release.yml` oder `mobile.yml`.

## Decisions

- **Letztes Release über `GET repos/<repo>/releases/latest`**, dann `GET repos/<repo>/commits/<tag>` für die SHA. Laut REST-Doku ist das „the most recent non-prerelease, non-draft release“; Drafts laufender Releases zählen nicht. Verworfen: höchster `v*`-Tag aus dem Checkout, weil er die Versionssortierung aus `release_guard.py` dupliziert.
- **Nur bei direktem Dispatch:** `if: ${{ contains(github.workflow_ref, '/.github/workflows/deploy.yml@') }}`. Aus `release.yml` aufgerufen zeigt `github.workflow_ref` auf `release.yml`. Verworfen: neuer `workflow_call`-Input, weil er `release.yml` ohne Mehrwert ändert.
- **Nie blockierend:** Das Skript fängt API-Fehler und ungültige Argumente ab und endet mit 0; der Schritt hat zusätzlich `continue-on-error: true`.
- **Ausgabe:** Das Skript schreibt den Hinweis auf stdout, der Schritt hängt ihn an `$GITHUB_STEP_SUMMARY` an. Die Warnung als `::warning::`-Zeile auf stdout würde in der Zusammenfassung landen, deshalb schreibt das Skript sie auf stderr; GitHub wertet Workflow-Befehle auf beiden Kanälen aus.

## Risks / Trade-offs

- `releases/latest` sortiert nach Commit-Datum. Ein Patch-Release auf einem älteren Commit als das neueste Release würde nicht als „letztes“ erkannt; das ist bei Releases vom aktuellen `main` nicht zu erwarten.
- Der Hinweis lässt sich erst beim nächsten manuellen Production-Deploy live sehen; Unit- und Strukturtests decken Logik und Bedingung ab.
