## ADDED Requirements

### Requirement: Aktivitätsausgleich in den Ernährungs-Tools

`get_nutrition_days` MUST in `AppliedTarget` kcal und Kohlenhydrate einschließlich Aktivitätsausgleich liefern und bei eingeschaltetem Ausgleich `AppliedTarget.ActivityAdjustment` mit Status, Ausgleich, Bezugstag, aktiver Energie, Mittel, Anzahl der Tage, Anrechnung in Prozent und `limited`; bei `off` fehlt es. `get_nutrition_averages` und `get_week_review` MUST das Tagesziel mit Ausgleich nutzen, `get_nutrition_targets` MUST `activityAdjustment` je Version liefern.

#### Scenario: Ziel mit Ausgleich
- **GIVEN** Nutzer A hat den Ausgleich an, Ruhetag-Ziel 2.730 kcal mit 350 g Kohlenhydraten, gestern 1.150 kcal aktive Energie und ein Mittel von 630 kcal aus 12 Ruhetagen; Nutzer B hat andere Tage
- **WHEN** die verbundene App von Nutzer A `get_nutrition_days` für heute aufruft
- **THEN** nennt `AppliedTarget` 3.120 kcal und 447 g Kohlenhydrate und `ActivityAdjustment` den Status Applied, +390 kcal, gestern als Bezugstag, 1.150 kcal, 630 kcal aus 12 Tagen und 75 %, wie die Tageskarte der App, ohne Daten von B

#### Scenario: Ausgleich aus
- **GIVEN** der Ausgleich der gültigen Version ist aus
- **WHEN** die verbundene App `get_nutrition_days` aufruft
- **THEN** fehlt `ActivityAdjustment`, und `AppliedTarget` ist das Ziel der Tagesart

#### Scenario: Zielversionen lesen
- **WHEN** die verbundene App `get_nutrition_targets` aufruft
- **THEN** enthält jede Version `activityAdjustment` (true oder false)

### Requirement: Aktivitätsausgleich über MCP setzen

`set_nutrition_targets` MUST `activityAdjustment` optional annehmen; ohne Angabe ist der Ausgleich der neuen Version aus. Mit eingeschaltetem Ausgleich MUST das Tool ein Schreibgerät auf dem Sync-Protokoll verlangen, das den Ausgleich kennt (heute 16), sonst mit dem Hinweis ablehnen, die App zu aktualisieren. `apply_calculated_nutrition_targets` MUST die Einstellung der heute gültigen Version übernehmen.

#### Scenario: Einschalten über MCP
- **GIVEN** das Schreibgerät von Nutzer A ist mit dem aktuellen Protokoll registriert
- **WHEN** die verbundene App `set_nutrition_targets` mit `activityAdjustment: true` und nach Zustimmung mit dem Bestätigungstoken aufruft
- **THEN** legt sie eine Version ab heute mit Ausgleich an, und `get_nutrition_targets` liefert sie mit `activityAdjustment` true

#### Scenario: Älteres Schreibgerät
- **GIVEN** das Schreibgerät von Nutzer A ist mit dem Protokoll davor registriert
- **WHEN** die verbundene App `set_nutrition_targets` mit `activityAdjustment: true` und Bestätigungstoken aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und speichert kein Ziel; ohne `activityAdjustment` speichert es das Ziel mit Ausgleich aus

### Requirement: Nur den Aktivitätsausgleich über MCP ändern

Gibt `set_nutrition_targets` dieselben Werte (kcal, Makros, Ruhetag, Ballaststoffe, Salz) wie ein an diesem Tag gültiges berechnetes Ziel an, MUST das Ziel wie im Ziel-Editor der App berechnet bleiben, und nur der Schalter ändert sich. Die Bestätigung MUST nennen, wenn der Ausgleich der laufenden Version dadurch ausgeht. Gleicht auch der Schalter, MUST das Tool nichts speichern und `Unchanged` melden.

#### Scenario: Nur den Schalter eines berechneten Ziels ändern
- **GIVEN** Nutzer A hat ab heute ein berechnetes Ziel mit Ausgleich an
- **WHEN** die verbundene App `set_nutrition_targets` mit denselben Werten ohne `activityAdjustment` aufruft
- **THEN** nennt die Bestätigung „Aktivitätsausgleich aus.“ und „Das berechnete Ziel bleibt berechnet.“, und nach Zustimmung gilt ab heute das berechnete Ziel mit Herleitung und Körperziel, aber ohne Ausgleich; mit einem geänderten Wert wird es ein manuelles Ziel

#### Scenario: Schalter und Werte unverändert
- **GIVEN** Nutzer A hat seit 20 Tagen ein berechnetes Ziel und hat heute über `set_nutrition_targets` mit denselben Werten den Ausgleich eingeschaltet
- **WHEN** die verbundene App denselben Aufruf wiederholt
- **THEN** meldet das Tool `Unchanged` ohne neue Version, `recalculationHint` nennt weiter 20 Tage ab dem ersten Tag der Berechnung, und das Ziel von Nutzer B bleibt unverändert

## MODIFIED Requirements

### Requirement: Tagesaktivität in den Check-ins über MCP

`list_check_ins` MUST je lokalem Tag eine Zeile liefern, wenn es einen Check-in oder Tagesaktivität aus Apple Health gibt: Gewicht (ohne Check-in null), Werte des Check-ins, Schritte (der höhere Wert beider Quellen) und aktive Energie. Tage ohne beides fehlen; null heißt keine Daten, nie 0. Aktive Energie MUST nur über den eingeschalteten Aktivitätsausgleich in Tagesziele einfließen, nie in den Rechner.

#### Scenario: Tag ohne Gewicht
- **GIVEN** Nutzer A hat für gestern 9.200 Schritte und 480 kcal aktive Energie aus Apple Health, aber keinen Check-in; Nutzer B hat eigene Tage
- **WHEN** die verbundene App von Nutzer A `list_check_ins` aufruft
- **THEN** enthält die Antwort gestern mit `weightKg` null, 9.200 Schritten und 480 kcal, ohne Daten von B
