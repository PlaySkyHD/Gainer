## 1. K – Kern

- [x] 1.1 `GainerWorldStyle`, `GainerMacroColors`, `GainerDepthColors` und die vier neuen Felder von `GainerColors`; `withSignal` nur für flache Paletten
- [x] 1.2 Familien Graphit und Mitternacht mit je acht `const`-Paletten 1:1 aus `r5_expected.json`; Welten Graphit, Mitternacht, Iris; `legacyIds`
- [x] 1.3 Status aus dem Kontext (`successOf`, `infoOf`), `GainerDesign.styleOf`, `no_static_palette_test.dart`
- [x] 1.4 Migration `mint` → `mitternacht` in `AppearanceSettings` und `GainerColorWorlds.byId` mit Tests in Domain, Store und Registry
- [x] 1.5 Testumbau: `color_worlds_expected_test.dart`, `world_style_test.dart`, Kontrastregeln C.6, Neutrale je Familie, Registry mit neuen Machado-Basisfällen
- [x] 1.6 `readoutL`, `GainerCalorieArc`, `GainerMacroBar`, `GainerMacroDot`, `GainerScaleEmphasis.macro`, Verlauf im Pausenbalken, `GainerNutritionSummary` mit Bogen und Rückfall ab 1,3
- [x] 1.7 Sans-Abschnittstitel mit `action`, `gainerPanelKennung`, Kicker, `findKennung` und Kennungs-Lint ohne Abschnittsköpfe
- [x] 1.8 `GainerNowPanel`, `GainerGlow`, `countGlows`
- [x] 1.9 Auswahl mit Rahmen für Tab, Chip, Segment, Kalender, Monats- und Jahreswahl, Uhrzeit und Dauer
- [x] 1.10 `GainerTextAction` 500 mit Akzenttext für Verweise, `GainerListRow(prominent:)`
- [x] 1.11 Musterbogen 3 Welten × 4 Varianten, Bausteingoldens inklusive Mitternacht dunkel
- [x] 1.12 Integrator: Bereichstests an Kern-Änderungen anpassen, alle Goldens unter `test/ui` neu, voller Lauf grün, Screenshots Graphit, Mitternacht und Iris

## 2. BE – Backend und Fixture

- [x] 2.1 `contracts/fixtures/body-goal-progress.json` aus der Vorlage anlegen und einfrieren
- [x] 2.2 `BodyGoalProgressCalculator` in `Gainer.Core` (ganzzahlig, `body-goal-progress-v1`) mit Fixture-Tests je Fall
- [x] 2.3 `BodyGoalProgressReader`, `progress` in `get_body_goals` und `goal.progress` in `get_overview`, Descriptions und Skill `fitness-data-principles`
- [x] 2.4 ConnectorFlow-Test mit zwei Nutzern und Output-Schema; Change-Spec `ai-connector`

## 3. AB – Übersicht, Check-in, Körperziel

- [x] 3.1 `BodyGoalProgress` in der App mit Fixture-Test und Fortschrittspanel in Übersicht, Check-in und Ziel-Sheet
- [x] 3.2 Heute-Karte als `GainerNowPanel` in Übersicht und Trainings-Tab, Übungszeile in beiden Layouts
- [x] 3.3 Check-in-Zustand oben (ohne und mit Eintrag), Sans-Titel im Check-in
- [x] 3.4 Kalorienbogen und `macro:` im Kalender, Statusfarbe im Ruhepuls über `colors.info`; Change-Specs `overview` und `body-tracking`

## 4. C – Essen

- [x] 4.1 Mahlzeiten als Sans-Titel mit „380 kcal“ und „+“-Werkzeugtaste; Zeile „Hinzufügen“ entfällt
- [x] 4.2 Tageskarte mit `macro:`, Portion mit Farbmarken, Inhaltszeilen 600 und Aktionen 500
- [x] 4.3 Signalbudget Essen, Überlauf Mahlzeitkopf; Change-Spec `meal-tracking`

## 5. D – Training

- [x] 5.1 Satzzeile: Vorwerte als Entwurf, Haken des aktuellen Satzes, erledigte Zeile getönt, Satznummer ohne Signal
- [x] 5.2 Pausenfenster mit „Als Nächstes“, Glow und Verlauf; Start und Notiz im Menü des Trainingskopfs
- [x] 5.3 Jetzt-Panel im Trainings-Tab, „Als Nächstes“ in Plänen, „Neuer Plan“ 500, Auswahlformen der U-Zeilen
- [x] 5.4 Pflichttest Fehlerzeile auf der Tönung; Change-Specs `training-session`, `rest-timer`, `training-plans`, `training-schedule`

## 6. EF – Cardio, Mehr, Darstellung, Native, Doku

- [x] 6.1 Zonenbalken im Cardio-Live, `cardioZoneColor` über die Palette im Kontext
- [x] 6.2 Darstellungsseite mit Graphit, Mitternacht und Iris, Vorschau mit Mini-Bogen und Farbmarken, Fußnote Graphit
- [x] 6.3 Widget-Farbe Limette, Kommentare in `GainerWidgets.swift`, `ACCESSIBILITY.md`, `README.md`; Change-Spec `cardio`

## 6b. Integration und Wünsche des Besitzers

- [x] 6b.1 Brüche aus dem Zusammenspiel (Heute-Karte als Jetzt-Panel in Trainingstests), Musterbogen-Goldens neu
- [x] 6b.2 Abschnittstitel als eigener Semantik-Knoten, Wert und Aktion getrennt
- [x] 6b.3 `set_body_goal` liefert den Fortschritt des gespeicherten Ziels; Change-Spec `ai-connector`
- [x] 6b.4 Sichtbare Aktion „Notiz“ je Übung, Satzmenü an der Satznummer erkennbar („Notiz zum Satz“)
- [x] 6b.5 „−15 s“ in der kompakten Pausenleiste, nie unter 0

## 6c. Korrekturrunde nach Council-Runde 4

- [x] 6c.1 Graphit dunkel mit Limette-Akzenttext und getönten erledigten Sätzen; kompakter Kalorienbogen in der Übersicht; Zieldatum-Schnellwahl und Segmente wachsen mit der Textgröße; deckende Pull-down-Menüs
- [x] 6c.2 „Notiz zum Satz“ am aktuellen Satz, „Übungsnotiz“, Satznummer als Taste; Pausenleiste wächst mit der Textgröße; „Mit Vorwerten beenden“, Abschluss der Zusammenfassung fest unten; „Sichern“ in Plan- und Übungseditor
- [x] 6c.3 Check-in ohne doppeltes Gewicht, eine Laufanzeige, Cardio-Live in Warnfarbe außerhalb der Zone, Farbwelt als Einzelauswahl
- [x] 6c.4 „Rückgängig“ nach schnellem Hinzufügen, „+“ bei gespeicherten Gerichten, Protein nicht doppelt im Mengenschritt, „Wasser erfassen“ im Menü
- [x] 6c.5 Makro-Raster am anderen Tag, alle Goldens neu, voller Lauf grün

## 7. Abschluss

- [x] 7.1 Prüfpunkt R5-1 (Screenshots, Besitzer: „Passt, weiter“)
- [x] 7.3 Council-Runde 4 mit Screenshots in Graphit und Mitternacht (Sol 8,7, Opus 8,6, keine Blocker)
- [x] 7.2 `openspec validate --specs --strict` nach dem Archivieren
