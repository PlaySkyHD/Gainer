# Tasks

## 1. Teilen-Seite

- [x] 1.1 `SharePageTests`: Tests für leeres Gegenstück in beiden Richtungen, gleiche Strecke mit nur einer Dauer, anderes Gewicht, leeren Vergleich und Hinweis ohne Tabelle. Prüfung: Die Tests zu den Fehlern sind ohne den Fix rot.
- [x] 1.2 `SharePageWorkout.cs`: `Change`, `TimedChange`, `Comparison` und `Stats` nach Design ändern. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter SharePageTests` ist grün.

## 2. Übungsstatistik

- [x] 2.1 `exercise_statistics_view_model_test.dart`: Tests für den Wechsel der Kennzahl und das Behalten einer Kennzahl mit Werten. Prüfung: Der Test zum Wechsel ist ohne den Fix rot.
- [x] 2.2 `_preselectMetric` nach Design ändern. Prüfung: Der Befehl aus `scripts/affected_flutter_tests.py` ist grün.

## 3. Texte

- [x] 3.1 Beschreibungen von `get_workout` und `get_training_trends` und die drei Kommentare ergänzen. Prüfung: Der Build ist grün, `ConnectorFlowTests` laufen in der CI, die Kommentare stimmen beim Lesen des Diffs.
