# Design

## Context

`role_section` gibt den Abschnitt „Rolle“ in jeder Variante des Briefs aus.

## Goals / Non-Goals

**Goals:** Der Reviewer weiß vor dem ersten Befehl, dass er den Rechner nicht umstellt.

**Non-Goals:** Befehle technisch sperren.

## Decisions

- **Ein Satz in `role_section` mit zwei Beispielen:** Beispiele wie `dart --disable-analytics` zeigen, dass auch ein harmlos wirkender Schalter dauerhaft gilt. Verworfen: eine Regel in `code-review/SKILL.md`; sie beschreibt den Aufrufer, der Reviewer führt sie nicht aus.
- UI, lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Reviewer lässt nötige Installationen aus] → der Brief verlangt sie ausdrücklich und nur im Worktree.
