# Design

## Context

`ShareSnapshot.CreatedAtUtc` steht im JSON der Momentaufnahme und kommt aus dem injizierten `TimeProvider`. Alle übrigen Werte der Momentaufnahme dieses Tests sind fest. `ShareLinkTestHost.StartAsync` nimmt mit `configure` eigene Dienste an, bevor `AddGainerApi` die Systemuhr per `TryAddSingleton` einträgt.

## Goals / Non-Goals

**Goals:**

- Das Testergebnis hängt nicht von der Uhrzeit ab.
- Eine Koordinate an beliebiger Stelle außerhalb von `createdAtUtc` lässt den Test weiter scheitern.

**Non-Goals:**

- Änderungen an Produktcode, Testhost oder anderen Tests.

## Decisions

- **Nur den Wert von `createdAtUtc` ersetzen.** Nur `cardio` zu durchsuchen, übersähe eine Koordinate in `headline` oder einem neuen Feld daneben. Die Suche nach „47.1“ zu streichen, ließe Koordinaten in Grad unentdeckt.
- **Feste Uhr mit „47.1“ im Zeitpunkt.** Ohne die Ersetzung scheitert der Test damit immer, mit ihr nie. Ein unverdächtiger Zeitpunkt würde die Falle verdecken. `Assert.Contains("47.1", createdAt, …)` stellt sicher, dass der Fall vorliegt.
- **Uhr als private Klasse im Test**, wie in den anderen Testklassen. Es gibt nur diese eine Stelle, deshalb keine gemeinsame Hilfsfunktion.

## Risks / Trade-offs

- [Eine Koordinate im Erstellungszeitpunkt selbst fiele nicht auf] → Das Feld ist ein Zeitstempel vom Typ `DateTime` und kann keine Koordinate tragen.
