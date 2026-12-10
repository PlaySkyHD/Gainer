## ADDED Requirements

### Requirement: Fortlaufende Zähler im Refinement
Erhöht ein Issue einen fortlaufenden Zähler wie `nativeSyncProtocolVersion`, SHALL das veröffentlichte Design statt einer festen Nummer „die beim Merge nächste freie Nummer (heute N)“ mit dem aktuellen Stand N auf `origin/main` festhalten. Es SHALL die offenen Issues nennen, die denselben Zähler ebenfalls erhöhen. Die Regel SHALL in `refinement-readiness.md` im Punkt zur gewählten Lösung stehen.

#### Scenario: Zwei offene Issues erhöhen das Sync-Protokoll
- **GIVEN** auf `origin/main` ist `nativeSyncProtocolVersion` 13, und die offenen Issues A und B erhöhen sie beide
- **WHEN** Refinement das Design von A veröffentlicht
- **THEN** steht dort „die beim Merge nächste freie Nummer (heute 13)“ zusammen mit B, nicht „Protokoll 14“

#### Scenario: Nur ein Issue erhöht den Zähler
- **GIVEN** auf `origin/main` ist `nativeSyncProtocolVersion` 13, und kein anderes offenes Issue erhöht sie
- **WHEN** Refinement das Design des Issues veröffentlicht
- **THEN** steht dort ebenfalls „die beim Merge nächste freie Nummer (heute 13)“ ohne feste Nummer, weil ein später refinetes Issue vorher gemergt werden kann
