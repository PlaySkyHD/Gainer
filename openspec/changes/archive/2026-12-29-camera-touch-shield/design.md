# Design

## Context

Kamera und Scanner sind native View-Controller über dem `FlutterViewController`. Laut Apple ist der präsentierende View-Controller ihr nächster Responder. `FlutterViewController` leitet jede Berührung an Flutter weiter, ohne ihre Ansicht zu prüfen. Welche Koordinaten dabei auf dem Gerät ankommen, ist nicht gemessen; deshalb schützen zwei unabhängige Maßnahmen.

## Decisions

- **Filter im View-Controller:** `GainerFlutterViewController` merkt sich bei `began` nur Berührungen aus der eigenen Ansicht oder ihren Unteransichten und reicht spätere Phasen genau für diese weiter. Entscheidend ist der Beginn, damit Flutter nie ein Ende ohne Anfang oder einen Anfang ohne Ende sieht, auch wenn eine Plattformansicht unterwegs verschwindet.
- **Schließschutz im Sheet:** `NutritionViewModel.cameraOpen` gilt während `capturePhoto` und `scanBarcode`. `PopScope` hält Hintergrund-Tipp und Wischen auf, `AbsorbPointer` die Knöpfe. Kontowechsel und fehlende Einwilligung entfernen Routen weiterhin.
- **Nicht bei der Mediathek:** Sie ist schon zu, während iOS noch aus iCloud lädt; das Sheet muss sich dann schließen lassen (#1216).

## Alternatives

- `UIImagePickerController` ableiten: Apple unterstützt keine Unterklassen.
- Kamera als Sheet statt Vollbild: umgeht den Fehler nur.
- `isUserInteractionEnabled = false`: wirkt auf Treffertests, nicht auf die Responder-Kette.

## Risks

- Der Beleg auf dem Gerät folgt erst über TestFlight (Nachweis nach Merge in #1355).
