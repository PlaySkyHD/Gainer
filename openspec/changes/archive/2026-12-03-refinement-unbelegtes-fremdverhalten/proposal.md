## Why

Im Refinement von #590 blieb offen, welchen `github`-Kontext ein per `workflow_call` aufgerufener Workflow sieht. Zwei Abrufe von docs.github.com lieferten nur abgeschnittene Seiten. Das Issue wurde trotzdem als `ready` veröffentlicht, mit dem Vermerk „vom Implementierer zu belegen“. Für agentic Delivery war eine zweite Refinement-Runde nötig; dort belegte die Markdown-Quelle aus `github/docs` die Antwort sofort (Issue #591).

## What Changes

- `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“, Bullet zu Fremdwerkzeugen: zwei Sätze ergänzen. Nicht belegbares Fremdverhalten bleibt eine offene Frage (nicht `ready`, keine Delegation an den Implementierer). GitHub-Doku zuerst aus der Quelle `github/docs` lesen (`gh api` Code-Suche, dann Inhalt dekodieren), weil gerenderte Seiten beim Abruf oft abgeschnitten sind.
- Non-Goals: keine Änderung an refine-issue, Delivery-Skills, Skripten oder CI. Keine Security-Auswirkungen, keine Breaking Changes, keine Produktkomponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zu nicht belegbarem Fremdverhalten und zur Quelle für GitHub-Doku.

## Impact

- `.agents/skills/refinement-readiness.md` (Bullet zu Fremdwerkzeugen).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED-Anforderung).
