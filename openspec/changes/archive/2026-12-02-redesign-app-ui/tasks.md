## 1. Werkzeug

- [x] 1.1 `tool/screenshots.sh` mit Harness, Szenarien je Bereich, Hell/Dunkel, großer Schrift und Übersichtsbögen
- [x] 1.2 Vorschau-Konto (`richData`) mit Gewichtsverlauf bis heute, Mahlzeiten, Plänen, Trainings und Übungen mit Muskeln und Gerät

## 2. Design-Fundament

- [x] 2.1 Farbrollen für Flächen, Sheets (`elevated`), Segmente und Akzent; Rundungen 16/32 pt
- [x] 2.2 Sheet-Kopf als Navigationsleiste, Kapsel rechts, 16 pt Rand; Dialoge im sicheren Bereich mit festen Aktionen
- [x] 2.3 Pull-down-Menüs (`GainerMenuButton`), destruktive Aktionen als rote Zeile
- [x] 2.4 Kalender, Uhrzeit, Dauer und inline aufklappende Datumszeile statt Rädern
- [x] 2.5 Ernährungs-Zusammenfassung mit Ring und farbigen Makros, deutsche Datums- und Zahlenformate
- [x] 2.6 Tab-Symbole, Übergang über der Tableiste, große Schrift (Stapeln, Tableiste, Titel)

## 3. Bereiche

- [x] 3.1 Übersicht: Tageswechsel, Markierungen mit Legende, Ernährungskarte, Rückkehr zu heute
- [x] 3.2 Check-in: schlanker Check-in, Körperziel-Editor, Gewichtsverlauf mit Ziel, letzter Wert und Ausreißer-Rückfrage
- [x] 3.3 Essen: Hinzufügen ab der Suche, Mengenschritt mit Ziel, Wie gestern, Zuletzt mit Menge, Barcode direkt, direkte Aktionen
- [x] 3.4 Training: Kopf, Übungskarte, Satzstatus, Pausenleiste und Timeransicht, Ersetzen mit Alternativen, Fehlwerte-Dialog, Heute-Karte mit „…“
- [x] 3.5 Mehr: Sync und Gerätewechsel mit Wechselcode, Profil, Strava, Cardio-Phasen im selben Sheet

## 4. Review

- [x] 4.1 Council Runde 0 und 1 (GPT Sol, Claude Opus) anhand von Screenshots
- [x] 4.2 Usability-Audits je Kontext (Gym, Küche, Morgen, Übersicht) mit Gegenprüfung
- [x] 4.3 Council Runde 2 und 3: zuletzt GPT Sol 8,4 und Claude Opus 8,4 ohne Blocker; der Besitzer hat 8,4 als ausreichend freigegeben

## 5. Prüfung

- [x] 5.1 Golden-Dateien einmal neu erzeugen
- [x] 5.2 `flutter analyze`, Format, `test/ui`, `test/mobile_shell_test.dart`, `ui_design_flow_test`
- [x] 5.3 `openspec validate --specs --strict` nach dem Archivieren

## 6. Graphit Signal

- [x] 6.1 P0a Tokens, Schrift und Theme-Struktur: Graphit-Paletten, Farbwelt „Signal“, Geist und Geist Mono, Maße und Radien, Kontrast- und Skriptabgleich
- [x] 6.2 P0b/b1 Flächen, Navigation, Auswahl: Panel, Kennung, Listenzeile, Chip, Schalter, Segment, Tableiste, Sheet-Rahmen, Werkzeugtaste, Kalender, Zeitwahl
- [x] 6.3 P0b/b2 Tasten, Anzeigen, Eingabe: Taste mit Druckeffekt, Anzeige, Skala, Anzeigefenster, Signalmarkierung, Zusammenfassung, Bestätigung, Glyphen
- [x] 6.4 P0c Integration: Exporte, Druckeffekt der b1-Tasten, Signal-Zählhilfe, Kennungs-Lint mit Ausnahmeliste, Überlauf mit echten Schriften, Bereichstests, Goldens neu, Prüfpunkt-Screenshots
- [x] 6.5 Prüfpunkt 1: Bewertung der Screenshots durch den Besitzer
- [x] 6.6 A Übersicht
- [x] 6.7 B Check-in
- [x] 6.8 C Essen
- [x] 6.9 D Training
- [x] 6.10 E Cardio
- [x] 6.11 F Mehr und Konto
- [x] 6.12 G iOS nativ (Widgets, Live Activity, Startbild)
- [x] 6.13 Prüfpunkt 2: Council-Screenshots der Runde 3 in Hell, Dunkel, großer Schrift, „Kontrast erhöhen“, Mint und Iris
- [x] 6.14 Z Aufräumen: veraltete APIs entfernen, Ausnahmeliste der Kennungen kürzen, `ACCESSIBILITY.md`
- [x] 6.15 T1 Erscheinungsbild: Mehr › Darstellung mit Automatisch, Hell und Dunkel
- [x] 6.16 T2 Farbwelten Mint und Iris
