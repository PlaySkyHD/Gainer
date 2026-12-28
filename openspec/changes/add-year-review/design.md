# Design

## Context

Vorbild ist „Deine Woche“: Quelle aus lokalen Repositories, ViewModel, Karte, Zeile. Vollständiger Auftrag mit Herleitung der Schwellen: #1332.

## Goals / Non-Goals

Ziel ist ein Rückblick, der offline, ohne Server und ohne neue Datenhaltung entsteht. Nicht-Ziele stehen im Proposal.

## Decisions

- **Datenfluss:** lokale Repositories → `YearReviewSource.read()` → `findSetOutliers()` → Trainings ohne offene Sätze → `computeYearReview()` → Liste von Karten → Oberfläche. Rechnung und Bedingungen sind rein; das Jahr wird übergeben.
- **Satzregel** in `set_outliers.dart` ohne Bezug zum Rückblick, damit #1334 sie nutzen kann. Der geprüfte Satz ist nie sein eigener Vergleichswert.
- **Lokale Persistenz:** Sync-Metadaten des Kontos ohne Sync: `yearReview:dismissedYear` und `yearReview:confirmedSets:<Jahr>` (Satz-ID, Gewicht, Wiederholungen). Unlesbares gilt als leer, Schreibvorgänge laufen nacheinander.
- **Laden:** Die Übersicht rechnet nur im Januar und nur ohne ausgeblendete Karte. Die Zeile bestimmt nur Trainingstage. Der volle Rückblick entsteht beim Öffnen.
- **Oberfläche:** Karten sind eine `sealed class`; je Karte ein Widget mit einem Fortschritt von 0 bis 1. Der Wechsel ist eine Wischblende über `ClipRect` mit einem Controller, der bei neuem Tippen sofort endet.
- **Bild:** Die Teilen-Karte (360 × 640 pt, `TextScaler.noScaling`) liegt in einer `RepaintBoundary` innerhalb der Drehung; `toImage(pixelRatio: 3)` liefert sie ungedreht.
- **Farben:** eigene Rollen in `gainer_year_review_colors.dart`, in allen Farbwelten gleich.
- **Sync, API, Fachdaten, Analytics, RAG, AI:** nicht betroffen. Keine neuen Dependencies.
- **Verworfen:** Serverberechnung, öffentlicher Link, mitgelieferte Fotos, automatische Korrektur, Heatmap als Quelle (12 Monate bis heute statt Kalenderjahr).

## Risks / Trade-offs

- Frühere Reihenfolgen der Pläne sind nicht gespeichert → Es gilt die heutige; passt sie nicht zum Verlauf, entfällt die Karte über die 80-%-Grenze.
- „Bestätigt“ gilt nur je Gerät → Ein neues Gerät fragt erneut (Nutzerentscheidung).
- Die Fotoabfrage von iOS ist erst auf dem Gerät prüfbar → Nachweis nach Merge mit dem nächsten Release.
