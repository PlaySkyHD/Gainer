# Design

## Context

Siehe proposal.md. Das Feedback-Formular (`_CounterAndDictation`) zählt bereits richtig mit `controller.text.trim().length` und einem immer sichtbaren Zähler. Beide betroffenen Sheets bauen ihren Inhalt in `build`; Änderungen am `TextEditingController` lösen dort heute keinen Neuaufbau aus.

## Goals / Non-Goals

**Goals:** ein wiederverwendbares Hinweis-Widget und die Sperre der Abschlussaktion über der Grenze.

**Non-Goals:** Feedback auf das neue Widget umstellen (bleibt immer sichtbar), Server- oder Domänenvalidierung ändern.

## Decisions

- **`GainerLengthHint` in `ui/core/components/`.** Nimmt die Zahl der Einheiten und die Grenze, nicht den Controller; so bleibt es zustandslos, und der Aufrufer entscheidet über die Sperre mit derselben Zahl. Hilfsfunktion `serverTextLength(String)` (= `trim().length`) im selben File, damit Zählung, Hinweis und Sperre nicht auseinanderlaufen. Alternative: Widget mit eigenem `ListenableBuilder` am Controller; verworfen, weil die Sperre der Taste ohnehin außerhalb des Widgets neu gebaut werden muss.
- **Neuaufbau über `ListenableBuilder`** am Controller nur um Feld-Hinweis und Taste, nicht `setState` bei jeder Eingabe.
- **Darstellung:** `GainerTypography.caption`, `secondaryText` bzw. `destructive`, rechtsbündig, `GainerSpacing.xs` Abstand, `Semantics`-Label „n von m Zeichen[, bitte kürzen]“ in einem eigenen Semantik-Knoten (`container: true`), sonst zieht die `ListView` im Muskel-Sheet Hinweis und Taste zu einem Element „… bitte kürzen, Antworten“ zusammen. Unter 80 % `SizedBox.shrink()`; die Schwelle ist `count * 5 >= limit * 4`, also ganzzahlig ohne Rundungsfrage.
- **Muskel-KI-Feld:** `minLines: 1`, `maxLines: 4`, `textInputAction: TextInputAction.send`; `onSubmitted` prüft die Grenze erneut und sendet nicht.

## Risks / Trade-offs

- [Mehrzeiliges Feld mit Send-Taste] → `textInputAction.send` verhindert Zeilenumbrüche per Eingabetaste; eingefügte Umbrüche bleiben erlaubt und zählen wie auf dem Server.
- [Rote Farbe allein als Signal] → Text „bitte kürzen“ und VoiceOver-Label tragen die Information zusätzlich.
