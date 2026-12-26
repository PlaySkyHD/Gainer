# Design

## Context

Der Assistent legt Wassertage unter einer zufälligen ID an, das Telefon unter der festen ID `waterIntakeDayId`. Zieht das Telefon den fremden Tag, übernimmt `adoptLocalDay` den lokalen Tag auf die Server-ID. Das Ergebnis des ersten Stands stimmt, der eigene Anteil geht dabei aber verloren. Der Pull wendet jede Serverversion einzeln an; ab der zweiten findet `mergeForeignChange` keinen Anteil und nimmt den allgemeinen Merge.

## Goals / Non-Goals

**Goals:** nach der Tagesübernahme dieselbe Regel wie bei gleicher ID, bis der Server die eigene Änderung bestätigt.

**Non-Goals:** andere Tagesressourcen, Server, Protokoll, Oberfläche.

## Decisions

- **Sync:** `adoptLocalDay` legt bei `waterIntakeAggregateType` den Anteil des lokalen Tages mit der gezogenen Version in der Arbeitskopie ab (`WaterOwnShare.entryFor`), wie `mergeForeignChange`. Ein lokaler Tag ohne Serverversion ist selbst der Anteil. Alle Leser arbeiten danach unverändert.
- **Lebensdauer:** Der Anteil gilt nur für seine `serverVersion`. Nach der Bestätigung rückt sie weiter, und es gilt der normale Merge.
- **Outbox:** Der Body bleibt ohne `ownShare`; gelesen wird nur die Arbeitskopie.
- **Lokale Persistenz:** kein neues Schema. Der Anteil steht in der Datenbank und übersteht Abbruch, App-Neustart und abgelaufene Sitzung.
- **Wiederholung und Duplikate:** Eigene Batches erkennt die App weiter an `originMutationId`.
- **App-Update:** Ein schon übernommener, noch wartender Tag hat keinen Anteil und verhält sich bis zur Bestätigung wie bisher. Die Herkunft der Menge ist dort nicht mehr bekannt; keine Migration.
- **Modell `formal/sync`:** unverändert, es bildet die Tagesübernahme nicht ab.
- UI, API, Fachdaten, Analytics, RAG und AI-Integration bleiben unverändert; keine neuen Dependencies.

Verworfen:

- `amountSetLocally` in der Arbeitskopie behalten: gälte auch nach der Bestätigung weiter und trägt bei Zugaben den eigenen Anteil nicht.
- Alle Stände eines Pulls vorher zusammenfassen: greift in den allgemeinen Pull ein und hilft nicht über mehrere Pulls.
- `log_water` mit fester ID: ändert den Server, bereits angelegte Tage blieben betroffen.

## Risks / Trade-offs

- [Beide Seiten erfassen dasselbe Glas] → Es zählt zweimal, wie bisher; der Nutzer kann die Menge setzen.
