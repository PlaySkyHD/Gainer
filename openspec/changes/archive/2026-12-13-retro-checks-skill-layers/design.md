# Design

## Context

`architecture.md`, Abschnitt „Abhängigkeitsregel“, verbietet auch das Laden eines anderen `SKILL.md` als Verhaltensanweisung ohne Eintrag in `calls`; Querverweise zur Einordnung sind ausgenommen. `check_skill_layers.py` (`validate_links`) setzt das nur für Links in `SKILL.md`-Dateien durch.

## Goals / Non-Goals

**Goals:** Retro-Vorschläge halten die Skill-Schichten ein, bevor sie ins Refinement gehen; beide Fälle (Link aus `SKILL.md`, Link aus Referenzdatei) sind abgedeckt.

**Non-Goals:** neuer Check für Referenzdateien; Bereinigung bestehender Querverweise; Duplikat in `refine-issue`.

## Decisions

- Prüfpunkt in der Prüfliste statt mechanischem Check: Eine Probeauswertung für `refinement-readiness.md` ergab neun Leser/Ziel-Paare, die meisten zulässige Einordnungsverweise. Die Unterscheidung bleibt Urteil.
- Ort: direkt nach „Put a rule in one file …“ in Schritt 4, weil der Ausweg (Referenzdatei) dieselbe Ein-Ort-Regel nutzt. Wortlaut aus dem Refinement-Kommentar von #955 übernommen.
- Der Punkt nennt, dass `check_skill_layers.py` nur Links in `SKILL.md` erkennt, damit ein Vorschlag den Check nicht als ausreichenden Beleg fordert (#899).

## Risks / Trade-offs

- Prosa-Regel kann übersehen werden; Gegenmittel ist die Prüfung im Refinement (`refine-issue`), die Vorschläge ohnehin gegen den Zielstand prüft.
