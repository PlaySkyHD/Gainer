# Design

## Context

Der Testfix aus #645 steht auf main (`apps/mobile/test/ui/access/access_screens_golden_test.dart`: `scrollUntilVisible` vor `ensureVisible`). #640 hat direkt nach der Listenregel einen eigenen Absatz zur Zentrierung mit `Scrollable.ensureVisible(..., alignment: 0.5)` vor Tipps unter der schwebenden Tab-Leiste ergänzt (Beispiel `more_screen_privacy_policy_test.dart`). Flutter ist gepinnt; Goldens passen zu x86-64-Linux.

## Goals / Non-Goals

**Goals:** eine Listenregel für Prüfen, Tippen und Golden; lokaler Laufzeit-Preflight vor Remote-Golden-Erzeugung in drei konsistenten Texten.

**Non-Goals:** Workflow-, Comparator-, Toleranz- oder PNG-Änderungen; Änderung des #640-Absatzes; neuer Test, der nur den Wortlaut nachbildet.

## Decisions

- Nur den Listenabsatz ersetzen; der #640-Absatz bleibt danach stehen. Reihenfolge ergibt sich: bauen/scrollen (Listenregel), bei Overlay zentrieren (#640), dann pumpen/tippen. Reine Golden-/Existenzprüfungen brauchen keine Zentrierung.
- Spec: MODIFIED „Referenzplattform der Mobile-Goldens“ um den Smoke-Lauf (Anforderungstext unter 500 Zeichen, alle Szenarien erhalten). Die Listenregel ist eine eigene Pflicht und wird gemäß Repository-Regel als ADDED-Anforderung angelegt, statt die Plattformanforderung zu verlängern.
- Der Smoke-Lauf läuft gezielt je geänderter Datei; die allgemeine schnelle Suite bleibt bei `--exclude-tags golden`.

## Risks / Trade-offs

- Ein roter Smoke-Lauf auf ARM/macOS ist erwartbar; Agenten könnten Laufzeitfehler als Pixelabweichung abtun. Gegenmaßnahme: Regel verlangt, den ganzen Output zu prüfen und nur Bildvergleichs-/fehlende-Referenz-Fehler zu tolerieren.
