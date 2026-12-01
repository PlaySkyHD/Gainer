# Proposal

## Why
PR-Erstellung soll eine echte manuelle Development-Zuordnung herstellen und nachweisen; eine bloße Erwähnung im Body genügt dafür nicht.

## What Changes
Ein Metadaten-Check prüft diese Zuordnung und meldet das Ergebnis am tatsächlichen PR-Head. Ein Python-Helfer bündelt CLI-Abfragen, Mutation, Verifikation und Check-Veröffentlichung.

Keine Produkt-/API-/Datenmodelländerung, kein Deployment und kein automatischer Merge. Ruleset-Aktivierung nach Einführung des Checks ist ein separater administrativer Schritt. Keine Ausführung von PR-Code mit Schreibrechten.

## Capabilities
### Modified Capabilities
- agent-workflows: Manuelle PR-Issue-Verknüpfung und prüfbarer Nachweis.
