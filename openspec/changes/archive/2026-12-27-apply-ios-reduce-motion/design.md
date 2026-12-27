# Design

## Context

Über 30 Dateien fragen `MediaQuery.disableAnimationsOf` oder `maybeDisableAnimationsOf` ab. Flutter 3.47.7 setzt den Wert auf iOS nicht. `MediaQuery` baut bei einer Änderung von `reduceMotion` auch nicht neu.

## Goals / Non-Goals

**Goals:** Die vorhandenen Abfragen wirken auf iOS, ohne dass ein Baustein die Einstellung selbst beobachtet. Offene Seiten, Eingaben und Fokus überstehen das Umschalten.

**Non-Goals:** Neue Regeln für reduzierte Bewegung, Seitenübergänge des Frameworks, SwiftUI-Ansichten.

## Decisions

- **Zentral in `app.dart`.** Der `builder` des `CupertinoApp` setzt `disableAnimations: media.disableAnimations || reduceMotion`; `didChangeAccessibilityFeatures` baut neu. Navigator, Sheets und Bestätigungen liegen darunter und erben den Wert. Verworfen: Abfrage je Baustein, weil jeder das Umschalten selbst beobachten müsste.
- **`GainerAnimatedSize`.** Der State hält einen `GlobalKey` und hüllt das Kind in `KeyedSubtree`. Bei reduzierter Bewegung steht das Kind ohne `AnimatedSize`, sonst darin; der Schlüssel erhält Zustand und Eingaben beim Umschalten. Verworfen: sehr kurze Dauer (zeigt noch ein bis zwei Bilder in alter Größe) und Weglassen ohne Schlüssel (Eingabe ginge verloren).
- **Lint `animated_size`** nach dem Vorbild von `haptic_feedback`, damit der Layoutfehler nicht zurückkehrt.
- **`exercise_drawing_view.dart`** verliert Observer und eigene Plattformabfrage.
- **Kalenderpfeil:** `Duration.zero` wie in `GainerListRow`.

## Risks / Trade-offs

- [Bisher nie sichtbare Zweige wirken erstmals] → Audit und UI-Suite mit erzwungener Einstellung im Refinement (#1228); kein Inhalt und keine Aktion hängt nur an einer Bewegung.
- [Verhalten auf dem Gerät nur nach einem TestFlight-Build prüfbar] → Nachweis nach Merge im Issue.
