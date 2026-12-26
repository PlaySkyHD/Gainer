## Context

Die App kennt je Katalogübung die dauerhafte UUID aus `exercise-catalog.v3.json`, aber kein Bildfeld. Lizenzbewertung mit Quellen und Restrisiko, delegierte Entscheidungen und die Zuordnungstabelle stehen in Issue #1190.

## Goals / Non-Goals

**Goals:** richtige Zeichnung oder keine; offline; belegte Herkunft; ruhige, anhaltbare Bewegung; flüssige Auswahl.
**Non-Goals:** vollständige Abdeckung des Katalogs, neue Daten auf dem Server.

## Decisions

- **Nur belegte Herkunft.** Von 302 Übungen der Quelle stimmen bei 76 beide Phasen mit einem Everkinetic-Original überein (Kreuzkorrelation mindestens 0,935), bei 226 keine (höchstens 0,744). Nur die 76 kommen in Frage. Die Urheberangabe der Quelle allein genügt nicht, weil sie Everkinetic bei Phase 3 verschweigt.
- **Zeichnungen bleiben lesbare SVG-Dateien im App-Paket.** Apples DRM betrifft die Binärdateien; Zeichnungen in Dart-Code lägen darin und verstießen gegen das Verbot technischer Schutzmaßnahmen der CC BY-SA 4.0. Verworfen: Dart-Konstanten, Binärformat.
- **`path_parsing` mit eigenem Painter.** Jede Datei enthält genau einen Pfad. Verworfen: `flutter_svg` (sechs weitere Pakete), vorab gerenderte PNGs (größer, nicht in jeder Größe scharf).
- **Zuordnung in Dart, nicht auf dem Server.** Sie beschreibt mitgelieferte Dateien und muss zu genau dieser App-Version passen. Die Zeile weiß sofort, ob es eine Zeichnung gibt, und die Liste springt nicht.
- **Phasen angleichen über die `viewBox`.** Phase 3 ist in der Quelle um 1,104 größer; das Übernahmeskript gibt ihr eine entsprechend größere, mittige `viewBox`. Die Pfade bleiben unverändert.
- **Bewegung:** 1 s je Phase, 200 ms Überblendung (`Curves.easeInOut`). Zwischen den Wechseln läuft nur ein Timer, kein Ticker. Er steht bei reduzierter Bewegung, verdeckter Ansicht, angehaltener Animation, inaktiver App und außerhalb des sichtbaren Bereichs. Eine Taste hält an (WCAG 2.2.2).
- **Standbild rechts in der Zeile**, damit Titel mit und ohne Bild in einer Flucht stehen.
- **Keine MCP-Parität:** mitgelieferte Gestaltung ohne Nutzerdaten und Kennzahlen, fest an die App-Version gebunden; Ausnahme mit Grund in `backend.instructions.md`.

## Risks / Trade-offs

- [Ob FairPlay ein Verstoß gegen CC BY-SA sein kann, ist laut Creative Commons offen] → Dateien ungeschützt im Paket und öffentlich im Repository, Hinweis in „Lizenzen“; die Zeichnungen lassen sich ohne Datenverlust entfernen.
- [Falsche Zuordnung] → zweite unabhängige Prüfung aller Paare (acht verworfen, siehe Issue), Test auf UUID und Name.
- [Nur 77 von 1.176 Übungen] → Erweiterung, sobald weitere Zeichnungen belegt sind.
