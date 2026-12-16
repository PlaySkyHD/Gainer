## ADDED Requirements

### Requirement: Spec-Anforderung vor dem Archivieren mit der Regel abgleichen
Nennt eine Delta-Anforderung eine Regel, die auch in einer Datei unter `.agents/` steht, SHALL `implement-issue` in Schritt 2 verlangen, dass der Agent vor dem Archivieren beide Fassungen nebeneinanderlegt und fehlende Bedingungen oder Ausnahmen der Regel in den Delta übernimmt. Schritt 2 SHALL dafür auf den Punkt „Legt das Design dieselbe Regel …“ in `refinement-readiness.md` verweisen.

#### Scenario: Bedingung im Design ausgelassen
- **GIVEN** das Design gibt für eine ADDED-Anforderung den Text einer Regel aus `refinement-readiness.md` ohne eine ihrer Bedingungen vor
- **WHEN** der Agent in `implement-issue` Schritt 2 vor dem Archivieren beide Fassungen nebeneinanderlegt
- **THEN** übernimmt der Delta die fehlende Bedingung, bevor archiviert wird

#### Scenario: Selbst formulierter MODIFIED-Text
- **GIVEN** der Implementierer formuliert den Text einer MODIFIED-Anforderung selbst, und sie nennt eine Regel aus `.agents/` ohne deren Ausnahme
- **WHEN** Schritt 2 vor dem Archivieren läuft
- **THEN** ergänzt der Agent die Ausnahme im Delta
