# Design

## Context

Siehe proposal.md und Issue #819 (Regel, Quellen, Randfälle, bestätigter Entwurf). Heute bestimmt `dayTarget` (App) bzw. `DayTarget.On` (Server) das Ziel eines Tages nur aus Version und Tagesart. Tagesaktivität liegt als Sync-Ressource `DailyActivityDay` auf Gerät und Server (Protokoll 10). Aufrufer des Tagesziels: App `nutrition_repository.dart` (Tageskarte), `nutrition_averages.dart`, `week_review.dart`, `calendar_view_model.dart` (Übersicht); Server `GainerNutritionTools` (`get_nutrition_days`, `get_nutrition_averages`), `WeekReviewQueries` und `InsightQueries` (vollständige Tage für `tdee-observed-v1`). Das Sync-Protokoll steht auf main bei 15.

## Goals / Non-Goals

**Goals:**
- Eine Regel mit zwei Implementierungen (Dart, C#) und einer Fixture, exakt gleich gerundet.
- Jeder Aufrufer des Tagesziels außer dem Umsatz nutzt dieselbe Rechnung mit denselben Eingaben.
- Ältere Apps lesen und schreiben weiter, ohne den Schalter zu überschreiben.

**Non-Goals:**
- Keine gespeicherten Ausgleichswerte, kein Cache, keine neue Sync-Ressource.
- Keine Änderung an `tdee-observed-v1`, Rechner und „Auslöser Rate verfehlt“.

## Decisions

### Reine Regel mit ganzzahliger Rundung

`activity_adjustment.dart` und `ActivityAdjustment.cs` berechnen aus D, dem Schalter der Version, A(d) und k(d) das Ergebnis `{status, adjustmentKcal, referenceDate, referenceKind, activeEnergyKcal, baselineKcal, baselineDays, deviationKcal, limited}`. Mit n Verlaufstagen, Summe S und A = A(X) gilt roh = 3·(n·A − S) / (4·n); gerundet wird ganzzahlig halb von 0 weg (`sign · ((2·|Z| + N) ~/ (2·N))`), ebenso die angezeigte Abweichung (n·A − S)/n. So kippt kein x,5 durch `double`, und C# `MidpointRounding.AwayFromZero` ergibt dasselbe. Das Mittel μ bleibt als Zahl für die Anzeige (gerundet auf ganze kcal). Kohlenhydrate: `floor(ausgleich / 4)` ganzzahlig zu −∞. Ziel und Kohlenhydrate werden bei 0 begrenzt (Randfall sehr kleiner Ziele; im Issue nicht festgelegt, technische Grenze gegen negative Werte).

Alternative verworfen: Rechnung in `double` mit `round()` – bei Mitteln wie 630,5 liegt 0,75 · (A − μ) auf x,375/x,5-Grenzen und weicht von `decimal` ab.

### Eingaben je Aufrufer

Die Rechnung braucht für D die Tage D − 29 bis D − 1: aktive Energie und die wirksame Tagesart k(d) = Tagesart, die das Ziel eines Tages für d wählt (Version an d mit Ruhetag-Ziel → gewählte sonst automatische Tagesart; sonst null). App: ein Wert `ActivityHistory` (aktive Energie je Tag aus `DailyActivityRepository.readAll`, gewählte Tagesarten aus den Ernährungstagen) geht zusammen mit Zielplan und Rhythmus-Vorschau in `dayTarget`. `dayTarget` liefert `target` (mit Ausgleich), `baseTarget` (ohne) und `activityAdjustment`. Server: `DayTarget.On` bekommt das Ergebnis der Regel; `ActivityAdjustmentDays` baut aus Versionen, gewählten Tagesarten, automatischer Tagesart und `DailyActivityDay` die Eingaben. Projektionen und Tageslisten werden dafür um 29 Tage vor dem Fenster erweitert.

### `tdee-observed-v1` bleibt ohne Ausgleich

`InsightQueries.TargetOn` (vollständige Tage) nutzt weiter `DayTarget.On` ohne Ausgleich. So ändern sich vollständige Tage, beobachteter Umsatz und „Auslöser Rate verfehlt“ nicht (Spec „Umsatz ohne Aktivitätsausgleich“). Der Rechner liest keine aktive Energie.

### Feld `activityAdjustment` mit dreiwertiger Mutation

- App: `NutritionTargetVersion.activityAdjustment` (bool, fehlt = false); `toJson` und Sync-Codec senden den Wert immer, damit „aus“ von „unbekannt“ unterscheidbar ist. Zusammenführung über `NutritionTargetVersion.fromJson/toJson` wie die übrigen Felder.
- Server: Entity-Spalte `ActivityAdjustment boolean NOT NULL DEFAULT false` (Migration), Sync-Payload `bool?`, Draft `bool? ActivityAdjustment` (init, damit `NutritionTargetOptions` bei 7 Parametern bleibt, S107). Handler: neue Version `?? false`; gespeicherte Version mit `null` behält ihren Wert (Vergleich und Übernahme ignorieren `null`). Eine ältere App, die das Feld nicht kennt, erzeugt so weder Konflikt noch Datenverlust.
- Snapshots, `NutritionTargetVersionResponse` (optional, OpenAPI) und `get_nutrition_targets` liefern den Wert.

Alternative verworfen: Mindestprotokoll des Zielplans auf 16 anheben – ältere Apps verlören den Zielplan bis zum Update, obwohl sie ihn ohne Ausgleich richtig darstellen können.

### Sync-Protokoll

`SyncProtocol.CurrentVersion`, `SyncResourceProtocol.CurrentVersion` und `nativeSyncProtocolVersion` steigen auf die beim Merge nächste freie Nummer (heute 16, `ActivityAdjustmentVersion`/`ProtocolSixteen`). Kein Ressourcentyp bekommt ein höheres Mindestprotokoll. `set_nutrition_targets` mit `activityAdjustment: true` schreibt über `WriteAsync(ProtocolSixteen, …)`, ohne Angabe oder mit `false` wie bisher über Protokoll 6. Hintergrund: Eine App unter 16 würde eine eingeschaltete Version zwar nicht überschreiben (siehe oben), aber das Ziel ohne Ausgleich zeigen; der Assistent soll nichts einschalten, was das Schreibgerät nicht darstellt.

### Übernahme beim Speichern

- Ziel-Editor: Der Schalter startet mit dem Wert der heute gültigen Version; Speichern schreibt ihn in die Version von heute.
- Bedarfsrechner (App) und `apply_calculated_nutrition_targets` übernehmen den Wert der heute gültigen Version, damit eine Neuberechnung die Einstellung nicht still ausschaltet.
- `set_nutrition_targets` ohne Angabe: aus (Issue AC 9). Die Tool-Beschreibung sagt, den Wert aus `get_nutrition_targets` mitzugeben, um ihn zu behalten. Die Bestätigung nennt „Aktivitätsausgleich aus.“, wenn die laufende Version ihn an hat.
- `set_nutrition_targets` mit denselben Werten wie das an diesem Tag gültige berechnete Ziel behält es wie der Ziel-Editor der App als berechnet (`NutritionTargetWrites.KeptCalculated`) und ändert nur den Schalter; Mindestprotokoll dann 8 (Herleitung), mit Ausgleich an 16.
- Umschalten an einem berechneten Ziel legt ab heute eine Version mit derselben Herleitung an. Damit der Hinweis zur Neuberechnung sein Alter behält, setzt eine Version mit gleicher Herleitung und anderem Schalter die Zielphase der Version am Vortag fort (`RecalculationHints.CalculatedSince`, in der App `RecalculationHints.phaseStart`, Fixture `calculated-since.json`); `recalculationHint.targetEffectiveFrom` nennt den ersten Tag der Zielphase. Das lokale Ausblenden speichert die erste Version der Zielphase (`RecalculationHint.phaseVersionId`) statt der heutigen; ein bestehendes Ausblenden einer nie umgeschalteten Zielphase passt weiter. Gleiche Herleitung mit gleichem Schalter ist eine Neuberechnung (sie übernimmt den Schalter) und beginnt neu. Die Herleitung trägt kein Datum, deshalb unterscheidet erst der Schalter beides.
- `set_nutrition_targets` mit denselben Werten und demselben Schalter schreibt nichts (`Unchanged`), wie der Ziel-Editor, der dann ebenfalls nichts schreibt; ein geplantes Folgeziel bleibt dabei bestehen.

### Oberfläche

- Ziel-Editor: `CupertinoSwitch` in einer `GainerListRow` unter den kcal-Feldern mit Fußtext. Health-Status über `HealthActivityImporter.accessRequested`; ohne Anfrage ist Einschalten deaktiviert, darunter Grund und Aktion „Apple Health verbinden“ (gemeinsame Health-Anfrage des Importers). Ausschalten bleibt immer möglich.
- Tageskarte: eigene `GainerGroupedSection` mit einer `GainerListRow` unter der Karte (nicht im drückbaren Panel, damit sich die Gesten nicht überlagern). Wert rechts, ab Textgröße > 1,5 gestapelt über `GainerListRow`. Semantik-Label mit „plus/minus N Kilokalorien“.
- Sheet über `showGainerSheet` mit `GainerGroupedSection`s „Basis“, „Gestern“, „Anrechnung“, „Vorschau“ (nur am heutigen Tag mit Wert) und Aktion „In den Zielen einstellen“.
- Übersicht: Zusatz „inkl. ±N Aktivität“ unter dem Ziel der Ernährungskarte, nur bei Ausgleich ≠ 0.

### MCP

`AppliedTarget.ActivityAdjustment` (`Status`, `AdjustmentKcal`, `ReferenceDate`, `ReferenceDayKind`, `ActiveEnergyKcal`, `BaselineKcal`, `BaselineDays`, `DeviationKcal`, `CreditPercent`, `Limited`), fehlt bei `off`. `get_nutrition_averages` und `get_week_review` nutzen das Tagesziel mit Ausgleich. Beschreibungen von `get_nutrition_days`, `set_nutrition_targets`, `list_check_ins` und die Skills `fitness-data-principles` und `nutrition-energy-macros` werden angepasst; `GainerMcpGuidance` und `CalculatedTargetPlanner` bleiben (keine betroffene Aussage).

## Risks / Trade-offs

- [Mehrgeräte mit älterer App] Die ältere App zeigt das Ziel ohne Ausgleich → MCP-Sperre für das Einschalten, keine Datenänderung; nach dem Update stimmt die Anzeige.
- [Lesekosten] Jeder Aufruf liest 29 Tage Aktivität und Tagesarten mehr → kleine Tabellen je Nutzer, ein Bereichsabruf je Anfrage.
- [Ausreißer durch #820] Ohne Uhr steigt die aktive Energie an Trainingstagen nach #820, bis das 28-Tage-Mittel nachzieht → im Issue als empfohlene Reihenfolge dokumentiert; Ausgleich ist standardmäßig aus.
- [Rundung an der Grenze] Halbe kcal → ganzzahlige Rechnung und Fixture-Fälle 202,5 und −382,5.
- [Ein und aus am selben Tag] Der zweite Schalter ändert die heute begonnene Version, die dann der Version am Vortag gleicht; der Hinweis zählt das Alter dann ab heute → selten und harmlos; eine begonnene Version zu entfernen lehnt der Server ab.
- [Neuberechnung am Tag eines Umschaltens] Ersetzt eine Neuberechnung mit unveränderter Herleitung die heute umgeschaltete Version, unterscheidet sie sich vom Vortag weiter nur im Schalter; die alte Zielphase läuft dann weiter → selten, weil die Herleitung gleich bleiben muss. Unterscheiden ließe es sich nur mit einer Kennung der Berechnung in der Herleitung, also einer Vertragsänderung.

## Migration Plan

- Migration `AddActivityAdjustment`: Spalte mit Standard `false`, keine Datenänderung. Backend vor TestFlight ausliefern, damit Apps mit Protokoll 16 einen Server vorfinden, der das Feld speichert. Rollback: Migration zurücknehmen; der Schalter geht dabei verloren, Ziele bleiben.
- Beim Merge die nächste freie Protokollnummer nehmen und alle Stellen (Konstanten, Kommentare, Tests, Specs) anpassen.
