# Proposal

## Why

Im Lauf `dlv-20261210-training-feedback` lieferten sechs PRs nacheinander Regeländerungen an `.agents/skills/refinement-readiness.md` und vier Teilen-Issues nacheinander Änderungen unter `src/Gainer.Api/Sharing/`, jeweils mit eigenem Change, Review, CI-Lauf und Retro. Die Paketprüfung in `refinement-readiness.md`, Punkt 6, verlangt bei geteilten Dateien nur eine empfohlene Reihenfolge; ob solche Issues besser als ein Issue mit einem Change und einem PR geliefert würden, prüft keine Regel (#949).

## What Changes

- `.agents/skills/refinement-readiness.md`, Paketprüfung Punkt 6: nach dem Satz zur empfohlenen Reihenfolge eine Entscheidung über das Zusammenlegen seriell zu liefernder Paket-Issues mit denselben zentralen Dateien oder derselben Spec-Anforderung verlangen, mit Grund. Kriterien für beide Ausgänge, Ablauf beim Zusammenlegen (führendes Issue mit dem gemeinsamen Vertrag, sonst kleinste Nummer, trägt Scope, Kriterien und Belege; übrige als Duplikat geschlossen; ein PR verknüpft weiterhin genau ein Issue) und das Beispiel aus dem Lauf.

Non-Goals: mehrere Issues je PR, Änderungen an `issue_linkage.py`, create-pull-request oder batch-delivery, nachträgliches Zusammenlegen bereits laufender Issues.

Security-Auswirkungen: keine (nur Agent-Umgebung). Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Zusammenlegen seriell nötiger Paket-Issues“.

## Impact

`.agents/skills/refinement-readiness.md`.
