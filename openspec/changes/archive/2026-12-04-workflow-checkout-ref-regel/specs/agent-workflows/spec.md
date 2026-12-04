## ADDED Requirements

### Requirement: Variable Checkout-Refs in Workflows mit main-Cache-Kontext sind vor dem Checkout auf main geprüft
In Workflows mit Trigger `push` auf `main` oder ohne Branch-Filter, `workflow_dispatch`, `schedule`, `repository_dispatch` oder `workflow_call` SHALL jeder Job einen variablen Checkout-Ref (`ref: ${{ … }}`) nur auschecken, wenn er vorher per `compare/main...` oder `merge-base --is-ancestor` geprüft ist: im selben Job oder im Prüfjob, dessen Output ausgecheckt wird. Ein Offline-Test SHALL das prüfen und Verstöße mit Workflow, Job und Schritt melden.

#### Scenario: Ungeprüfter Input-Ref
- **GIVEN** ein Workflow mit `workflow_dispatch` checkt in einem Job `ref: ${{ inputs.ref }}` ohne vorherige main-Prüfung aus
- **WHEN** der Test läuft
- **THEN** schlägt er mit Workflow, Job und Schritt in der Meldung fehl

#### Scenario: Prüfung erst nach dem Checkout
- **GIVEN** der Prüfschritt mit `compare/main...` steht im Job nach dem Checkout
- **WHEN** der Test läuft
- **THEN** schlägt er fehl

#### Scenario: Prüfjob ohne main-Prüfung
- **GIVEN** ein Job checkt `needs.<J>.outputs.<O>` aus, und der Schritt, der `<O>` in `<J>` liefert, prüft nicht auf `main`
- **WHEN** der Test läuft
- **THEN** schlägt er fehl

#### Scenario: Nicht betroffene Workflows und Refs
- **GIVEN** ein Workflow nur mit `pull_request` checkt `ref: ${{ github.head_ref }}` aus, oder ein Workflow mit main-Cache-Kontext checkt `ref: main` aus
- **WHEN** der Test läuft
- **THEN** besteht er

#### Scenario: Beide Vorbildmuster
- **GIVEN** ein Job prüft `${{ inputs.ref }}` in einem früheren Schritt per `compare/main...` und checkt ihn dann aus, oder ein Job checkt `needs.resolve-ref.outputs.sha` aus einem Prüfjob mit `merge-base --is-ancestor` aus
- **WHEN** der Test läuft
- **THEN** besteht er, ebenso für die aktuellen Workflows des Repositories
