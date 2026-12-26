# Design

## Context

`HealthAuthorization` merkt sich „schon gefragt“ für die gemeinsame Anfrage, nicht je Typ. Kommt mit einem Update ein Typ hinzu, bleibt der Merker gesetzt, und der automatische Import liest auch den noch nicht angefragten Typ. Motivation: siehe proposal.md.

Apple belegt, dass `errorAuthorizationNotDetermined` eine noch nicht angefragte Freigabe meldet und Freigaben je Datentyp gelten. Nicht belegt ist, dass `HKSampleQuery` für einen einzelnen neuen Typ immer genau diesen Fehler liefert.

## Goals / Non-Goals

**Goals:**

- Die Regel steht dort, wo sie bei iOS-Änderungen geladen wird, und nennt ein Vorbild im Code.

**Non-Goals:**

- Bestehende Aufrufe umbauen, die schon immer gemeinsam angefragte Typen lesen.

## Decisions

- **Umgang statt Behauptung:** Der Regeltext sagt, wie der Code mit dem Fehler umgeht, und behauptet nicht, dass er kommt. Die stärkere Fassung ist nicht belegt.
- **Nur neu hinzukommende Typen:** `NativeHealthActivity.dailySums` wertet nur `errorNoData` als leer und bleibt so, weil Schritte und aktive Energie gemeinsam hinzukamen (#465). Eine Regel für jeden Aufruf mit mehreren Typen hätte diesen Code ohne belegten Fehler zum Verstoß gemacht.
- **Keine automatische Prüfung:** Ob ein Typ neu ist und ob ein Fehler andere Typen mitreißt, ist statisch nicht zuverlässig erkennbar. Das Vorbild sichert `testATypeNotYetAskedForCountsAsNoSamples` in `RunnerTests.swift` ab.

## Risks / Trade-offs

- [Das Vorbild wird umbenannt] → Die Anforderung verlangt ein Vorbild, das auf `main` existiert; wer es umbenennt, findet die Nennung per `git grep`.
