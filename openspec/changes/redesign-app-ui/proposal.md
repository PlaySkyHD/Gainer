## Why

Die App wirkte wie aus iOS-Bausteinen zusammengesetzt, aber nicht nativ: Sheets lagen im Dunkelmodus dunkler als ihre Zeilen, Kopfzeilen waren unausgewogen, Datum und Uhrzeit öffneten Apple-Räder in einem zweiten Sheet über dem Formular, häufige Aufgaben wie „Essen hinzufügen“ begannen mit einem Menü. Ein Design-Council (GPT Sol und Claude Opus) bewertete den Stand anhand von Screenshots mit 6/10, Sheets und Auswahl mit 4–4,5/10.

## What Changes

- Werkzeug `apps/mobile/tool/screenshots.sh`: nimmt alle wichtigen Zustände mit Beispieldaten in Hell und Dunkel auf und erzeugt Übersichtsbögen für Design-Reviews.
- Design-Fundament: Sheets liegen eine Ebene über der Seite (dunkel heller, Zeilen heller als die Fläche), neutrale Grautöne im Hellmodus, ruhigeres Türkis, Karten mit 16 pt Rundung, Sheets mit 32 pt und Abstand zur Statusleiste.
- Sheet-Kopf wie eine Navigationsleiste: runder Schließen-Knopf links, Titel mittig und einzeilig, kompakte Kapsel rechts.
- Eigene Auswahl statt Rädern: Monatskalender mit Sprung zu Monat und Jahr und Schnellwahl, Uhrzeit als Stunden- und Minutenraster, Dauer mit Minus/Plus und Vorschlägen. In Formularen klappt die Auswahl unter der Zeile auf; es öffnet kein zweites Sheet.
- Kontext-Sheets: destruktive Aktionen als rote Zeile am Ende statt als große Kachel; einheitlicher Zurück- bzw. Schließen-Knopf auf Seiten.
- Tab-Symbole Besteck (Essen), Hantel (Training) und Messuhr (Check-in); weicher Übergang über der Tableiste.

## Capabilities

### Modified Capabilities

- `app-design`: Flächen und Rundungen, Sheets und Kontextmenüs, Datumsauswahl, Sheets mit Griff.

## Impact

Nur die App (`lib/ui/core`, betroffene Screens und Tests). Kein Server, kein Sync, keine Migration, kein neuer MCP-Wert: Es werden nur vorhandene Werte anders dargestellt.
