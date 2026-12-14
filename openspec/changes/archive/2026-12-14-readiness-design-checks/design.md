# Design

## Kontext

Das Refinement von #961 (Batch `retro-20261214a`) legt Wortlaut A–E fest. Belege: OpenAPI-Beschreibung trifft für `rest/pulls/comments#create-a-reply-for-a-review-comment` Z. 77485 mit „top-level review comment“ (am 2026-12-14 erneut geprüft); `TRUSTED_AUTHORS` in `.agents/skills/release/scripts/collect_release_changes.py`; `$allowed` und `$packageSpecificLicenses` in `scripts/Test-NuGetLicenses.ps1`; `testing.instructions.md` „Kein Test für“; `MAX_REQUIREMENT_TEXT_LENGTH = 500` in OpenSpec 2.3.0.

## Entscheidungen

- Ein Change für alle fünf Punkte, weil alle denselben Abschnitt derselben Datei ergänzen.
- Nur ADDED-Anforderungen: Die bestehenden Anforderungen bleiben gültig, A und E ergänzen sie.
- Wortlaut sinngemäß aus dem Issue; Verweise auf Instructions als relative Links, damit die Skill-Prüfung sie auflöst.
- C deckt transitive Pakete über die Lock-Dateien ab: Abhängigkeiten, die noch in keiner `packages.lock.json` stehen, sind neu.

## Verworfen

- E nur in implement-issue belassen: greift zu spät, zwei Fälle.
- C als eigenes Skript: Die CI-Prüfung bleibt maßgeblich; das Refinement soll nur früh entscheiden.
