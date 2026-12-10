## ADDED Requirements

### Requirement: Quellen und Versatzprüfung für Rechenregeln im Refinement
Übersetzt eine Rechenregel Messwerte in Ziele, Budgets oder Empfehlungen, SHALL das Refinement-Design je Regel und Konstante eine fachliche Quelle (Studie oder Review mit Jahr) oder die bestehende Spec-Anforderung nennen. Es SHALL prüfen, ob die Regel über viele Tage einen systematischen Versatz erzeugt, und einen gewollten Versatz mit Größe und Begründung festhalten. Die Regel SHALL in `refinement-readiness.md` direkt nach dem Punkt „Gewählte Lösung mit Begründung …“ stehen.

#### Scenario: Einseitiger Bonus gegen den Median
- **GIVEN** ein Refinement entwirft einen Aktivitätsbonus `max(0, aktive Energie − Median der Vortage) × 0,75` für das Kalorienziel
- **WHEN** das Design die Regel festlegt
- **THEN** nennt es eine Quelle für den Faktor 0,75 und die Basis, rechnet den Erwartungswert über viele Tage nach (bei σ = 200 kcal etwa +60 kcal pro Tag, verstärkt durch den Median unter dem Mittelwert), prüft das Zusammenspiel mit `tdee-observed-v1` und „Auslöser Rate verfehlt“ und ändert die Regel auf einen symmetrischen Ausgleich gegen den Mittelwert oder hält den gewollten Versatz mit Größe und Begründung fest

#### Scenario: Konstante aus bestehender Spec
- **GIVEN** eine neue Regel übernimmt die Energiedichte von 7.700 kcal/kg aus `tdee-observed-v1`
- **WHEN** das Design die Konstanten belegt
- **THEN** genügt für diese Konstante der Verweis auf die Anforderung „Beobachteter Gesamtumsatz“ in `nutrition-targets` statt einer Studie

#### Scenario: Issue ohne Rechenregel
- **GIVEN** ein Issue ändert nur Layout oder Texte eines Bildschirms
- **WHEN** das Refinement das Design festlegt
- **THEN** verlangt es keine Quelle und keine Versatzprüfung
