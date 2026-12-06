## 1. Satzlogik und Texte

- [x] 1.1 `caffeine_sleep.dart`: Satzauswahl über/unter (Gleichstand = unter), heute/vergangen und Studienkonstanten mit Quelle; Unit-Test `test/domain/models/nutrition/caffeine_sleep_test.dart` (60/30, 30/30, 20/30, vergangen)

## 2. App

- [x] 2.1 `NutritionViewModel.caffeineDayIsPast` und Weitergabe an `CaffeineSheet(past:)`; Widget-Test: Sheet von gestern zeigt die „rechnerisch“-Variante
- [x] 2.2 Tageshinweis im Sheet direkt unter der Kurve (Warnsymbol nur bei über) statt des alten Toleranzhinweises; Widget-Tests für über/gleich/unter
- [x] 2.3 Infobereich „Wie wirkt Koffein auf den Schlaf?“ eingeklappt beim Öffnen, auf-/zuklappbar, Semantics-Zustand; Widget-Test mit allen Studienwerten, Abständen, Hinweis, Quelle und ohne persönliche Minutenangabe
- [x] 2.4 Große Schrift (1,3/1,5/2,0): alles per Scrollen erreichbar, nichts läuft über; Goldens Sheet mit Über- und Unter-Satz, Infobereich ein- und ausgeklappt, Textgröße 1 und 2 (über `goldens.yml`)

## 3. Backend

- [x] 3.1 `get_caffeine`: `hints.exceedsToleranceAtBedtime`, Tool-Beschreibung mit Studienwerten als Durchschnitt, Quelle und Verbot persönlicher Minutenangaben; Skill `fitness-data-principles` ergänzt
- [x] 3.2 `ConnectorFlowTests`: `exceedsToleranceAtBedtime` für Nutzer A über der Toleranz true, bei Gleichstand false, knapp darüber true; Nutzer B mit eigenen Standardeinstellungen (zwei Nutzer)

## 4. Prüfung

- [x] 4.1 `flutter analyze`, `dart format`, Komplexitätscheck, betroffene Flutter-Ordner; `dotnet build` und betroffene .NET-Tests

## Workflow follow-up

- Archivieren mit `openspec archive add-caffeine-sleep-hint -y`, danach `openspec validate --specs --strict`.
