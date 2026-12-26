# Design

## Context

Jedes Gerät bildet je Konto und Tag dieselbe ID (`waterIntakeDayId`). `mergeForeignChange` lässt eine Anlage ohne Basis nur für `fixedDayAggregateTypes` zu; Wasser fehlt dort. Die Tagesübernahme `adoptLocalDay` kennt die fachliche Regel schon, greift aber nur bei einer anderen ID.

## Goals / Non-Goals

**Goals:** kein Konflikt und keine verlorene Zugabe bei einem neuen Wassertag auf zwei Geräten.

**Non-Goals:** Tage mit gezogener Basis, Server, Protokoll, andere Ressourcen.

## Decisions

- **Sync, Zulassung:** `waterIntakeAggregateType` kommt in `fixedDayAggregateTypes`. Alle übrigen Bedingungen des Merges (unversendet, Basis 0, kein anderer Konfliktgrund) gelten unverändert.
- **Sync, Regel:** Für einen neuen Wassertag verwendet `mergeForeignChange` `mergedWaterDay` aus der Tagesübernahme statt `threeWayMerge`. So gilt für gleiche und für verschiedene IDs dieselbe Regel, und der lokale Merker `amountSetLocally` wird ausgewertet, aber nicht gesendet. Verworfen: Basis `amountMl: 0` mit `threeWayMerge`; das ignoriert den Merker, und aus „auf 300 setzen“ würden 800 ml.
- **Sync, gleicher Stand:** Entspricht das Ergebnis der Servermenge, entfällt die wartende Änderung wie bei anderen Ressourcen.
- **Wiederholung und Duplikate:** Eigene Batches erkennt die App an `originMutationId` und führt sie nicht zusammen. Nach dem Merge hat der Tag eine Basis, deshalb zählt ein weiterer Lauf nichts doppelt.
- **Modell `formal/sync`:** unverändert. Es bildet nur den Merge mit gezogener Basis und keine typspezifischen Regeln ab; Ablauf und Outbox in `mergeForeignChange` bleiben gleich.
- UI, lokale Persistenz, API, Fachdaten, Analytics, RAG und AI-Integration bleiben unverändert; keine neuen Dependencies.

## Risks / Trade-offs

- [Beide Geräte erfassen dasselbe Glas] → Es zählt zweimal. Das gilt heute schon für Tage mit Basis; der Nutzer kann die Menge setzen.
