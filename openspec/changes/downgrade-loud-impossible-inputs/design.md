# Design

## Context

Reviewer lesen `code-review.instructions.md` als Pflichtdatei. Der Brief wiederholt den Schweregrad für Akzeptanzkriterien, `implement-issue` regelt die Triage.

## Goals / Non-Goals

**Goals:** Praktisch nicht vorkommende, laut scheiternde Eingaben bleiben sichtbar, blockieren aber keinen Merge.

**Non-Goals:** Stille Fehler oder Eingaben von Nutzern herabstufen.

## Decisions

- **Regel an einer Stelle, sonst Verweise:** Die drei Bedingungen stehen nur in `code-review.instructions.md`. Verworfen: Kopien in Brief und Skill, weil Fassungen auseinanderlaufen.
- **Dateien eines Pull Requests zählen nicht als Einbringen:** Das Repository ist öffentlich; sonst griffe die Ausnahme im Anlassfall nicht. Die Prüfung scheitert dort laut.
- **Das Kriterium gilt dann als erfüllt:** Sonst blockierten die Merge-Kriterien trotz Hinweis.
- UI, lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Reviewer stuft echte Fehler herab] → alle drei Bedingungen brauchen einen Beleg, sonst gilt die übliche Einstufung.
