# Design

## Context

Siehe proposal.md – Why. Das Verhalten von CodeQL `actions/cache-poisoning` ist in Issue #594 gegen github/codeql `codeql-cli/v2.27.6` belegt: Namensheuristik auf `ref`/`head`/`branch`/`sha`/`commit` im `ref:`-Ausdruck, Meldung je extern auslösbarem Ereignis mit Default-Branch-Cache, Cache-Schreiber nur `actions/cache`, `actions/cache/save` und `ruby/setup-ruby` mit `bundler-cache`, poisonable Steps u. a. lokale Actions und Skripte; eine main-Prüfung zählt nicht als Kontrolle. Heute erfüllen `mobile.yml` (Prüfschritt im Job) und `deploy.yml` (Prüfjob `resolve-ref`) die Invariante.

## Goals / Non-Goals

Goals: eine Regel mit beiden Mustern und der CodeQL-Vorhersage; ein Test, der die Invariante mechanisch absichert.

Non-Goals: Workflow-Änderungen, CodeQL-Modelle, Prüfung der Qualität der main-Prüfung über das Vorkommen von `compare/main...` oder `merge-base --is-ancestor` hinaus.

## Decisions

- **Text statt PyYAML:** wie `tests/skills/test_release_workflow.py`. Trigger, Jobs und Schritte werden über die feste Einrückung der Repository-Workflows (2/4/6 Leerzeichen) zerlegt. Alternative PyYAML verworfen: neue Dependency in `skills.yml`.
- **Gleicher Job:** Ein früherer Schritt muss im `env` eine Variable mit genau dem Ausdruck des `ref:` setzen und im `run` die main-Prüfung enthalten. So zählt nur eine Prüfung genau dieses Werts.
- **Prüfjob:** Der Ausdruck `needs.<J>.outputs.<O>` verlangt `<J>` in `needs`, ein `outputs.<O>` in `<J>` der Form `steps.<id>.outputs.…` und im Schritt mit dieser `id` die main-Prüfung.
- **Trigger-Erkennung:** `push` zählt bei `branches` mit `main`, bei `branches-ignore` ohne `main` oder ohne Filter; ein `push` nur mit anderen Branches oder nur mit `tags` zählt nicht.
- **Regelort:** `repository.instructions.md`, Abschnitt „Workflows“, als einzige Quelle; keine Kopie in Skills.

## Risks / Trade-offs

- Die Textzerlegung setzt die Einrückung der Repository-Workflows voraus. Ein abweichend formatierter Workflow würde übersehen → der Test zählt die gefundenen `actions/checkout` je Workflow gegen eine grobe Textsuche und schlägt bei Abweichung fehl.
