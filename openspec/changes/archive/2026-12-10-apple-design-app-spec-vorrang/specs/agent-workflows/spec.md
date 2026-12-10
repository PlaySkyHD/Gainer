## ADDED Requirements

### Requirement: Spec app-design vor Apple-Grundsätzen
apple-design SHALL `openspec/specs/app-design/spec.md` als verbindliche Quelle der Gainer-Konventionen für die iPhone-App nennen, samt Befehl zum Lesen ihrer Anforderungen. Vor einer Designentscheidung SHALL der Agent sie lesen. Widerspricht ein Grundsatz aus apple-design der Spec, SHALL die Spec gelten; eine Abweichung ist eine Produktentscheidung samt Spec-Delta. refine-issue und `specialist-routing.md` SHALL bei Gainer-Konventionen auf die Spec und diese Regel verweisen.

#### Scenario: Löschen per Wischen im Refinement
- **GIVEN** ein Refinement legt fest, wie Einträge einer Liste per Wischen gelöscht werden, und apple-design rät zur Bestätigung nur bei unumkehrbaren Aktionen
- **WHEN** der Agent das Verhalten mit apple-design entscheidet
- **THEN** liest er vorher die Anforderungen der Spec `app-design`, sieht wie in „Listenzeilen und Gesten“ Löschen nach Bestätigung vor und behandelt Löschen ohne Rückfrage nur als Produktentscheidung samt Spec-Delta

#### Scenario: Gainer-Konventionen beim Aufruf aus refine-issue
- **GIVEN** refine-issue ruft apple-design für eine UI-Entscheidung auf
- **WHEN** der Agent nachliest, auf welche Gainer-Konventionen er die Grundsätze anwendet
- **THEN** nennen refine-issue und `specialist-routing.md` die Spec `app-design` und verweisen auf die Regel in apple-design
