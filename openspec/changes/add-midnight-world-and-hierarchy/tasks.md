## 1. K – Kern

- [ ] 1.1 `GainerWorldStyle`, `GainerMacroColors`, `GainerDepthColors` und die vier neuen Felder von `GainerColors`; `withSignal` nur für flache Paletten
- [ ] 1.2 Familien Graphit und Mitternacht mit je acht `const`-Paletten 1:1 aus `r5_expected.json`; Welten Graphit, Mitternacht, Iris; `legacyIds`
- [ ] 1.3 Status aus dem Kontext (`successOf`, `infoOf`), `GainerDesign.styleOf`, `no_static_palette_test.dart`
- [ ] 1.4 Migration `mint` → `mitternacht` in `AppearanceSettings` und `GainerColorWorlds.byId` mit Tests in Domain, Store und Registry
- [ ] 1.5 Testumbau: `color_worlds_expected_test.dart`, `world_style_test.dart`, Kontrastregeln C.6, Neutrale je Familie, Registry mit neuen Machado-Basisfällen
- [ ] 1.6 `readoutL`, `GainerCalorieArc`, `GainerMacroBar`, `GainerMacroDot`, `GainerScaleEmphasis.macro`, Verlauf im Pausenbalken, `GainerNutritionSummary` mit Bogen und Rückfall ab 1,3
- [ ] 1.7 Sans-Abschnittstitel mit `action`, `gainerPanelKennung`, Kicker, `findKennung` und Kennungs-Lint ohne Abschnittsköpfe
- [ ] 1.8 `GainerNowPanel`, `GainerGlow`, `countGlows`
- [ ] 1.9 Auswahl mit Rahmen für Tab, Chip, Segment, Kalender, Monats- und Jahreswahl, Uhrzeit und Dauer
- [ ] 1.10 `GainerTextAction` 500 mit Akzenttext für Verweise, `GainerListRow(prominent:)`
- [ ] 1.11 Musterbogen 3 Welten × 4 Varianten, Bausteingoldens inklusive Mitternacht dunkel
- [ ] 1.12 Integrator: Bereichstests an Kern-Änderungen anpassen, alle Goldens unter `test/ui` neu, voller Lauf grün, Screenshots Graphit, Mitternacht und Iris

## 2. BE – Backend und Fixture

- [ ] 2.1 `contracts/fixtures/body-goal-progress.json` aus der Vorlage anlegen und einfrieren
- [ ] 2.2 `BodyGoalProgressCalculator` in `Gainer.Core` (ganzzahlig, `body-goal-progress-v1`) mit Fixture-Tests je Fall
- [ ] 2.3 `BodyGoalProgressReader`, `progress` in `get_body_goals` und `goal.progress` in `get_overview`, Descriptions und Skill `fitness-data-principles`
- [ ] 2.4 ConnectorFlow-Test mit zwei Nutzern und Output-Schema; Change-Spec `ai-connector`

## 3. AB – Übersicht, Check-in, Körperziel

- [ ] 3.1 `BodyGoalProgress` in der App mit Fixture-Test und Fortschrittspanel in Übersicht, Check-in und Ziel-Sheet
- [ ] 3.2 Heute-Karte als `GainerNowPanel` in Übersicht und Trainings-Tab, Übungszeile in beiden Layouts
- [ ] 3.3 Check-in-Zustand oben (ohne und mit Eintrag), Sans-Titel im Check-in
- [ ] 3.4 Kalorienbogen und `macro:` im Kalender, Statusfarbe im Ruhepuls über `colors.info`; Change-Specs `overview` und `body-tracking`

## 4. C – Essen

- [ ] 4.1 Mahlzeiten als Sans-Titel mit „380 kcal“ und „+“-Werkzeugtaste; Zeile „Hinzufügen“ entfällt
- [ ] 4.2 Tageskarte mit `macro:`, Portion mit Farbmarken, Inhaltszeilen 600 und Aktionen 500
- [ ] 4.3 Signalbudget Essen, Überlauf Mahlzeitkopf; Change-Spec `meal-tracking`

## 5. D – Training

- [ ] 5.1 Satzzeile: Vorwerte als Entwurf, Haken des aktuellen Satzes, erledigte Zeile getönt, Satznummer ohne Signal
- [ ] 5.2 Pausenfenster mit „Als Nächstes“, Glow und Verlauf; Start und Notiz im Menü des Trainingskopfs
- [ ] 5.3 Jetzt-Panel im Trainings-Tab, „Als Nächstes“ in Plänen, „Neuer Plan“ 500, Auswahlformen der U-Zeilen
- [ ] 5.4 Pflichttest Fehlerzeile auf der Tönung; Change-Specs `training-session`, `rest-timer`, `training-plans`, `training-schedule`

## 6. EF – Cardio, Mehr, Darstellung, Native, Doku

- [ ] 6.1 Zonenbalken im Cardio-Live, `cardioZoneColor` über die Palette im Kontext
- [ ] 6.2 Darstellungsseite mit Graphit, Mitternacht und Iris, Vorschau mit Mini-Bogen und Farbmarken, Fußnote Graphit
- [ ] 6.3 Widget-Farbe Limette, Kommentare in `GainerWidgets.swift`, `ACCESSIBILITY.md`, `README.md`; Change-Spec `cardio`

## 7. Abschluss

- [ ] 7.1 Prüfpunkte R5-1 (Screenshots) und R5-2 (Gerät, Council)
- [ ] 7.2 `openspec validate --specs --strict` nach dem Archivieren
