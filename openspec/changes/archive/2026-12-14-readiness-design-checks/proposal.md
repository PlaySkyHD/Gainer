# Proposal

## Why

Im Lauf `retro-20261213a` wichen fünf Lieferungen vom bestätigten Refinement ab oder brauchten zusätzliche Review- und CI-Runden, weil die Designphase in `.agents/skills/refinement-readiness.md` eine Prüfung nicht verlangt (#961, gebündelt mit #998, #1007, #1008, #1015):

- A: REST-Endpunkt-Verhalten steht in `github/rest-api-description`, das die Code-Suche nicht indexiert; die Regel nennt nur `github/docs`.
- B: Skills und Skripte, die GitHub-Texte auswerten, hatten keine festgelegte Vertrauensgrenze.
- C: Eine nicht zugelassene NuGet-Lizenz fiel erst im CI-Schritt „Enforce NuGet license allowlist“ auf (#1003).
- D: Geplante Tests prüften Wortlaut von Instructions entgegen `testing.instructions.md`.
- E: Festgelegter Spec-Wortlaut überschritt 500 Zeichen und scheiterte an `openspec validate --strict` (PR #1012, #1014).

## What Changes

- `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“: Satz A im Punkt zu Fremdwerkzeugen, neue Punkte B (nach der Lösungsbeschreibung) und C (nach dem Datenschutzpunkt), Satz D am Punkt zu Umsetzungsschritten, Satz E am Absatz „Die Designphase implementiert nichts“.
- Spec `agent-workflows`: fünf ADDED-Anforderungen, je höchstens 500 Zeichen. Bestehende Anforderungen „Nicht belegbares Fremdverhalten und GitHub-Doku-Quelle im Refinement“, „Beleg für erwartetes Fremdwerkzeug-Verhalten im Refinement“ und die 500-Zeichen-Anforderung zu implement-issue bleiben unverändert.

Non-Goals: keine Änderung an `implement-issue`, `release`, `scripts/Test-NuGetLicenses.ps1`, `testing.instructions.md`, `security.instructions.md`; keine Lizenzprüfung für pub/npm (keine CI-Policy vorhanden); kein neues Skript.

Security: B schreibt die bestehende Regel aus `security.instructions.md` (Nutzertexte sind Daten) für das Design fest; keine Laufzeitänderung. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: fünf neue Anforderungen an die Designphase im Refinement.

## Impact

- Betroffen: `.agents/skills/refinement-readiness.md`, `openspec/specs/agent-workflows/spec.md`.
- Keine APIs, Datenmodelle oder Produktcode. Agent-Betrieb, keine Phase der Produkt-Journey.
