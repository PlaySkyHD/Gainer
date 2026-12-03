# Design

## Context

`deploy.yml` (Jobs `resolve-ref` → `build` → `deploy`, Environment `production`) und `mobile.yml` (Gate-Jobs `flutter-checks`, `flutter-tests`, `ios-simulator`, dann `signed-ipa` im Environment `ios-beta`) laufen nur getrennt per `workflow_dispatch` von `main`. Beide prüfen `github.ref == 'refs/heads/main'` in Job-Bedingungen. `signed-ipa` liest die Marketing-Version aus `pubspec.yaml` und nutzt `run_number.run_attempt` als Build-Nummer. Es gibt keine Tags. Das vollständige Design wurde im Refinement von Issue #590 festgelegt; dieses Dokument hält die technischen Entscheidungen fest.

## Goals / Non-Goals

**Goals:**
- Ein Dispatch liefert Backend und App vom selben Commit, Tag und Release entstehen erst nach Erfolg.
- Bestehende Workflows wiederverwenden statt duplizieren; manuelle Einstiege unverändert.
- Notes werden lokal vom Agenten formuliert und im CI nur auf Vorhandensein geprüft.

**Non-Goals:**
- Keine Rollback-Automatik, kein LLM im CI, keine automatische Auslösung.

## Decisions

1. **`workflow_call` in den bestehenden Dateien statt neuer Dateien.** Gleiche Input-Namen halten die `if:`-Bedingungen gültig: Im aufgerufenen Workflow ist der `github`-Kontext der des Aufrufers (`event_name == 'workflow_dispatch'`, `ref == 'refs/heads/main'`, `run_number`/`run_attempt` des Release-Laufs). Alternative eigene Reusable-Dateien: mehr Duplikat, zwei Wahrheiten.
2. **Checkout-Ref in `mobile.yml`:** neuer Input `ref`, nur für `workflow_call`. Ein manueller Dispatch kann keinen Commit wählen. Jeder der vier Jobs prüft vor dem Checkout per `compare/main...<ref>`, dass `ref` eine volle SHA auf `main` ist (Status `behind` oder `identical`), weil diese Jobs Caches mit main-Scope schreiben (CodeQL `actions/cache-poisoning`). Für den Checkout: die Gate-Jobs und `signed-ipa` übergeben `inputs.ref` an `actions/checkout`, weil `github.sha` beim Aufruf der Kopf von `main` zum Dispatch-Zeitpunkt wäre. Leer greift der Standard der Checkout-Action (Commit des Ereignisses, bei Pull Requests der Merge-Ref), also genau das bisherige Verhalten; ein explizites `inputs.ref || github.sha` würde bei Pull Requests vom bisherigen Fetch des Merge-Refs abweichen. Die main-Prüfung in `signed-ipa` vergleicht den ausgecheckten `HEAD` statt `GITHUB_SHA` mit `origin/main`.
3. **Marketing-Version:** Input (validiert `X.Y.Z`) → höchster semver-Tag aus `git ls-remote --tags origin 'refs/tags/v*'` → `pubspec.yaml`. Sortierung numerisch in Python, nicht lexikalisch.
4. **Concurrency in `mobile.yml`:** `${{ github.workflow }}` in die Gruppe, damit ein manueller signierter Lauf („Mobile CI“) und ein Release-Lauf („Release“) sich nicht abbrechen. `release.yml` nutzt die Gruppe `release` ohne Abbruch; `deploy.yml` behält `production-deployment`.
5. **Guard als Python-Skript** (`scripts/release_guard.py`) über den vorhandenen Transport `scripts/github_api.py`: testbar ohne Netzwerk, fail closed. Vorhandene Tags liest ein einziger Aufruf `git/matching-refs/tags/v`; daraus folgen sowohl „Tag existiert nicht“ als auch „Version größer als der höchste Tag“, ohne einen 404 als Erfolg deuten zu müssen. Drafts sind nur mit Push-Recht sichtbar, deshalb hat `validate` `contents: write`. Derselbe Skript-Modus `--publish` legt Tag und Veröffentlichung an, damit beides offline testbar ist. Die Erreichbarkeit der SHA prüft `validate` per Git wie `deploy.yml`.
6. **Tag explizit anlegen** (`POST git/refs`) vor `PATCH releases/{id}` mit `draft=false`, weil nicht belegt ist, wann ein Draft ohne Tag den Tag erzeugt. Danach Tag und Release zurücklesen. `publish` läuft als Python-Inline über `github_api.py`, damit keine Shell-Interpolation von Eingaben nötig ist.
7. **Workflow-Tests ohne YAML-Abhängigkeit:** Die Tests lesen die Workflow-Dateien als Text und schneiden Job-Blöcke heraus, wie die vorhandenen Workflow-Tests; PyYAML ist auf dem Runner nicht zugesichert.
8. **Sammelskript:** Bereich per `git diff --name-only --diff-filter=A <tag>..<target>` auf `openspec/changes/archive/*/proposal.md`; Capabilities aus den Ordnernamen unter `<archiv>/specs/`. Gemergte PRs liest das Skript seitenweise über `repos/{repo}/pulls?state=closed&base=main` und behält die, deren `merge_commit_sha` ein First-Parent-Commit im Bereich ist. Gegenüber einem Aufruf `commits/{sha}/pulls` je Commit braucht das beim ersten Release (ganze Historie) wenige statt Hunderte Aufrufe, bei gleichem Ergebnis. Ein PR zählt, wenn sein Merge-Commit gegenüber dem ersten Parent keinen Archiv-Proposal hinzufügt.

## Risks / Trade-offs

- [Draft-Sichtbarkeit für `GITHUB_TOKEN` mit `contents: write` nicht vorab testbar] → Guard schlägt fail closed fehl; der erste echte Release zeigt es ohne Schaden.
- [`concurrency` des aufgerufenen `deploy.yml` und `mobile.yml`] → Gruppen unterscheiden sich von `release`, daher kein Deadlock.
- [Backend deployt, Upload scheitert] → Release bleibt Draft, Wiederholung mit gleicher Version möglich; Build-Nummer steigt über `run_attempt` bzw. neue `run_number`.

## Migration Plan

Nach dem Merge erster Release durch den Nutzer über den Skill `release`. Rollback bleibt ein manueller `Deploy production`-Dispatch mit älterem Commit.
