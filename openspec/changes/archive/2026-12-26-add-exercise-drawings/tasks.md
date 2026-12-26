## 1. Zeichnungen

- [x] 1.1 Übernahmeskript `tool/extract_exercise_drawings.py`: feste Quelle, strenge Prüfung, neu geschriebene Ausgabe; Tests für abgelehnte Dateien
- [x] 1.2 63 Zeichnungen und `LICENSE.txt` unter `assets/exercises/`; Test prüft jede ausgelieferte Datei

## 2. Zuordnung

- [x] 2.1 `exercise_drawings.dart` mit 77 Übungen; Test gegen `exercise-catalog.v3.json` (ID, Name) und gegen die Dateien
- [x] 2.2 Zweite, unabhängige Prüfung jeder Zuordnung anhand der Zeichnung

## 3. Oberfläche

- [x] 3.1 Zeichnung mit Bewegung, Anhalten und reduzierter Bewegung; Widget-Tests für Wechsel, Anhalten, verdeckte Ansicht, inaktive App, nicht sichtbaren Bereich und unlesbare Datei
- [x] 3.2 Übungsansicht mit Zeichnung; Golden hell und dunkel, Widget-Test bei doppelter Schrift
- [x] 3.3 Übungsauswahl mit Standbild; Widget-Tests für Zeilen mit und ohne Bild, Superset, eigene Übung und VoiceOver; Golden

## 4. Lizenz und Dokumente

- [x] 4.1 Seite „Lizenzen“, `THIRD_PARTY_NOTICES.md`, `deploy/THIRD_PARTY_POLICY.md`; Widget-Test der Seite
- [x] 4.2 README, `ACCESSIBILITY.md`, Ausnahme in `backend.instructions.md`; geprüft im Review

## 5. Prüfung

- [x] 5.1 `flutter analyze`, Konventionsprüfung, betroffene Tests, alle Goldens; Größe der Assets vorher und nachher
