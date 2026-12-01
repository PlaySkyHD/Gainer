## Why

Die App wirkte wie aus iOS-Bausteinen zusammengesetzt, aber nicht nativ: Sheets lagen im Dunkelmodus dunkler als ihre Zeilen, Kopfzeilen waren unausgewogen, Datum und Uhrzeit öffneten Apple-Räder in einem zweiten Sheet über dem Formular, häufige Aufgaben wie „Essen hinzufügen“ begannen mit einem Menü. Ein Design-Council (GPT Sol und Claude Opus) bewertete den Stand anhand von Screenshots mit 6/10, Sheets und Auswahl mit 4–4,5/10.

## What Changes

- Werkzeug `apps/mobile/tool/screenshots.sh`: nimmt alle wichtigen Zustände mit Beispieldaten in Hell, Dunkel und großer Schrift auf und erzeugt Übersichtsbögen für Design-Reviews.
- Design-Fundament: Sheets liegen eine Ebene über der Seite (dunkel heller, Zeilen heller als die Fläche), neutrale Grautöne im Hellmodus, ruhigeres Türkis, Karten mit 16 pt Rundung, Sheets mit 32 pt und Abstand zur Statusleiste.
- Sheet-Kopf wie eine Navigationsleiste: runder Schließen-Knopf links, Titel mittig und einzeilig, kompakte Kapsel rechts, alles auf 16 pt Rand. Menüs als Pull-down statt als Sheet mit Titel; Dialoge bleiben im sicheren Bereich, ihre Aktionen stehen fest unten.
- Eigene Auswahl statt Rädern: Monatskalender mit Sprung zu Monat und Jahr und Schnellwahl, Uhrzeit mit getrennter Stunden- und Minutenwahl, Dauer mit Minus/Plus und Vorschlägen. In Formularen klappt die Auswahl unter der Zeile auf; es öffnet kein zweites Sheet.
- Kontext-Sheets: destruktive Aktionen als rote Zeile am Ende statt als große Kachel; einheitlicher Zurück- bzw. Schließen-Knopf auf Seiten.
- Tab-Symbole Besteck (Essen), Hantel (Training) und Messuhr (Check-in); weicher Übergang über der Tableiste.
- Eine Ernährungs-Zusammenfassung für Übersicht und Essen: Kalorienring nur mit Ziel, farbige Makros mit Balken und Rest, deutsche Tausenderpunkte.
- Usability nach den echten Aufgaben (Gym zwischen den Sätzen, Küche, Wiegen am Morgen, kurzer Blick):
  - Training: Pausenleiste mit „Pause“, „+15 s“ und „Pause beenden“, Schnellstart „Pause starten“, große Timeransicht minimiert statt zu beenden; Position beim Wiederöffnen, Feldinhalt beim Antippen markiert, versehentlich erfasster Satz per Haken wieder offen, Alternativen beim Ersetzen, offene Sätze im Fehlwerte-Dialog, Heute-Karte auch im Tagebuch und Tagesaktionen über „…“.
  - Essen: Suche zuerst, „Wie gestern“, Zuletzt verwendet mit der letzten Menge, Mahlzeit nach Tageszeit, Barcode scannt sofort, Mengenschritt nennt das Ziel, direkte Aktionen bei Gerichten und Vorlagen.
  - Check-in: Körperziel mit Zusammenfassung und Zieldatum inline, Gewichtsfeld sofort tippbereit mit letztem Wert und Rückfrage bei Ausreißern, Startgewicht aus dem letzten Check-in, Ziel und Zeitraum im Gewichtsverlauf.
  - Übersicht und Essen: nach längerer Pause wieder heute; Gewichtskarte lädt zum Check-in ein, Widget und Kurzbefehl öffnen das Formular von heute.
- Gerätewechsel mit Wechselcode statt nur QR.

## Capabilities

### Modified Capabilities

- `app-design`: Flächen und Rundungen, Sheets und Kontextmenüs, Sheets mit Griff, Datumsauswahl, Kopieren mit Bestätigung, einheitliches Zeitformat „m:ss“, Vorgaben einer Dauerwahl in drei Spalten.
- `body-tracking`: schlanker Check-in mit Autofokus, letztem Wert und Ausreißer-Rückfrage mit Kommavorschlag, Schlaf, Zieldatum, Gewicht in der Kontoeinheit, Körperziel-Editor mit Halten und Richtungshinweis, Startgewicht aus dem Check-in, „Check-in eintragen“ als Hauptaktion.
- `cardio`: Aufwärmzeit mit Minus und Plus.
- `meal-tracking`: Menge in Stück, Übernehmen, Trefferliste, Online-Suche, Mehrere hinzufügen, gegliederte Startseite, Online-Wege, direkte Aktionen, Mengenschritt, wie zuletzt, Tageszeit, Barcode, nach Pause wieder heute, Zuletzt verwendet mit „+“.
- `ios-app`: Widget und Kurzbefehl „Check-in öffnen“ öffnen das Formular von heute.
- `offline-sync`: abgesicherte Geräteübergabe mit Wechselcode.
- `overview`: Tageswechsel mit Rückkehr zu heute, Tagesmarkierungen, Ernährungskarte, farbige Makros, Gewichtskarte mit „Check-in eintragen“, Ziel im Gewichtsverlauf.
- `rest-timer`: kompakte Leiste, kompakte und große Ansicht mit Anhalten und Fortsetzen, Shortcuts, Schließen, Ablauf, Anpassen, „Pause starten“ als Hauptaktion.
- `training-schedule`: Heutiges Training mit „Fortsetzen“, im Tagebuch und mit „…“ als Pull-down.
- `training-session`: Vorwerte, Kopf, Metadaten, Übungskarte, Satzzeile, Übungsauswahl, Satzstatus, Trefferflächen, Plan-Ansichten, Minimieren mit nächstem Satz, Fehlwerte-Dialog, Ersetzen, Zahleneingabe, Trainingsmenü, Neues Training, Leiste des Trainings-Tabs, erledigte Übungen zusammenklappen.

## Impact

Nur die App (`lib/ui/core`, die Screens aller Bereiche, Tests und das Vorschau-Konto in `integration_test/`). Kein Server, kein Sync-Vertrag, keine Migration, kein neuer MCP-Wert: Es werden nur vorhandene Werte anders dargestellt oder vorhandene Daten (letzte Menge, letzter Check-in, Vorwerte, Muskelzuordnung) als Vorschlag genutzt.
