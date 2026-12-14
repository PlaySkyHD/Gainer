# Design

## Context

Zwei Skills und ein Kommentar in `.github/workflows/ci.yml` tragen dieselbe falsche Aussage zur Change-Validierung; die Spec `agent-workflows` verlangt sie. Belegt mit der gepinnten CLI 2.3.0: MODIFIED-Anforderung über 500 Zeichen → `Requirement text is very long (>500 characters)`, Exit 1 bei `validate <change> --strict`.

## Decisions

- Satz in `implement-issue` streichen statt umformulieren: Die verbleibende Regel (unter 500 Zeichen, neue Pflicht als ADDED) ist ohne Begründung eindeutig.
- In `openspec-archive-change` die Begründung durch die tatsächliche ersetzen: Die Change-Validierung prüft die Hauptspecs nicht im Stand nach dem Sync. Beide Skills widersprechen sich sonst. Der CI-Kommentar erhält dieselbe Begründung (Fundstelle aus dem Review vor dem Push).
- Anforderungsname bleibt, damit der MODIFIED-Block die Anforderung ersetzt. Text bleibt unter 500 Zeichen.

## Risks

- Parallele Änderungen an `openspec/specs/agent-workflows/spec.md` (#869, #922): vor Archivierung und Merge aktuellen `origin/main` integrieren.
