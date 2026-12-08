# Proposal

## Why

`create-idea` Schritt 5 setzt ein Label `idea` voraus, das es in `PlaySkyHD/Gainer` nicht gibt (`gh label list` ohne Treffer). Jede Idee endet deshalb mit derselben Meldung über ein fehlendes Label und einer improvisierten, uneinheitlichen Kennzeichnung: #596 und #648 heißen „Idee: …“ ohne Label, #774 trägt `enhancement` und verlor das Präfix im Refinement ohne Regel. `refinement` Schritt 7 schreibt nur den Body, nie den Titel (#775).

## What Changes

- `.agents/skills/create-idea/SKILL.md` Schritt 5: Ideen tragen das Titelpräfix „Idee: “ und das Label `enhancement`. Ein Label `idea` gibt es nicht; keines anlegen und kein fehlendes Label melden. Keine `ready`- oder Delivery-Labels setzen. Damit wird der bisherige Fallback formalisiert, ohne ein neues Label zu erzeugen.
- `.agents/skills/refinement/SKILL.md` Schritt 7: Beginnt der Titel mit „Idee: “, nach dem Rücklesen des Bodys einen Titel ohne Präfix setzen, der den refineden Scope nennt (`gh issue edit <n> --repo <repo> --title <titel>`), und ihn erneut lesen.

Abweichung vom Retro-Vorschlag: Der Zusatz „bzw. `agent-retro` nur für Retro-Findings“ entfällt, weil Retro-Findings über `create-issue` laufen, nicht über create-idea.

Non-Goals: kein Label `idea` anlegen; geschlossene Issues (#596, #648) nicht angleichen; `publish_issue_body.py` bleibt unverändert (schreibt nur den Body); Labels der Retro-Issues bleiben unverändert.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Einheitliche Kennzeichnung von Ideen“.

## Impact

Betroffen sind `.agents/skills/create-idea/SKILL.md` und `.agents/skills/refinement/SKILL.md`. Laufzeit, Datenverarbeitung, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
