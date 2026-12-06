# Design

## Context

Siehe `proposal.md` und Issue #707. Die Schritte 4–6 des zentralen Review-Adapters regeln bereits Brief, Diff-Abdeckung und neue Task-Runden. Die Hauptspec-Anforderungen „Unabhängiges Claude-Code-Review“, „Review vor dem Push als PR-Review“ und „Review-Fallback bei parent_not_active“ gelten weiter.

## Goals / Non-Goals

Ziel ist eine prüfbare Berichtspflicht für Regelabdeckung. Keine technische Behauptung über interne Modell-Lesevorgänge; kein Parser, keine neue Datensatzstruktur und keine neuen Skill-Abhängigkeiten. UI, Persistenz, Sync, API, Fachdaten, Analytics, RAG und AI-Integration der Anwendung sind nicht betroffen.

## Decisions

- Bestehende Regelauswahl beibehalten, Pflichtpfade im Brief einzeln benennen und Bestätigungen je Pfad prüfen. Fachregeln bleiben in ihren Instructions; eine zweite Kopie in Aufrufern würde divergieren.
- Fehlende Regeln erfordern Anwendung auf den betroffenen Code des ursprünglichen vollständigen Diffs. Nur Textnachlesen würde die Lücke der unabhängigen Prüfung erhalten.
- Am selben Head bleibt bereits belegte unabhängige Abdeckung gültig; neue Runde und bisherige Berichte müssen zusammen Pflichtliste und vollständigen Diff abdecken. Bei Headwechsel gelten die bisherigen erneuten Prüfungen; kein Zusammensetzen verschiedener Heads.
- Jede Ergänzung nutzt eine neue Task-ID und eine eigene stabile Request-ID; im bestehenden Fallback einen neuen nativen Claude-Subagent. Originalbrief, Basis/Head, vollständiger Diff-Scope, Befunde/Antworten, Einwände, Abdeckung und fehlende Regeln werden mitgegeben.
- Optionale Einstiegsdateien vorab auf Existenz prüfen. Auf Basis `40ab0080` existiert Root-`CLAUDE.md`, Root-`AGENTS.md` nicht. Tatsächlich erforderliche unlesbare Dateien bleiben Blocker.
- Bestehenden Laufdatensatz für Task-IDs und kombinierte Abdeckung nutzen. Keine Dependencies oder Migrationen.

## Risks / Trade-offs

- Freitext kann Bestätigungen auslassen → Pflichtliste sichtbar abgleichen und gezielt unabhängig nachprüfen.
- Umfangreiche Ergänzungen könnten bestehende Head-Regeln verwischen → Szenarien für gleichen und geänderten Head getrennt prüfen.
- Optionale Dateinamen könnten mit vorhandenen Instructions verwechselt werden → Ausnahme auf nachweislich fehlende optionale Einstiegsdateien begrenzen.

## Migration Plan

Skill und genau diesen Change im selben PR archiviert mit Hauptspec-Sync liefern. Historische Archive und PR #706 bleiben unverändert. Rücknahme über normalen Revert; keine Produktmigration.
