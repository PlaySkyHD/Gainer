## Context

Die Trainingslogik liegt in Dart. Ein `LiveActivityIntent` läuft im App-Prozess, auch im Hintergrund. Lebt die Flutter-Engine, kann Dart den Satz speichern. Hat iOS die App beendet und ist das Gerät gesperrt, ist der Sitzungsschlüssel (`WhenUnlockedThisDeviceOnly`) nicht lesbar, und Dart kann kein Konto öffnen. Der veröffentlichte Auftrag mit Belegen und Entwurf steht in #1188.

## Goals / Non-Goals

**Goals:** genau der gezeigte Satz, nie ein doppelter oder falscher; ehrliche Anzeige, wenn die App nicht bestätigt.

**Non-Goals:** siehe Proposal.

## Decisions

- **„−“/„+“ nativ, „Satz erledigt“ in Dart.** Der Entwurf steht im Zustand der Live-Aktivität und überlebt so das Prozessende. Beim nächsten Stand aus Dart gilt die jüngere Änderung.
- **Schlange mit Abholen und Ergebnis.** Dart holt den Befehl ab und meldet das Ergebnis; der Intent wartet höchstens 8 s. Ein nicht abgeholter Befehl wird entfernt und kann nie nachwirken. Verworfen: Nachholen beim nächsten Öffnen, weil der Nutzer den Satz inzwischen anders erfasst haben kann.
- **Eine Regel für Uhr und Sperrbildschirm.** `WorkoutSetCommands` prüft, führt nacheinander aus und merkt Änderungszeiten je Satz. Zwei gleichzeitige Befehle würden sonst mit getrennten ViewModels den Stand des anderen überschreiben.
- **Bestätigung erst nach Speichern, Pausenstart und neuem Kartenstand.** Danach darf iOS den Prozess wieder anhalten. Der Pausenstart wird höchstens 2 s abgewartet, weil eine Berechtigungsfrage offen sein kann.
- **`authenticationPolicy = .alwaysAllowed`** ausdrücklich, weil Entwicklerberichte ohne sie eine Face-ID-Abfrage zeigen.
- **Sitzung erst nach dem Entsperren lesen.** Startet iOS die App bei gesperrtem Gerät samt Flutter, ist der Schlüsselbund nicht lesbar. Bisher galt das als verlorene Sitzung und zeigte die Anmeldung. `readSessionCheckpoint` wartet nun auf das Entsperren.
- **Doppeltipp-Schutz 1 s** nativ, weil die Karte nach dem ersten Tipp schon den nächsten Satz zeigen kann.

## Risks / Trade-offs

- iOS fragt trotz Policy nach Face ID → Der Befehl läuft danach normal; Nachweis am Gerät nach dem Merge.
- iOS beendet die App während des Trainings → Hinweis statt Erfolg; der Nutzer öffnet die App.
- 160 pt Höhe → bei großer Schrift entfallen Titelzeile, Ziel und Balken.
