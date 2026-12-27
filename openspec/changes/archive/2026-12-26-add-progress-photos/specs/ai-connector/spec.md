## ADDED Requirements

### Requirement: Kein Zugriff auf Fortschrittsfotos

Kein Tool SHALL Fortschrittsfotos, ihre Tage oder ihre Anzahl lesen oder schreiben; das ist eine Ausnahme der Parität, weil die Fotos das iPhone nie verlassen. Die Anweisungen für Assistenten MUST das sagen und auf die App verweisen.

#### Scenario: Frage nach Fotos
- **GIVEN** eine verbundene KI-App
- **WHEN** der Nutzer sie bittet, seine Fortschrittsfotos zu vergleichen
- **THEN** findet sie kein Tool dafür, und die Anweisungen nennen die Seite „Fortschrittsfotos“ in der App
