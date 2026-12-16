# Design

## Context

`_SetNumber` (`set_row.dart`) öffnet das Satzmenü mit Flutters `CupertinoMenuAnchor`. Beim Öffnen ruft der Anker `FocusScope.of(context).setFirstFocus(_menuScopeNode)` auf. Der umgebende Scope ist der Scope der Route, der das fokussierte Zahlenfeld enthält; der Menü-Scope bekommt damit den Fokus. `WorkoutScreen._onEditingChanged` blendet daraufhin die Leiste über der Tastatur aus, iOS schließt die Tastatur, und der Viewport der Trainingsliste wächst (im Test von 360 auf 412 pt). Steht die Liste am Ende, liegt die Position danach über `maxScrollExtent` und federt zurück. `RawMenuAnchor._handleScroll` schließt das Menü, sobald ein Vorfahren-Scrollable scrollt; mit dem Menü-Scope kehrt der Fokus ins Feld zurück.

Die Fokuslogik der Satzfelder (Erfassen beim Verlassen, #816; Zubehörleiste; Rückkehr in die App) bleibt unverändert.

## Goals / Non-Goals

**Goals:**
- Satzmenü bleibt bei fokussiertem Zahlenfeld offen, Feld und Tastatur bleiben erhalten.
- Menüeinträge arbeiten auf gespeicherten Werten und hinterlassen keinen fokussierten Feldstand, der später die Änderung überschreibt.

**Non-Goals:**
- Andere Menüs (`GainerMenuButton`), Flutter selbst, Aussehen und Animation des Menüs.

## Decisions

1. **Eigener `FocusScope` um den Anker.** `FocusScopeNode.setFirstFocus` fordert den Fokus nur an, wenn der aufrufende Scope selbst den Fokus hat; sonst trägt es den Menü-Scope nur als nächsten Kandidaten ein (`widgets/focus_manager.dart`). Ein Scope direkt um den Anker enthält kein Zahlenfeld und hat nie den Fokus. Das Feld behält ihn, die Liste behält ihre Höhe, nichts scrollt. Ohne fokussiertes Feld hat das Menü ebenfalls keinen Fokus; Touch und VoiceOver brauchen ihn nicht.
   - Verworfen: Fokus abgeben und erst nach dem Zuklappen der Tastatur öffnen (sichtbare Verzögerung, widerspricht der Entscheidung „Tastatur bleibt offen“); Leiste stehen lassen (iOS schließt die Tastatur trotzdem); Flutter ändern (nicht in unserer Hand, echtes Scrollen soll das Menü weiter schließen).
2. **Einträge beenden zuerst die Eingabe.** `_SetNumber._menuEntry` umhüllt die Aktion jedes Eintrags mit `endSetFieldInput()` (`set_row.dart`): Hat ein Zahlenfeld (`SetFieldFocusNode`) den Fokus, ruft sie `unfocus()` auf und wartet `endOfFrame` ab, dann läuft die Aktion. Die Hülle sitzt am Menü statt in `_setMenu` (`workout_block_card.dart`), damit jeder heutige und künftige Eintrag sie bekommt. Das entspricht `_settledSet` beim Statusfeld. Ohne diesen Schritt schriebe das Feld beim späteren Verlassen seinen Text über eine Menüänderung oder in einen entfernten Satz. Das Menü schließt beim Wählen ohnehin, ein Scrollen danach stört nicht.

## Risks / Trade-offs

- Hardware-Tastatur am iPad: Pfeiltasten wandern nicht mehr automatisch ins Menü, weil es keinen Fokus bekommt. Gainer zielt auf Touch; akzeptiert.
- Ein späteres Flutter-Update könnte `setFirstFocus` ändern; der Regressionstest fängt das.
