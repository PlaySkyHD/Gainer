# Design

## Context

`.githooks/pre-commit` und `.githooks/pre-push` wechseln in den Repo-Root, sammeln Dateinamen (gestagt bzw. Branch gegen `origin/main`) und rufen per `exec` `.githooks/check-format.sh` auf. Die Hooks sind je Clone über `core.hooksPath` aktiv. Die gepinnte CLI liegt nach `npm ci --ignore-scripts --prefix tools/openspec` unter `tools/openspec/node_modules/.bin/openspec`; `validate --specs --strict` braucht für 26 Specs unter 1 s.

## Goals / Non-Goals

**Goals:** ungültige Hauptspecs vor Commit und Push abfangen, unabhängig davon, ob der Aufrufer den Exit-Code sieht; Formatprüfung unverändert.

**Non-Goals:** aktive Changes validieren, Index-genaue Prüfung, CI-Änderungen.

## Decisions

- Eigenes Skript `check-openspec.sh` nach dem Muster von `check-format.sh`, damit beide Prüfungen getrennt testbar bleiben. Die Hooks rufen beide auf, merken `status=1` und enden mit `exit "$status"`, statt nach dem ersten Fehler abzubrechen.
- Auslöser ist ein Pfad mit Präfix `openspec/specs/`. Die Hooks filtern weiter mit `--diff-filter=ACMR`; eine reine Löschung einer Hauptspec löst die Prüfung daher nicht aus, das meldet die CI.
- Geprüft wird der Arbeitsbaum wie bei der Formatprüfung. Teilweise gestagte Specs können abweichen; die CI prüft jeden Head.
- Fehlt die CLI, Exit 1 mit Installationshinweis statt Überspringen („nicht verfügbar“ ist laut `code-review.instructions.md` kein Grund, die Spec-Prüfung auszulassen). Kein automatisches `npm ci` (Netzzugriff beim Commit).
- Die Ausgabe der CLI geht auf stderr, damit Hook-Ausgaben einheitlich erscheinen.
- Verworfen: nur eine Regel in `implement-issue`; sie verlässt sich wieder auf den Agenten.

## Risks / Trade-offs

- Mitwirkende ohne installierte CLI können Spec-Änderungen nicht mehr ohne `--no-verify` committen; der Hinweis nennt den Befehl.
- Laufzeit: etwa 1 s zusätzlich, nur bei Spec-Änderungen.
