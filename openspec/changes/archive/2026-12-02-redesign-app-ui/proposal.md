## Why

Die App wirkte wie aus iOS-Bausteinen zusammengesetzt, aber nicht nativ: Sheets lagen im Dunkelmodus dunkler als ihre Zeilen, Kopfzeilen waren unausgewogen, Datum und Uhrzeit öffneten Apple-Räder in einem zweiten Sheet über dem Formular, häufige Aufgaben wie „Essen hinzufügen“ begannen mit einem Menü. Ein Design-Council (GPT Sol und Claude Opus) bewertete den Stand anhand von Screenshots mit 6/10, Sheets und Auswahl mit 4–4,5/10.

Die erste Überarbeitung („Volt“, Türkis auf Schwarz) blieb nah am iOS-Grau und machte Akzentfarbe zugleich zu Text, Auswahl und Hauptaktion. Die Jury empfahl ein eigenes Gerätebild: Der Besitzer hat „Graphit Signal“ als Grunddesign gewählt.

## What Changes

- Werkzeug `apps/mobile/tool/screenshots.sh`: nimmt alle wichtigen Zustände mit Beispieldaten in Hell, Dunkel und großer Schrift auf und erzeugt Übersichtsbögen für Design-Reviews.
- Design-Fundament „Graphit Signal“:
  - warmes Graphit statt iOS-Grau: Seite dunkel fast schwarz, hell Papier; Panels mit 12 pt Rundung und feiner Kante statt Karten mit 16 pt, Sheets mit 24 pt, die eine Ebene über der Seite liegen (dunkel heller, Zeilen heller als die Fläche) und unter der Statusleiste enden
  - eine Signalfarbe nur als Fläche (Hauptaktion, laufender Fortschritt, was gerade läuft), höchstens eine Signaltaste je Screen; Akzent ist Textfarbe; Auswahl als Umkehrung; Aktionen erkennbar an Taste, Aktionssymbol, Chevron oder Werkzeugtaste statt an Farbe
  - Tasten mit 8–14 pt Rundung statt Pillen, Werkzeugtasten 44 × 44 pt statt Kreisen, Haken als Quadrate
  - Schriften Geist und Geist Mono v1.9.2 (SIL Open Font License 1.1, 8 Dateien, 1,11 MB im Bundle, Lizenz in der App); Leitzahlen als Anzeigen in Geist Mono, Kennungen in Versalien, Skala mit Zeiger statt Ring; Systemdialoge bleiben SF Pro
  - Anzeigefenster für Laufendes (Pausenleiste, Pausentimer, minimiertes Training, Bestätigung), in Hell und Dunkel dunkel
  - Farbwelten als Grundlage für eine spätere Wahl (Signal ist Standard); geprüft für WCAG 2.2 AA, „Kontrast erhöhen“ und Farbfehlsichtigkeit (Machado 2009)
- Sheet-Kopf wie eine Navigationsleiste: Werkzeugtaste X links, Titel mittig und einzeilig, Kopftaste rechts, alles auf 16 pt Rand. Menüs als Pull-down statt als Sheet mit Titel; Dialoge bleiben im sicheren Bereich, ihre Aktionen stehen fest unten.
- Eigene Auswahl statt Rädern: Monatskalender mit Sprung zu Monat und Jahr und Schnellwahl, Uhrzeit mit getrennter Stunden- und Minutenwahl, Dauer mit Minus/Plus und Vorschlägen. In Formularen klappt die Auswahl unter der Zeile auf; es öffnet kein zweites Sheet.
- Kontext-Sheets: destruktive Aktionen als rote Zeile am Ende statt als große Kachel; einheitlicher Zurück- bzw. Schließen-Knopf auf Seiten.
- Tab-Symbole Besteck (Essen), Hantel (Training) und Messuhr (Check-in); weicher Übergang über der Tableiste.
- Eine Ernährungs-Zusammenfassung für Übersicht und Essen: Leitzahl „kcal übrig“ mit Skala statt Kalorienring, einfarbige Makros in fester Reihenfolge mit Skala und Rest, deutsche Tausenderpunkte.
- Usability nach den echten Aufgaben (Gym zwischen den Sätzen, Küche, Wiegen am Morgen, kurzer Blick):
  - Training: Pausenleiste mit „Pause“, „+15 s“ und „Pause beenden“, Schnellstart „Pause starten“, große Timeransicht minimiert statt zu beenden; Position beim Wiederöffnen, Feldinhalt beim Antippen markiert, versehentlich erfasster Satz per Haken wieder offen, Alternativen beim Ersetzen, offene Sätze im Fehlwerte-Dialog, Heute-Karte auch im Tagebuch und Tagesaktionen über „…“.
  - Essen: Suche zuerst, „Wie gestern“, Zuletzt verwendet mit der letzten Menge, Mahlzeit nach Tageszeit, Barcode scannt sofort, Mengenschritt nennt das Ziel, direkte Aktionen bei Gerichten und Vorlagen.
  - Check-in: Körperziel mit Zusammenfassung und Zieldatum inline, Gewichtsfeld sofort tippbereit mit letztem Wert und Rückfrage bei Ausreißern, Startgewicht aus dem letzten Check-in, Ziel und Zeitraum im Gewichtsverlauf.
  - Übersicht und Essen: nach längerer Pause wieder heute; Gewichtskarte lädt zum Check-in ein, Widget und Kurzbefehl öffnen das Formular von heute.
