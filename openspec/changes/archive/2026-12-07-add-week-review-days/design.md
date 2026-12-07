# Design

## Context

App (`computeWeekReview`) und Server (`WeekReviewCalculator.Compute`) rechnen die Rückschau als reine Funktion bei jedem Abruf neu und werden gegen dieselbe Fixture geprüft. Die Tageswerte entstehen aus denselben Eingaben, die heute schon die Wochenwerte speisen.

## Goals / Non-Goals

**Goals:** Tageswerte aus genau den Zwischenergebnissen ableiten, aus denen die Wochenwerte entstehen, damit die Konsistenzregeln (Tage mit Training = `trainingDays`, Tage mit `hit` = `caloriesHitDays` usw.) per Konstruktion gelten.

**Non-Goals:** Neue Eingaben, Speicherung oder UI.

## Decisions

- **Gemeinsame Zwischenschritte statt zweiter Rechnung.** Ernährung: eine Liste der erfassten Tage mit Kalorien- und Proteinstatus (`hit|missed|noTarget`) speist sowohl die Wochenzählungen als auch `days`. Training: dieselben Trainingseinträge der Woche (wie `training.workouts`), gruppiert nach lokalem Tag. Schritte: dieselbe Tagesmaxima-Tabelle (höherer Wert aus Tagesaktivität und Check-in), die der Durchschnitt nutzt. Cardio: Sekunden der nicht gelöschten Einheiten je lokalem Starttag, je Tag mit `(s + 30) / 60` gerundet. Alternative (separate Tagesrechnung) verworfen, weil sie die Konsistenz nur per Test, nicht per Konstruktion sichert.
- **Typ je Plattform.** Dart: `WeekReviewDay` als Record-Typedef und `enum WeekReviewTargetStatus { hit, missed, noTarget }`; ein Konstruktor mit acht Parametern würde Sonar S107 verletzen. C#: `WeekReviewDay` als `sealed class` mit `init`-Properties und `enum WeekReviewTargetStatus { Hit, Missed, NoTarget }`.
- **MCP-Status als String.** `WeekReviewDayResult.Calories`/`Protein` sind Strings `hit|missed|noTarget` (wie im Issue festgelegt), nicht die Standard-Enum-Serialisierung (`Hit`).
- **Rundung.** kcal und Protein je Tag ganzzahlig, Hälfte weg von null (wie die Wochendurchschnitte). Die Summe der Tages-Cardiominuten darf wegen Rundung je Tag von `cardio.totalMinutes` abweichen; die Fixture beschreibt das.

## Risks / Trade-offs

- [Clients prüfen `algorithmVersion == week-review-v1`] → In-Repo gibt es nur den Fixture-Test als Leser der Version; das MCP-Ergebnis bleibt additiv.
- [Zeitumstellung verschiebt Tageszuordnung] → Tage folgen dem lokalen Starttag wie bei den Wochenwerten; Fixturefall `zeitumstellung` deckt das ab.

## Migration Plan

Keine Migration; die Rückschau wird bei jedem Abruf neu berechnet. Rollback = Revert.
