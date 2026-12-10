## ADDED Requirements

### Requirement: Spec app-design vor Apple-Grundsätzen
apple-design SHALL `openspec/specs/app-design/spec.md` als verbindliche Quelle der Gainer-Konventionen für die iPhone-App nennen, samt Befehl zum Auflisten ihrer Anforderungen. Vor einer Designentscheidung für die iPhone-App SHALL der Agent die betroffenen Anforderungen samt Szenarien lesen. Widerspricht ein Grundsatz aus apple-design oder eine native Plattformkonvention der Spec, SHALL die Spec gelten; eine Abweichung ist eine Produktentscheidung samt Spec-Delta.

#### Scenario: Löschen per Wischen im Refinement
- **GIVEN** ein Refinement legt fest, wie Einträge einer Liste der iPhone-App per Wischen gelöscht werden; apple-design rät zur Bestätigung nur bei unumkehrbaren Aktionen, und iOS-Listen löschen nach dem Wischen ohne Rückfrage
- **WHEN** der Agent das Verhalten mit apple-design entscheidet
- **THEN** listet er vorher die Anforderungen der Spec `app-design` auf, liest „Listenzeilen und Gesten“ samt Szenarien, sieht Löschen nach Bestätigung vor und behandelt Löschen ohne Rückfrage nur als Produktentscheidung samt Spec-Delta

#### Scenario: Entwurf nur für die Watch-App
- **GIVEN** ein Refinement gestaltet ausschließlich Ansichten der Watch-App
- **WHEN** der Agent apple-design verwendet
- **THEN** gilt die Pflicht zum Lesen der Spec `app-design` nicht, und deren Farbrollen und Flächen verdrängen nicht die Farbtöne der Uhr-Vorlage

### Requirement: Verweise auf die Spec app-design
refine-issue (Absatz zu apple-design) und `specialist-routing.md` SHALL bei den Gainer-Konventionen die Spec `app-design` nennen und auf die Regel in apple-design verweisen, statt sie zu wiederholen.

#### Scenario: Gainer-Konventionen beim Aufruf aus refine-issue
- **GIVEN** refine-issue ruft apple-design für eine UI-Entscheidung auf
- **WHEN** der Agent nachliest, auf welche Gainer-Konventionen er die Grundsätze anwendet
- **THEN** nennen refine-issue und `specialist-routing.md` die Spec `app-design` und verweisen auf die Regel in apple-design
