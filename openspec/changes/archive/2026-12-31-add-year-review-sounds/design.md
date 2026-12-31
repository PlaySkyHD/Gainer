# Design

## Context

Die Timertöne laufen über `NativeTimerSounds` mit `.playback` und `.duckOthers`: hörbar bei stummem iPhone, Musik wird leiser. Für den Rückblick ist beides falsch.

## Decisions

- **`NativeYearReviewSounds`:** ein `AVAudioPlayer`, Kategorie `.ambient`. Sie mischt sich mit anderer Wiedergabe und folgt dem Stummschalter. Die Session wird nicht ausdrücklich aktiviert oder beendet. Ein neuer Ton löst den laufenden ab.
- **Vorrang:** Solange ein Timerton oder eine Cardio-Ansage läuft, spielt der Rückblick nichts. Alle teilen sich eine Audio-Session; `.ambient` würde den Timerton bei stummem iPhone abschalten.
- **`YearReviewEffects`** in Dart hält Ton-Wahl, laufenden Ton und geplante Haptik an einer Stelle. Karten melden nur den Moment. Der nächste Wechsel und das Schließen brechen alles ab.
- **Ticken und Aufprall** liegen in einer Datei, passend zu 900 ms Hochzählen; ohne Bewegung spielt der Aufprall allein (gleicher Ausschnitt).
- **Merker** `yearReview:soundOff` in den lokalen Metadaten des Kontos, wie die ausgeblendete Karte. Bis er gelesen ist, bleibt der Rückblick stumm.
- **Assets** entstehen mit `tool/generate_year_review_sounds.py` (NumPy, fester Startwert).

## Alternatives

- Systemtöne (`AudioServicesPlaySystemSound`): laut Apple ohne Audio-Routing, also nicht über Kopfhörer.
- Timerton-Wiedergabe mitnutzen: falsche Kategorie, nur ein gemeinsamer Player.

## Risks

- Klang, Stummschalter und Musik sind nur am Gerät prüfbar: Hörprobe nach dem nächsten TestFlight-Release (Nachweis nach Merge in #1361).
