## Why

Im Refinement-Lauf `rwr-20261209-training-feedback` rechnete der erste Entwurf zu #819 (Aktivitätsausgleich im Kalorienziel) den Bonus als `max(0, aktive Energie − Median der Vortage) × 0,75`. Die Regel ist im Mittel immer positiv: Bei normalverteilter Tagesaktivität mit σ = 200 kcal ergibt `E[max(0, X − μ)] · 0,75 = σ/√(2π) · 0,75 ≈ 60 kcal` pro Tag, und der Median unter dem Mittelwert verstärkt das. Der beobachtete Umsatz `tdee-observed-v1` korrigiert das nicht. Das fiel erst dem Koordinator nach dem Entwurf auf; Design und visueller Entwurf wurden neu erstellt (#826). `refinement-readiness.md` verlangt für Rechenregeln weder eine fachliche Quelle noch eine Prüfung auf systematischen Versatz über viele Tage.

## What Changes

- `.agents/skills/refinement-readiness.md`, Abschnitt „Designphase im Refinement“: Neuer Punkt direkt nach „Gewählte Lösung mit Begründung …“. Rechenregeln, die Messwerte in Ziele, Budgets oder Empfehlungen übersetzen, nennen je Regel und Konstante eine fachliche Quelle (Studie oder Review mit Jahr) oder die bestehende Spec-Anforderung. Das Design prüft auf systematischen Versatz über viele Tage (einseitige Begrenzungen wie `max(0, …)`, Median statt Mittelwert bei additiven Größen, Zusammenspiel mit `tdee-observed-v1` und „Auslöser Rate verfehlt“) und hält einen gewollten Versatz mit Größe und Begründung fest.
- Neuer Test `tests/skills/test_refinement_calculation_rules.py` für Wortlaut, Stelle und die genannten Spec-Bezüge.

Non-Goals: keine Änderung an `refine-issue`, `refinement/SKILL.md` oder am Delivery-Preflight; keine Änderung der Paketprüfung (Punkt 3 „Randfälle und Rundung“ prüft Grenzwerte einzelner Fälle und bleibt unverändert); keine Änderung der Nachbarpunkte in „Designphase im Refinement“. Keine Änderung an Rechenregeln der App. Keine Security-Auswirkungen, kein Breaking Change, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Agent-Werkzeug außerhalb der Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Das Refinement-Design belegt Rechenregeln mit Quellen und prüft sie auf systematischen Versatz über viele Tage.

## Impact

Nur ein neuer Punkt in `.agents/skills/refinement-readiness.md` und der neue Test. Keine Frontmatter-Metadaten betroffen; `layers.json` und `docs/skill-graph.html` ändern sich nicht. #839, #871 und #799 ändern andere Punkte derselben Datei.
