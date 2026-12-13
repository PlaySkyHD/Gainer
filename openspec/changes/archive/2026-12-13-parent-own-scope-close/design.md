# Design

## Kontext

Der Refinement-Kommentar in #884 legt Lösung und Abgrenzung fest; dieses Design übernimmt sie.

## Entscheidungen

- **Kriterium im Parent-Body:** Ein Parent hat eigenen Lieferumfang, wenn sein Body eigene Akzeptanzkriterien hat und die Sub-Issues ausdrücklich davon ausnimmt. Keine Markierung, kein Label. Fehlt die Ausnahme, gilt der sichere Standard (Scope-Parent).
- **Schließen über den eigenen PR:** Der Parent wird wie ein normales Issue geliefert. Die Anforderung „Geschlossene Kinder allein SHALL keine automatische Schließung bewirken“ bleibt gültig, weil hier der eigene PR schließt, nicht die Kinder.
- **complete-parent-issue Schritt 3 unverändert:** Läuft der Skill später nach einem Kind-Abschluss, ist ein solcher Parent schon geschlossen und ergibt `already-closed`.

## Verworfen

- Parent erst nach allen Kindern schließen: gegenseitige Blockade bei `blocked_by`-Kindern.
- Eigenen Lieferumfang in ein Sub-Issue auslagern: für neue Zerlegungen möglich, aber keine Regel für bestehende Parents.
- Änderung an `create-pull-request`: nicht nötig.
