## Context

Graphit Signal (PR #467) hat ein flaches, fast farbloses System eingeführt: warme Neutrale, ein Signal je Welt, einfarbige Makros, Mono-Kennungen als Abschnittsköpfe, Auswahl als Umkehrung. Welten unterschieden sich nur im Signal. Der Besitzer will einen lebendigeren Dunkelmodus, farbige Ernährung und eine klarere Hierarchie, ohne die Barrierefreiheit aufzugeben. Verbindlich ist die Umsetzungs-Spec R5 (Stand 3. Dezember 2026) mit dem Prüfskript `r5_palettes.py` (3.489 Regeln, 0 Fehlschläge) und der Referenz `goal_progress.py` (32 Fixture-Fälle); diese Datei fasst sie zusammen.

## Goals / Non-Goals

**Goals:**

- Drei Welten (Graphit, Mitternacht, Iris) mit Familie und Stil; Widgets verzweigen nie nach Welt.
- Kalorienbogen, farbige Makros, Jetzt-Panel, Sans-Abschnittstitel, Auswahl mit Rahmen.
- Ziel-Fortschritt in App und MCP mit gemeinsamer Fixture.
- Alle Kontrast- und Farbfehlsichtigkeitsregeln für jede Welt × Palette als Test.

**Non-Goals:**

- Volt-Formen, Feed, Ränge, Auto-Pause, Auswertung von „Transparenz reduzieren“.
- Weltabhängige Widgets, Live Activity oder Startbilder (bleiben Graphit).
- Neue öffentliche Endpunkte, Sync- oder Schemaänderungen.

## Decisions

### Architektur (R5 B)

- `GainerPaletteFamily` (graphit, mitternacht) liefert acht `const`-Paletten mit eigenem Standard-Signal; `GainerColorWorld(id, name, summary, family, signals)` leitet daraus ab. Gleiche Signale ergeben die `const`-Instanzen selbst; Iris tauscht einmalig per `withSignal` (nur für flache Paletten, gecacht).
- `GainerColors` bekommt genau vier Felder: `info`, `macros` (`GainerMacroColors`), `depth` (`GainerDepthColors`: `accentText`, `kicker`, `doneTint`, `selectionFill`, `selectionFrame`, `gradientStart`) und `style` (`GainerWorldStyle`). Ist ein Stilmerkmal aus, trägt die Rolle ihre Rückfallfarbe (`primaryText`, `secondaryText`, `surface`, `elevatedSurface`, `signal`). `selectionFrame` ist immer gleich `accentText`.
- `GainerWorldStyle`: `flat` (Iris, Graphit hell und Fenster), `accentDark` (Graphit dunkel, Seite und Sheet: Akzenttext Limette, erledigte Zeile 9 % getönt), `accentDarkHighContrast` (nur Akzenttext), `depthDark` (Mitternacht dunkel, Sheet, Fenster: Stufe ≤ 1,15, Glow 0,12, Verlauf, Tönungen), `depthLight` (nur Akzenttext), `depthDarkHighContrast` (ohne Glow und Verlauf), `depthLightHighContrast` (ganz flach). Zugriff über `GainerDesign.styleOf`.
- Status aus dem Kontext: `GainerStatusColors.successOf`/`infoOf`; die Helligkeits-Fassade bleibt und zeigt auf Graphit. `no_static_palette_test.dart` verbietet statische Paletten in `lib/` außerhalb des Themes.
- Migration `mint` → `mitternacht` in `AppearanceSettings.fromJson` und `GainerColorWorlds.byId` über je eine Tabelle; ein Test hält beide gleich.

### Werte (R5 C)

- Alle Rollen aller 24 Paletten stammen 1:1 aus `r5_expected.json`, ins Repo übernommen als `test/ui/core/theme/color_worlds_expected.json`. Wer einen Wert ändert, ändert ihn zuerst im Skript.
- Graphit: Limette `#CCF82F` (dunkel HC `#E6FF7A`, hell `#BAFF3F` mit Tintenkontur). Mitternacht: Mint `#3DF2A0` (dunkel HC `#6FF7BA`), Akzenttext hell `#08705D`, Verlaufsanfang `#2EE6C8`, Tönungen 12 % Signal über `surface` als Konstanten. Iris: Lavendel `#D2C4FF`.
- Makros je Stufe gleich in allen Welten (Protein `#6EA0FF`, Kohlenhydrate `#FFC247`, Fett `#E879D9` dunkel); Info dunkel HC `#C4EAFC`.
- Kontrastregeln C.6 als Dart-Tests über alle Welten × Paletten, gemischt mit `blend8` wie das Skript (Hälften zur geraden Zahl).

### Bausteine (R5 D)

- `GainerCalorieArc`: Box 192 × 172, Band 12 pt auf Radius 82, 270° ab 135°, Teilstriche 90–95 pt, Radialzeiger 72–92 pt, Kerbe 4 pt Bogenlänge über dem Ziel, Verlauf per `SweepGradient` mit Drehung. Mitte `readoutL` (36 pt) mit „kcal übrig“; Rückfall auf die Leitskala ab Textgröße 1,3 oder mehr als fünf Zeichen. Semantik unverändert.
- `GainerMacroBar`/`GainerMacroDot`: Farbmarke 8 × 8, Balken `GainerScaleEmphasis.macro` (6 pt, Zeiger 2 × 14), Protein-Rest hervorgehoben; `GainerMacroValue.macro` optional, sonst Position.
- `GainerSectionHeader` in Geist `headline` mit Wert in `meta` und optionaler `action`; Panelköpfe über `gainerPanelKennung`; `GainerKennung(kicker: true)` färbt in `colors.kicker`.
- `GainerNowPanel` und `GainerGlow` (radialer Hellpunkt oben rechts, nur bei `style.glow`, markiert für `countGlows`).
- Auswahl über `GainerSelection.frame` als Vordergrund, damit Formen ihre Größe behalten; Kalender „heute“ als Zahl 600 mit Strich.
- Verlauf nur auf Kalorienbogen und Pausenbalken (`GainerScale(segmented)`).

### Ziel-Fortschritt (R5 F)

- Ganzzahlige Rechnung in Hundertstel kg (`body-goal-progress-v1`), Trend seit Zielbeginn ab drei Messpunkten, Bewertung je Zielart; App (`BodyGoalProgress.evaluate`) und Server (`BodyGoalProgressCalculator`) lesen dieselbe Fixture. Der Server liefert `progress` in `get_body_goals` und `goal.progress` in `get_overview`, immer für heute.

### Lieferung

- Pakete K (Kern), BE (Backend und Fixture), AB, C, D, EF mit exklusivem Dateibesitz; ein PR auf `feat/app-ui-depth` mit diesem einen Change.

## Risks / Trade-offs

- [Mehr Farbe kann Bedeutung verwässern] → Makrofarben nur als Domänenfarbe, Signalbudget unverändert, Farbe nie allein; Tests über Signalgruppen und `countGlows`.
- [`GainerColors` hat 32 Parameter (Sonar S107)] → Bestand seit P0a mit 28 Rollen; neue Gruppen gebündelt in Typen mit höchstens sieben Parametern.
- [Blaues `highlight` in Mitternacht hebt beim Druck den Blaukanal der Warnung um wenige Stufen] → nur während des Drucks, Kontrast bleibt ≥ 4,5:1; im Test begrenzt.
- [Startbild bleibt Graphit] → in Mitternacht wechselt die Fläche beim Start sichtbar; akzeptiert wie der bekannte Sprung bei erzwungenem Hell/Dunkel.
