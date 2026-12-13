# Design

## Context

Einziger Leser von `CLEAN_REVIEW` ist `review_reason`, aufgerufen über `gitar_reason`. Der Regex verlangt am Satz- oder Absatzanfang ein großes „N“ (`(?=(?-i:N))`) oder „, and “ davor und lässt danach nur vier englische Formeln zu.

## Goals / Non-Goals

**Goals:** alle elf in #854 belegten Formeln erkennen, ohne einen bestehenden Handlungsfall zu `ready` zu machen.

**Non-Goals:** Vollständigkeit für künftige Formulierungen; eine neue Formel bleibt `action needed` und wird als Evidenz nachgetragen.

## Decisions

- **Formel aus Teilen statt Alternative je Satz.** Präfix, Kern mit Wortliste und Suffix sind getrennt kombinierbar. Bisher erzwang jede neue Gitar-Variante eine weitere Alternative. Verworfen: je Satz eine Alternative.
- **Geschlossene Wortliste.** X ist auf Befunde, Findings, Punkte und Probleme beschränkt. Verworfen: jedes Wort nach „keine offenen“, weil dann Einschränkungen wie „keine offenen Befunde außer …“ schwerer abzugrenzen wären.
- **Satzanfang groß bleibt Pflicht**, erweitert um die Anfangsbuchstaben der neuen Formeln (K, E, G, A, D, F). So bleibt ein kleingeschriebenes „aber keine offenen Befunde.“ nach Zeilenumbruch oder Punkt eine Einschränkung.
- **„✅ Approved“ allein genügt weiter nicht** (`.agents/skills/code-review/SKILL.md`: Approved beweist keine Befundfreiheit).

## Risks / Trade-offs

- [Präfix-Kombinationen erzeugen nicht beobachtete Sätze, etwa „Approved; no open findings found.“] → Sie sind ebenso eindeutig befundfrei; Einschränkungen bleiben durch Satzende `\.$` und großen Satzanfang ausgeschlossen.
- [Gitar formuliert neu] → bleibt `action needed`, sicherer Fehlerfall.
