# Design

## Context

Siehe proposal.md. Der Job `app-analysis` in `.github/workflows/mobile.yml` hat `needs: flutter-tests`; ein roter Shard überspringt ihn und verdeckt so den Sonar-Stand.

## Goals / Non-Goals

- Ziel: Die dritte Runde prüft einen Head, an dem CI und Sonar keinen weiteren Fix mehr verlangen.
- Kein Ziel: Änderung der Rundenzahl, der Merge-Kriterien oder der Workflows.

## Decisions

- **Vollständige Regel in `implement-issue`, Verweis in `pr-delivery`:** Die Bedingungen stehen in einem Skill. `implement-issue` (L2) nennt `pr-delivery` (L3) nur im Text ohne Link, weil es keinen höheren Skill aufrufen darf.
- **Nur mit PR:** Ohne PR gibt es keine CI; eine dritte Runde vor dem Push startet wie bisher.
- **Übersprungene erwartete Analyse gilt als offen:** Sonst sähe ein roter Shard wie erledigtes Sonar aus.
- **Blocker statt Runde bei Ursachen außerhalb des Diffs:** höchstens ein Rerun nach `merge-gate.md`. So entsteht keine Endlosschleife, und es wird keine Runde an einem Head verbraucht, der noch ersetzt wird.
- **Ausnahme für „iOS Simulator XCTest“ am Job-Limit ohne Testfehler:** Die Lösung ist eine Merge-Freigabe und braucht keinen neuen Head, deshalb startet die Runde zuerst.
- **Eigene ADDED-Anforderung:** Als Teil von „Höchstens drei Review-Runden je Issue“ läge der Text über 500 Zeichen.

## Risks / Trade-offs

- [Die dritte Runde beginnt später] → Sie muss dafür nicht wegen eines CI- oder Sonar-Fixes wiederholt werden.
