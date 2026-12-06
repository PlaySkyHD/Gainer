# Tasks

## 1. App

- [x] 1.1 `CaffeineHalfLifeEstimate.estimate` mit Konstanten, Quellenkommentar und Quellenliste (D1); Unit-Test der vier Fälle, Rundung (x,25/x,75) und Begrenzung.
- [x] 1.2 Sheet „Halbwertszeit schätzen“ und Taste „Schätzen“ im Halbwertszeit-Sheet (D2, D3); Widget-Tests: „Übernehmen“ erst mit beiden Antworten, Übernehmen setzt −/+-Wert und speichert nur das Halbwertszeit-Feld, gleicher Wert ohne Speichern, Abbrechen ändert nichts, Antworten nach erneutem Öffnen leer, Quellen erreichbar, VoiceOver-Labels.
- [x] 1.3 Goldens des Sheets bei Textgröße 1 und 2 (hell, dunkel) über `goldens.yml`.

## 2. Abschluss

- [x] 2.1 `openspec validate add-caffeine-half-life-estimate --strict`, `dart format`, `flutter analyze`, betroffene Flutter-Tests grün; CI-Jobs (Mobile, Goldens, Sonar) belegt pr-delivery am Head.
