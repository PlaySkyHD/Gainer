## MODIFIED Requirements

### Requirement: Schritte nur aus Apple Health

Schritte SHALL als Tagessumme aus Apple Health angezeigt und mit dem Check-in gespeichert werden. Zusätzlich MUST die App die Tagessummen aus Apple Health als Tagesaktivität speichern, auch an Tagen ohne Check-in. Eine manuelle Eingabe MUST NOT angeboten werden.

#### Scenario: Keine Schrittdaten
- **GIVEN** Apple Health liefert keine Schritte für den Tag
- **WHEN** der Check-in angezeigt wird
- **THEN** steht dort „Keine Daten aus Apple Health“ und Schritte bleiben leer

#### Scenario: Schritte ohne Gewicht
- **GIVEN** der Import ist freigegeben und Apple Health meldet für gestern 9.200 Schritte, es gibt keinen Check-in
- **WHEN** die App geöffnet wird
- **THEN** speichert sie für gestern 9.200 Schritte als Tagesaktivität und synchronisiert sie

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern; Gewichtsimport, Workout-Export und Aktivitätsimport fragen getrennt. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen. Fehlende Leseergebnisse DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer Schritten und, nach Freigabe, Tagesaktivität und Workouts (siehe Szenarien).

#### Scenario: Health-Zugriff nicht erteilt
- **GIVEN** der Nutzer erlaubt keinen Health-Zugriff oder es werden keine Werte geliefert
- **WHEN** er Körpertracking und Training verwendet
- **THEN** funktionieren manuelle Check-ins und Workouts weiter und die App erklärt den fehlenden Datenstand ohne erfundene Werte

#### Scenario: Schritte beim Laden der Übersicht übernehmen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht lädt
- **THEN** speichert der Check-in 11.800 Schritte, die Änderung wird synchronisiert, und Gewicht und Schlaf bleiben unverändert

#### Scenario: Gewichtsimport fordert Gewicht-Lesezugriff gesondert an
- **GIVEN** der Nutzer hat den Gewichtsimport für einen Zeitraum noch nicht gestartet
- **WHEN** er den Import ausdrücklich startet
- **THEN** fordert die App den Gewicht-Lesezugriff getrennt an, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert

#### Scenario: Import erst nach Freigabe
- **GIVEN** der Nutzer hat den Import unter „Mehr → Apple Health“ noch nicht freigegeben
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health und liest nichts
- **AND** nach „Zugriff erlauben und übernehmen“ fragt sie einmal nur nach Lesezugriff und übernimmt danach bei jedem Öffnen selbst

## ADDED Requirements

### Requirement: Tagesaktivität aus Apple Health

Nach der Freigabe MUST die App bei Start und Rückkehr die Tagessummen von Schritten und aktiver Energie der letzten 35 lokalen Tage bis jetzt lesen und je Tag als `DailyActivityDay` speichern, nur wenn sich ein Wert geändert hat. Ein Tag ohne Probe MUST null bleiben, nie 0, und ein fehlender Wert DARF einen gespeicherten nicht löschen.

#### Scenario: Unveränderter Tag
- **GIVEN** gestern ist mit 9.200 Schritten gespeichert
- **WHEN** Apple Health beim nächsten Öffnen dieselben Werte meldet
- **THEN** speichert die App nichts neu

### Requirement: Tagesaktivität auf dem Server

Der Server MUST je Nutzer und Datum einen Tag mit ganzen Schritten (0–200.000) und aktiver Energie (0–20.000 kcal) halten, Basisversionen prüfen und Nutzer isolieren. Aktive Energie MUST NOT in Kalorienziele oder Vorschläge einfließen; die Schritte zählen für den Aktivitätsvorschlag wie die eines Check-ins, je Tag der höhere Wert.

#### Scenario: Tag ohne Check-in zählt für den Vorschlag
- **GIVEN** 20 Tage Tagesaktivität mit Schritten und keine Check-ins im Fenster
- **WHEN** der Aktivitätsvorschlag berechnet wird
- **THEN** zählen 20 Schritttage und es gibt eine vorgeschlagene Alltagsstufe
