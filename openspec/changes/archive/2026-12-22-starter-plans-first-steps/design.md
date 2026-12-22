# Design

## Context

`createPlan` legt einen Plan offline an, `saveRhythm` den Rhythmus; beide schreiben je eine eigene Transaktion. Der Übungskatalog kommt vom Server und liegt danach im lokalen Cache. Die Übersicht zeigt fehlende persönliche Daten als einzeilige Karte.

## Goals / Non-Goals

**Goals:** ein Anfang ohne leeres Blatt; Übernahme ganz oder gar nicht, auch offline.

**Non-Goals:** neue Kennzahlen, Serverprogramme, geführter Vollbild-Ablauf.

## Decisions

- **Programme als Konstanten** in `starter_plans.dart` mit Katalog-ID, Kurzname, Sätzen und Wiederholungsbereich. Ein Test gleicht IDs und Namen mit `exercise-catalog.v3.json` ab. Der Bereich steht in `notes`, weil `PlanEntry` kein Feld dafür hat.
- **`LocalSyncStore.commitMutations`** schreibt mehrere Entwürfe in einer Transaktion und meldet `committedMutations` erst nach dem Commit. Der Aufrufer liefert eine Funktion, die in derselben Transaktion liest und die Entwürfe baut: So sieht die Prüfung auf einen vorhandenen Rhythmus auch einen, den ein Pull gerade erst geschrieben hat. `commitMutation` nutzt denselben Weg; Zusammenfassen und Outbox-Regeln bleiben gleich, daher ändert sich das TLA+-Modell nicht.
- **Reihenfolge der Outbox:** Die Outbox sortiert nach Anlagezeit. Die Einträge erhalten aufeinanderfolgende Millisekunden, Pläne vor Rhythmus. Der Sync schickt referenzierte Pläne ohnehin zuerst.
- **Rhythmus:** nur ohne lebenden Rhythmus, Modus Reihenfolge, ohne Wochenziel. Eine Löschmarke behält ihre ID wie bei `saveRhythm`.
- **Katalog:** Die Übernahme prüft nur den lokalen Stand, nie das Netz. Die Seite lädt den Katalog beim Öffnen nach, wenn er fehlt, und bietet „Erneut laden“ an.
- **Merker `firstSteps:state`** (`active`, `done`; fehlt = nicht entschieden) in den Metadaten des Kontos, nicht synchronisiert. Entschieden wird nach dem ersten vollständigen Pull und vor der Gewichtsübernahme aus Apple Health, sonst gälte ein neues Konto mit Waage als bestehend. Archivierte Pläne zählen dabei als Plan. Scheitert das Speichern von ×, gilt es bis zum Neustart.
- **Haken** leitet `FirstStepsViewModel` bei jedem Laden der Übersicht aus den Repositories ab; gespeichert werden sie nicht. Sind alle vier erledigt, setzt es `done`.
- **Schritt Ernährungsziel** ohne Körperziel wechselt zum Check-in-Tab und öffnet dort den Zieleditor, der danach den Rechner anbietet. Sonst öffnet der Rechner direkt.
- **Parameter (S107):** `CalendarScreen` bündelt persönliche Daten und Einstieg in `CalendarOnboarding`; die Zahl der Parameter sinkt.
- Verworfen: geführter Vollbild-Ablauf (Nutzerentscheidung), Pläne automatisch anlegen, Programme vom Server.

## Risks / Trade-offs

- [Kleine Programme unter 10 Sätzen je Muskel und Woche] → bewusst für Einsteiger; die App sagt „Startplan“ und verspricht nichts.
- [Eine Katalog-ID ändert sich] → Test gegen die Katalogdatei; auf dem Gerät sperrt die fehlende Übung die Übernahme.