- Gerätewechsel mit Wechselcode statt nur QR.

## Capabilities

### Modified Capabilities

- `app-design`: Farbrollen (Graphit, Signal, Kante, Spur), Typografie mit Geist und Geist Mono, Flächen und Rundungen, Tableiste mit Umkehrung, Toolbar-Aktionen als Werkzeug- und Kopftasten, gemeinsames Design, einheitlicher Screen-Aufbau, Druck-Feedback, Bestätigung im Anzeigefenster, Sheets und Kontextmenüs, Sheets mit Griff, Datumsauswahl mit Chips im Check-in, Kopieren mit Bestätigung, Farbkontrast und „Kontrast erhöhen“, einheitliches Zeitformat „m:ss“, Vorgaben einer Dauerwahl in drei Spalten; neu: Signal nur als Fläche, Aktionen ohne Farbe erkennbar, Auswahl als Umkehrung, Anzeigen und Kennungen, Skala statt Ring, Anzeigefenster für Laufendes.
- `body-tracking`: schlanker Check-in mit Autofokus, letztem Wert und Ausreißer-Rückfrage mit Kommavorschlag, Schlaf, Zieldatum, Gewicht in der Kontoeinheit, Körperziel-Editor mit Halten und Richtungshinweis, Startgewicht aus dem Check-in, „Check-in eintragen“ als Hauptaktion.
- `cardio`: Aufwärmzeit mit Minus und Plus.
- `meal-tracking`: Menge in Stück, Übernehmen, Trefferliste, Online-Suche, Mehrere hinzufügen, gegliederte Startseite, Online-Wege, direkte Aktionen, Mengenschritt, wie zuletzt, Tageszeit, Barcode, nach Pause wieder heute, Zuletzt verwendet mit „+“.
- `ios-app`: Widget und Kurzbefehl „Check-in öffnen“ öffnen das Formular von heute; Geist und Geist Mono statt Systemtypografie, Systemdialoge bleiben SF Pro.
- `offline-sync`: abgesicherte Geräteübergabe mit Wechselcode.
- `overview`: Tageswechsel mit Rückkehr zu heute, Tagesmarkierungen, Ernährungskarte, farbige Makros, Gewichtskarte mit „Check-in eintragen“, Ziel im Gewichtsverlauf.
- `rest-timer`: kompakte Leiste, kompakte und große Ansicht mit Anhalten und Fortsetzen, Shortcuts, Schließen, Ablauf, Anpassen, „Pause starten“ als Hauptaktion.
- `training-schedule`: Heutiges Training mit „Fortsetzen“, im Tagebuch und mit „…“ als Pull-down.
- `training-session`: Vorwerte, Kopf, Metadaten, Übungskarte, Satzzeile, Übungsauswahl, Satzstatus, Trefferflächen, Plan-Ansichten, Minimieren mit nächstem Satz, Fehlwerte-Dialog, Ersetzen, Zahleneingabe, Trainingsmenü, Neues Training, Leiste des Trainings-Tabs, erledigte Übungen zusammenklappen.

## Impact

Nur die App (`lib/ui/core`, die Screens aller Bereiche, Tests, das Vorschau-Konto in `integration_test/` und die gebündelten Schriften unter `assets/fonts/geist/`). Kein Server, kein Sync-Vertrag, keine Migration, kein neuer MCP-Wert: Es werden nur vorhandene Werte anders dargestellt oder vorhandene Daten (letzte Menge, letzter Check-in, Vorwerte, Muskelzuordnung) als Vorschlag genutzt.
