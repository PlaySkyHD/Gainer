# Design

## D1 Berechnung

`CaffeineHalfLifeEstimate.estimate(smokes:, oralContraceptive:)` (Rundung und Begrenzung in `roundAndClamp`) in `apps/mobile/lib/domain/models/nutrition/caffeine_half_life_estimate.dart`, neben `caffeine_settings.dart`. Rohwert = `CaffeineDefaults.halfLifeHours` × (Rauchen ? 0,65 : 1) × (Pille ? 1,5 : 1). Rundung auf das nächste Vielfache von 0,5 h mit `(x / 0,5).round() * 0,5`; Dart rundet ,5 von null weg, also x,25 → x,5 und x,75 → x+1. Danach auf `CaffeineLimits` begrenzt. Fälle: 5,0 / 3,5 / 7,5 / 5,0 h. Die Faktoren und Quellen (Primärstudien, Theophyllin-Analogie für die Kombination als schwächster Teil) stehen als Kommentar an den Konstanten; die Quellenliste für das Sheet steht in derselben Datei, damit Code und Anzeige nicht auseinanderlaufen.

## D2 Einstieg

#709 stellt die Halbwertszeit nicht mit einem Regler ein, sondern mit −/+ im Sheet „Halbwertszeit“ der Seite „Koffein“ (auch auf „Persönliche Daten“). Die Taste „Schätzen“ steht dort direkt unter dem −/+-Wert und gehört zum Editor der Halbwertszeit; die anderen beiden Einstellungen bekommen sie nicht.

## D3 Assistent-Sheet

Eigenes `StatefulWidget` mit zwei `bool?`-Antworten, geöffnet über `showGainerSheet` über dem Halbwertszeit-Sheet. Fragen als `GainerSegmentedControl<bool>` mit `value: null` (keine Vorauswahl) und `semanticsGroupLabel` = Frage. Ergebnis und Hinweis in einem `Semantics(container, excludeSemantics)` als ein Element. „Quellen“ als `GainerTextAction`, die die Liste ein- und ausblendet. Kopf: „Abbrechen“ links, „Übernehmen“ rechts (deaktiviert ohne beide Antworten). Inhalt in `SingleChildScrollView`, damit Textgröße 2 scrollt.

„Übernehmen“: Ist das Ergebnis gleich der wirksamen gespeicherten Halbwertszeit, schließt das Sheet ohne Speichern; sonst speichert es über `PersonalDataViewModel.saveCaffeineHalfLife` (Outbox wie jede Profiländerung) und schließt erst ohne Fehler, Fehler stehen im Sheet. In beiden Fällen gibt es das Ergebnis zurück, und das Halbwertszeit-Sheet setzt seinen −/+-Wert darauf. Abbrechen und Wischen liefern null und ändern nichts. Die Antworten leben nur im State des Sheets; beim erneuten Öffnen sind beide Fragen leer.
