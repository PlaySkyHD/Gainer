# Design

## Context

`BodyMeasurementsDraft` nimmt ausgefüllte Eingaben beim Datumswechsel mit (`_carried`). Den gespeicherten Wert des neuen Tages zeigte das Formular nur als Platzhalter im leeren Feld. `GainerSheetDiscardGuard` schützt über `PopScope`; das Standard-X rief `Navigator.pop()` und `showGainerSheet` öffnet `GainerSwipeToDismiss` ohne `respectPopScope`, beide umgingen den Schutz.

## Goals / Non-Goals

**Goals:** Der Nutzer sieht vor dem Sichern, welchen Wert er ersetzt. Alle vier Schließwege verhalten sich gleich.

**Non-Goals:** andere Sheets, Sync, API und Speicherung.

## Decisions

- **Hinweis am Feld statt Rückfrage beim Sichern** (Nutzerentscheidung vom 26.12.2026). Der Entwurf nennt den ersetzten Wert über einen eigenen Getter: nur bei mitgenommenem, ausgefülltem Feld, dessen Eingabe ein anderer Wert ist. `GainerTextFieldRow` zeigt einen optionalen Hinweistext an der Stelle des Fehlertexts; ein Fehlertext steht darüber. Der Hinweis ist Teil des Knotens des Eingabefelds, der sichtbare Text ist für VoiceOver ausgeblendet, damit er nicht doppelt gelesen wird. Der ungenutzte Parameter `focusNode` der Zeile entfällt, weil die Konventionsprüfung (S107) keinen zusätzlichen Parameter zulässt.
- **X schließt mit `maybePop()`.** Ohne Schutz verhält es sich wie bisher. Das Standard-X zusammen mit einem Schutz nutzt nur dieses Sheet.
- **Sheet mit vorhandenen Bausteinen öffnen** (`showCupertinoModalPopup`, `GainerSwipeToDismiss(respectPopScope: true)`, `GainerSheetFrame`), wie `reorder_blocks_sheet.dart`. Verworfen: den Parameter hier in `showGainerSheet` einbauen (Doppelarbeit zu PR #1223) oder auf #1216 warten.

## Risks / Trade-offs

- `gainer_sheet.dart` wirkt auf alle Sheets mit Standard-X. Ein Test des Kopfs mit und ohne `PopScope` und die Tests unter `test/ui` decken das ab.
