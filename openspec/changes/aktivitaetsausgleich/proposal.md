# Proposal

## Why

Das Kalorienziel eines Tages hängt heute nur von der Tagesart ab. Wer sich an einem Tag deutlich mehr oder weniger bewegt als sonst, bekommt dasselbe Ziel. Eine Addition der Apple-Aktivitätsenergie würde doppelt zählen, weil Rechner und `tdee-observed-v1` die mittlere Aktivität schon enthalten. Gewünscht ist ein Ausgleich, der Essen zu aktiven Tagen hin verschiebt, ohne die mittlere Zufuhr zu ändern (#819).

## What Changes

- Neue Regel `activity-adjustment-v1` in App (Dart) und Server (`Gainer.Core`), geprüft mit der gemeinsamen Fixture `contracts/fixtures/activity-adjustment.json`: Bezugstag ist der Vortag X = D − 1; Basis ist der Mittelwert der aktiven Energie der 28 Tage vor X mit derselben wirksamen Tagesart (bei einer Version ohne Ruhetag-Ziel alle Tage), mindestens 7 Tage; Ausgleich = 0,75 · (A(X) − Mittel), halb von 0 weg gerundet, begrenzt auf −250 bis +1.000 kcal. Kohlenhydrate ändern sich um `floor(Ausgleich / 4)` g, Protein und Fett bleiben. Status `off`, `noData`, `insufficientHistory`, `applied` (mit `limited`).
- Neues optionales Feld `activityAdjustment` (bool) an der Zielversion: Dart-Modell, Sync-Codec, Zusammenführung, C#-Entity mit Migration (Standard `false`), Sync-Payload, Snapshots, API-Antwort und OpenAPI. Fehlt es in einer Mutation, gilt eine neue Version als „aus“, eine gespeicherte behält ihren Wert.
- Das Tagesziel enthält den Ausgleich überall, wo das Ziel eines Tages gilt: Tageskarte, Kalender, Übersicht, Durchschnitte, Wochenrückschau und MCP. Vollständige Tage für `tdee-observed-v1`, der Rechner und „Auslöser Rate verfehlt“ bleiben ohne Ausgleich.
- Oberfläche nach bestätigtem Entwurf: Schalter „Aktivitätsausgleich“ im Ziel-Editor (standardmäßig aus, ohne Health-Freigabe deaktiviert mit Grund), Zeile „Aktivitätsausgleich“ in der Tageskarte, Herleitungs-Sheet, Zusatz „inkl. ±X Aktivität“ auf der Ernährungskarte der Übersicht.
- MCP: `get_nutrition_days` liefert `AppliedTarget` mit Ausgleich und `AppliedTarget.ActivityAdjustment`; `get_nutrition_averages` und `get_week_review` nutzen das Tagesziel mit Ausgleich; `get_nutrition_targets` liefert `activityAdjustment` je Version; `set_nutrition_targets` nimmt `activityAdjustment` an. Tool-Beschreibung von `list_check_ins` und die Skills `fitness-data-principles` und `nutrition-energy-macros` beschreiben den Ausgleich.
- **Sync-Protokoll:** nächste freie Nummer (heute 16). Ressourcen bleiben für ältere Apps lesbar; `set_nutrition_targets` mit eingeschaltetem Ausgleich verlangt ein Schreibgerät auf dieser Nummer.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `nutrition-targets`: neue Regel `activity-adjustment-v1`, Feld und Schalter, Ziel eines Tages mit Ausgleich, Tageskarte und Sheet, Speichern und Synchronisation, keine Wirkung auf `tdee-observed-v1`.
- `body-tracking`: aktive Energie fließt nur über den Aktivitätsausgleich in Tagesziele, nie in Rechner oder Vorschläge.
- `ai-connector`: Ausgleich in den Ernährungs-Tools, `activityAdjustment` lesen und schreiben, Protokollsperre, Satz zur aktiven Energie in `list_check_ins`.
- `meal-tracking`: Zielvergleich mit dem Tagesziel einschließlich Ausgleich.
- `week-review`: Ernährung der Woche mit dem Tagesziel einschließlich Ausgleich.
- `overview`: Ernährungskarte mit Ziel einschließlich Ausgleich und Zusatz „inkl. ±X Aktivität“.

## Impact

- **App:** neue Domänenregel `activity_adjustment.dart`, `dayTarget` und alle Aufrufer (`nutrition_repository.dart`, `nutrition_averages.dart`, `week_review.dart`, `calendar_view_model.dart`), `NutritionTargetVersion`, Sync-Codec und Protokollkonstante, Ziel-Editor, Tageskarte, Sheet, Übersichtskarte.
- **Server:** neue Regel `ActivityAdjustment.cs`, `DayTarget`, `NutritionAverages`, `WeekReviewQueries`, `NutritionTargetVersion` mit Migration, Sync-Payload und Handler, Snapshots, `NutritionController`-Antwort, `SyncProtocol`/`SyncResourceProtocol`, MCP-Tools und Records, OpenAPI.
- **MCP-Skills:** `fitness-data-principles/SKILL.md`, `nutrition-energy-macros/SKILL.md`; `GainerMcpGuidance.Instructions` und `CalculatedTargetPlanner` unverändert (nennen nur die Herkunft der Daten bzw. nutzen keine aktive Energie).
- **Datenschutz:** nicht betroffen. `/datenschutz` nennt Schritte und aktive Energie aus Apple Health und den MCP-Zugriff bereits; kein neuer Empfänger, kein neuer HealthKit-Typ, keine neue Required-Reason-API, beide Privacy-Manifeste unverändert.
- **Security:** Der Ausgleich nutzt nur Tagesaktivität, Tage und Ziele des angemeldeten Nutzers; Lesen und Schreiben bleiben über `IUserContext` und den globalen Filter gebunden; keine Werte in Logs.
- **Breaking Changes:** keine für ältere Apps beim Lesen. Eine ältere App zeigt das Ziel ohne Ausgleich und überschreibt den Schalter einer gespeicherten Version nicht.
- **Kernjourney:** private Kernjourney (Ernährungsziele), standardmäßig aus.
- **Non-Goals:** Energieschätzung je Training und Schreiben nach Health (#820), Ausgleich ohne Health-Zugriff, Ausgleich am selben Tag oder Prognose, Umrechnung von Schritten, Änderungen an Rechner, `tdee-observed-v1` und „Auslöser Rate verfehlt“, Bündelung der Health-Freigaben (#815).
- **Deploy-Reihenfolge:** Backend vor TestFlight.
