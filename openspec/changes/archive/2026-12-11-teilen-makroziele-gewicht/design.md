# Design

## Context

Siehe proposal.md, „Why“, und die Entscheidungen des Nutzers vom 2026-12-11 im Issue #931. Das geltende Ziel eines Tages kommt aus `get_nutrition_days` als `AppliedTarget` (kcal, Eiweiß, Kohlenhydrate, Fett, mit Aktivitätsausgleich); die Herkunft steht an der Zielversion (`NutritionTargetResult.Origin`, `Manual` oder `Calculated`). Der Sync weist eine unbekannte Herkunft ab, und ein berechnetes Ziel braucht Algorithmus, Grund und Herleitung (`NutritionTargetVersionDraft.ValidateAutomationMetadata`); `Manual` ist also verlässlich. Der Tag baut seinen Teil in `ShareDaySources`, Woche und Monat ihre Tage in `SharePeriodSources.NutritionDay`; daraus rechnen `SharePeriods.Nutrition` (mittleres Ziel, Eiweiß-Tage) und `ShareWeekSnapshots` (Ziele je Tag, „Kurz erklärt“).

Das Muster liefert #930: Die Regel steht im Core und wirkt beim Bau der Momentaufnahme, ein Kennzeichen sagt Fuß und Zusammenfassung, dass etwas fehlt.

## Goals / Non-Goals

**Goals:**
- Ohne Körpergewicht steht kein Makroziel eines nicht sicher von Hand gesetzten Ziels in der Momentaufnahme.
- Fuß und MCP-Zusammenfassung nennen es wie bei geschätzter Energie.

**Non-Goals:**
- Keine Änderung an Zielen, Rechner, MCP-Lesetools oder App.
- Keine Prüfung weiterer Werte über die Makroziele hinaus; Funde gehen als Folge-Issue.

## Decisions

### Regel im Core, angewendet beim Bau

`SharedMacros.TargetMacrosHidden(manual, withBodyWeight)` ist `!manual && !withBodyWeight`; `SharedMacros.VisibleTarget(target, manual, withBodyWeight)` liefert dann das Ziel mit Eiweiß, Kohlenhydraten und Fett als null, sonst unverändert. `manual` heißt: Die Zielversion des Tages hat die Herkunft `Manual`. Fehlt die Version, gilt das Ziel als berechnet (Rückfall „im Zweifel ausblenden“ aus dem Issue).

`ShareDaySources.BuildAsync` setzt `SharedDay.Target` damit und `SharedDay.TargetMacrosHidden`. `SharePeriodSources.NutritionDay` tut dasselbe für jeden erfassten Tag (`SharePeriodNutritionDay.TargetMacrosHidden`). Die Seite formatiert schon heute fehlende Makroziele (Balken ohne „von“, Kennzahl ohne „Ziel“, Tagesziel nur mit kcal).

Verworfen: die Regel erst in der Seite anwenden; dann stünden die Werte in der Momentaufnahme (Anforderung „Momentaufnahme beim Erstellen“).

### Folgen für die Woche

Weil die Ziele je Tag schon beim Bau fehlen, rechnen `SharePeriods.ProteinHitOrNull`, `ProteinTargetDays` und die Tage unter 90 % in „Kurz erklärt“ nur über Tage mit sichtbarem Eiweißziel. „Eiweiß erreicht“ ist ein Vergleich mit dem ausgeblendeten Eiweißziel und verrät dessen Grenzen; er fällt deshalb mit weg (Überschrift „Protein an x von y Tagen“, Zelle der Tagesübersicht). Bei einem von Hand gesetzten Ziel bleibt alles wie bisher.

### Mittleres Ziel

`SharePeriods.AverageTarget(days)` mittelt die Ziele wie bisher; hat ein Tag `TargetMacrosHidden`, fehlen die Makros des Mittels ganz. Sonst ergäbe ein Mittel nur über die von Hand gesetzten Tage ein Makroziel, das nicht zum mittleren kcal-Ziel passt. `SharePeriods.Nutrition` (Kennzahlen und „Ernährung im Schnitt“) und `ShareWeekSnapshots.Explained` („Kurz erklärt“) nutzen es. `SharedPeriodNutrition.TargetMacrosHidden` trägt das Kennzeichen für den Fuß.

### Seite

- Karte „Makros“ des Tages: Mit `TargetMacrosHidden` steht statt „Eiweiß ist ein Mindestziel …“ „Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.“ Der alte Satz erklärt Ziele, die die Karte dann nicht zeigt.
- „Makros je Tag“ der Woche: Strich und „Ziel … kcal“ nur an Tagen mit sichtbarem Makroziel (`Target.ProteinGrams` gesetzt; ein angewendetes Ziel hat immer alle drei Makros). Fehlt er an einem Tag deswegen, ergänzt die Erklärung „Ohne sichtbare Makroziele kein Strich.“
- Fuß: `SharePage.Contents` bekommt `macroTargetsHidden`; „Makroziele“ steht nach „Körpergewicht“ und „geschätzte Energie“. `SharePage.MacroTargetsHidden(snapshot)` wertet `Day`, `Week.Nutrition` und `Month.Nutrition` aus.

### MCP

`GainerShareTools.Summary` ruft `SharePage.MacroTargetsHidden` mit der Vorschau-Momentaufnahme auf, wie für geschätzte Energie. Die Tool-Beschreibung sagt: „the macro targets of a calculated target only with includeBodyWeight“. Die ausgelieferten Skills (`git grep -n -i -E 'share|teilen' -- src/Gainer.Api/Mcp`) nennen beim Teilen keine Ziele; die Zeile in `fitness-data-principles` nennt nur die Schalter und bleibt richtig.

### Nicht geändert

- App: Das Teilen-Sheet nennt in der festen Zeile „Kalorien, Makros“ (gegessene Werte), keine Ziele (`ShareLinkKind.fixedContents`); es bleibt unverändert.
- Datenschutzseite (`deploy/Caddyfile`, „Geteilte Seiten“): Sie nennt, was eine Seite höchstens zeigt („Tagesziel“, „Kalorien und Makros je Tag mit Tagesziel“), und keinen Rückschluss aus Makrozielen; das kcal-Ziel bleibt. Sie bleibt richtig, der Edge-Smoke unverändert. Privacy Manifeste sind nicht betroffen: Erhebung, Zwecke und Empfänger ändern sich nicht.

## Risks / Trade-offs

- [Eine geteilte Woche ohne Körpergewicht verliert „Protein an x von y Tagen“] → Folge der Entscheidung, Eiweißziele auszublenden; mit Körpergewicht oder von Hand gesetztem Ziel erscheint es wie bisher. Der Fuß nennt „Makroziele“.
- [Künftige Felder mit Zielen umgehen die Regel] → Die Regel steht als eigene Anforderung in `sharing`; neue Felder nutzen `SharedMacros.VisibleTarget`.

## Migration Plan

Keine. Teilen-Links sind in keinem Release; Momentaufnahmen aus Testumgebungen behalten ihren Stand. Ältere Momentaufnahmen ohne das neue Feld lesen es als `false`.
