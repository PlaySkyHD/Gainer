## ADDED Requirements

### Requirement: Gleiche Regel in mehreren Zieldateien eines Designs
Legt ein Design dieselbe Regel in mehreren Zieldateien fest, SHALL `refinement-readiness.md` verlangen, dass die vollständige Bedingung in einer Datei steht und die übrigen darauf verweisen; nennt eine weitere Datei die Regel selbst, etwa eine Spec-Anforderung, SHALL sie alle Bedingungen und Ausnahmen übernehmen. Vor `ready` SHALL das Refinement die Fassungen nebeneinanderlegen.

#### Scenario: Main-Integration in Referenz, Skill und Spec
- **GIVEN** ein Design nennt die Main-Integration in `merge-gate.md` mit zwei Auslösern und in `batch-delivery.md` sowie einer Spec-Anforderung
- **WHEN** die Designphase vor `ready` abschließt
- **THEN** verweist `batch-delivery.md` auf `merge-gate.md`, und die Spec-Anforderung nennt beide Auslöser.
