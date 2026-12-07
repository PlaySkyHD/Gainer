## Context

#752 liefert `CaffeineTimeline` (absolute Wanduhr-Minute, 7-Tage-Fenster, Hauptlinie M, „Mit Geplantem“), `CaffeinePeriod` (Tag, Woche Mo–So, Kalendermonat), `CaffeineHistoryViewModel` mit blockweise geladenen Tagen und `readCaffeineBounds()` sowie das MCP-Tool `get_caffeine_timeline`. Das fachliche Design steht vollständig in #753 (Entscheidungen K1–K5, Formeln, Rechenbeispiel).

## Goals / Non-Goals

**Goals:** vier Kennzahlen gleich in App und Server, belegt durch eine gemeinsame Fixture; Anzeige im Sheet für Woche/Monat; `summary` über MCP.

**Non-Goals:** Kennzahlen im Zoom „Tag“, in der Wochenrückschau oder einer eigenen Ansicht; Geplantes; Vergleiche zwischen Perioden; neue Einstellungen.

## Decisions

- **Intervall [S, E):** S = max(Periodenbeginn, 00:00 des frühesten Koffein-Tags), E = min(Periodenende, jetzt). E ≤ S → keine Kennzahlen. Weil nur Dosen bis jetzt zählen und E ≤ jetzt, gilt A = M.
- **Ø Koffeinspiegel exakt als Integral:** je Dose der Beitrag auf [max(tᵢ, S), min(tᵢ + 10 080, E)] mit dᵢ · h/ln 2 · (0,5^((a − tᵢ)/h) − 0,5^((b − tᵢ)/h)), geteilt durch E − S, auf ganze mg (0,5 weg von null). Keine Stichproben, damit App und Server übereinstimmen.
- **Nächte über Toleranz:** Tage D mit 00:00 ≥ S in der Periode, deren Schlafenszeit (vor 12:00 = nach Mitternacht) ≤ jetzt; gezählt wird gerundetes M(Schlafenszeit) > Toleranz.
- **Tage nie bei 0 mg:** abgeschlossene Tage (00:00 ≥ S, 24:00 ≤ jetzt) in der Periode, deren gerundetes M an jeder Minute 00:00–23:59 > 0 ist. Effizient: M fällt zwischen zwei Ereignissen (Dose, Fensteraustritt einer Dose) monoton, also liegt das Minimum an einem Tag an 23:59, an der Minute vor einer Dose oder an der Minute, an der eine Dose das Fenster verlässt (tᵢ + 10 081). Diese Kandidaten genügen; die Fixture ist maßgeblich.
- **Ø Tagessumme:** Mittel der exakten Tagessummen über Tage in [S, E) mit mindestens einem Eintrag mit Koffein und tᵢ ≤ jetzt; App und Server runden das Mittel erst auf Hundertstel, dann auf ganze mg (wie die Tagessumme); der Server rechnet dabei mit decimal. N = Anzahl dieser Tage; bei N = 0 null.
- **Laufzeit:** Die Berechnung durchläuft Dosen einmal je Kennzahl bzw. pro Kandidatenminute nur die Dosen im Fenster; bei einem Monat (31 Tage + 7 Vorlauf) und wenigen Dosen pro Tag unkritisch. Der Gitar-Hinweis aus #759 (Suche aller Dosen je Messpunkt) betrifft nur `mainAt`; die Zahl der Aufrufe bleibt klein (≤ 31 Schlafenszeiten plus Kandidaten), daher keine Änderung an `CaffeineTimeline`.
- **App:** Das Verlauf-ViewModel berechnet die Kennzahlen für die eingerastete Periode aus den geladenen Blöcken und dem frühesten Koffein-Tag aus den Grenzen; nur wenn die Seite geladen ist. Anzeige als `GainerGroupedSection` mit Kopf „Kennzahlen · <Periodentitel>“ und Fußnote; Werte rechts, „Ø“ per Semantik-Label ausgeschrieben. Keine eigene Animation.
- **Server:** `INutritionQueries.GetFirstCaffeineDateAsync` liest den frühesten lokalen Tag eines Eintrags mit Koffeinwert des angemeldeten Nutzers. `summary` als eigenes Ergebnis-Record mit den sieben Feldern.

## Risks / Trade-offs

- Rundung der Ø Tagessumme in App (double) und Server (decimal) könnte sich bei ,5-Grenzen unterscheiden → beide runden erst auf Hundertstel; ein Fixture-Fall mit Mittel in [x,495; x,5) belegt es.
- Monatsperiode lädt evtl. zwei Blöcke; die Kennzahlen erscheinen erst, wenn alle Blöcke der Seite geladen sind.
