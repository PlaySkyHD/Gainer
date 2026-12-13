## ADDED Requirements

### Requirement: Datenschutzseite gegen die Spec ios-app abgleichen
Ändert ein Issue den Text der Datenschutzseite `/datenschutz`, SHALL das Refinement die Requirements „Datenschutzseite nennt …“ in `openspec/specs/ios-app/spec.md` auf betroffene Aussagen prüfen, etwa mit `git grep -n '<alter Satzteil>' origin/main -- openspec/specs`, und jede betroffene Requirement als Delta der Spec `ios-app` in den Scope nehmen, auch wenn das Feature zu einer anderen Spec gehört.

#### Scenario: Geänderter Satz mit Requirement in ios-app
- **GIVEN** ein Issue ändert einen Satz auf `/datenschutz`, den eine Requirement „Datenschutzseite nennt …“ in der Spec `ios-app` verlangt
- **WHEN** das Refinement den Scope festlegt
- **THEN** nennt es diese Requirement mit einem Delta der Spec `ios-app`

#### Scenario: Kein Wortlaut-Test im Edge-Smoke
- **GIVEN** ein Issue ändert nur den Text von `/datenschutz`
- **WHEN** das Refinement den Scope festlegt
- **THEN** verlangt es keine `grep`-Zeilen auf den Seitentext im Schritt „Smoke-test the API edge proxy“

### Requirement: Rückschluss auf ausgeblendete Werte im Refinement-Design
Blendet ein Schalter einen Wert aus, SHALL das Refinement-Design mit einer Rechnung prüfen, ob sichtbar bleibende Werte ihn ableitbar machen, und die Genauigkeit nennen. Ist der Rückschluss möglich, SHALL der Schalter die verratenden Werte mit ausblenden oder die Datenschutzerklärung den Rückschluss nennen; die Entscheidung steht mit Rechnung im Issue.

#### Scenario: Rückschluss möglich
- **GIVEN** eine geteilte Seite blendet das Körpergewicht aus und zeigt geschätzte Energie und Dauer, aus denen das Gewicht auf etwa 1 kg folgt
- **WHEN** das Refinement das Design festlegt
- **THEN** blendet der Schalter die Energie mit aus oder die Datenschutzerklärung nennt den Rückschluss, und das Issue enthält die Rechnung

#### Scenario: Kein brauchbarer Rückschluss
- **GIVEN** die Rechnung zeigt, dass sichtbare Werte den ausgeblendeten Wert nur sehr ungenau eingrenzen
- **WHEN** das Refinement das Design festlegt
- **THEN** hält das Issue die Entscheidung mit Rechnung und Genauigkeit fest, ohne zusätzlichen Scope
