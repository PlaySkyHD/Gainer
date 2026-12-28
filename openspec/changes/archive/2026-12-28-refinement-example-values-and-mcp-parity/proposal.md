# Proposal: Erfundene Beispielwerte und MCP-Parität im Refinement

## Why

Beim Refinement von #1332 entstand der bestätigte Entwurf aus echten Trainingsdaten. Mehrere Werte standen im fertigen Issue-Text und fielen erst beim letzten Gegenlesen auf; veröffentlicht wurde keiner. Das Repository ist öffentlich. Außerdem wurde dem Nutzer „kein Zugriff über Assistenten“ als Option vorgelegt, ohne den Hinweis, dass sie eine eingetragene Ausnahme von der MCP-Parität braucht (#1335, zusammengelegt mit #1336).

## What Changes

- Beispielwerte im Issue sind immer erfunden. Echte Nutzerdaten aus einem Entwurf werden vor dem Speichern ersetzt, auch in Akzeptanzkriterien und Rechenbeispielen.
- Plant ein Issue eine neue Ansicht, Eingabe, Kennzahl oder Datenart in der App, liest der Agent vor der ersten Produktfrage die Paritätsregel. Eine Option ohne MCP-Tool nennt die nötige Ausnahme, deren Eintrag in den Scope gehört.

**Non-Goals:** Änderungen an der Paritätsregel, an der Regel zu Bildern im Issue, an anderen Skills oder an Code. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderungen „Erfundene Beispielwerte im Issue“ und „MCP-Parität vor Produktfragen“.

## Impact

- `.agents/skills/refinement-readiness.md`. Kein Produktcode, keine APIs oder Datenmodelle.
- Sicherheit: weniger Risiko, echte Fitnessdaten in öffentlichen Issues zu veröffentlichen.
