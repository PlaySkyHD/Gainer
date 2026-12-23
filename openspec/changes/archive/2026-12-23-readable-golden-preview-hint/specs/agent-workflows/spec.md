# Spec Delta

## ADDED Requirements

### Requirement: Lesbare Vorschau bestehender Bildschirme im Refinement
Für das heutige Aussehen bestehender Bildschirme SHALL `refinement-readiness.md` im Punkt „Bei UI-Entscheidungen …“ auf die Goldens in lesbarer Schrift hinweisen, für den Befehl auf „Lesbare Vorschau“ in `.agents/instructions/mobile.instructions.md` verlinken, statt ihn zu kopieren, und eine eigene Testkopie ausschließen. Der Hinweis SHALL direkt nach der Pflicht stehen, neue Elemente im Entwurf als neu erkennbar zu machen.

#### Scenario: Entwurf auf Basis eines bestehenden Bildschirms
- **GIVEN** ein Refinement braucht für einen Entwurf das heutige Aussehen eines Ernährungsbildschirms mit Golden-Test
- **WHEN** der Agent dem Hinweis in `refinement-readiness.md` folgt
- **THEN** findet er in `mobile.instructions.md` den Aufruf von `tool/preview_goldens.sh`, erhält PNGs mit lesbarer Schrift und baut keine eigene Testkopie von `apps/mobile`
