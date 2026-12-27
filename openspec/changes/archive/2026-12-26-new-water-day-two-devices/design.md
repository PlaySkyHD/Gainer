# Design

## Context

Jedes Gerät bildet je Konto und Tag dieselbe ID (`waterIntakeDayId`). `mergeForeignChange` lässt eine Anlage ohne Basis nur für `fixedDayAggregateTypes` zu; Wasser fehlt dort. Die Tagesübernahme `adoptLocalDay` kennt die fachliche Regel schon, greift aber nur bei einer anderen ID.

## Goals / Non-Goals

**Goals:** kein Konflikt und keine verlorene Zugabe bei einem neuen Wassertag auf zwei Geräten.

**Non-Goals:** Tage mit gezogener Basis, Server, Protokoll, andere Ressourcen.

## Decisions

- **Sync, Zulassung:** `waterIntakeAggregateType` kommt in `fixedDayAggregateTypes`. Alle übrigen Bedingungen des Merges (unversendet, Basis 0, kein anderer Konfliktgrund) gelten unverändert.
- **Sync, Regel:** Für einen neuen Wassertag verwendet `mergeForeignChange` die Regel der Tagesübernahme (`_mergedWaterDay`, über `WaterOwnShare`) statt `threeWayMerge`. So gilt für gleiche und für verschiedene IDs dieselbe Regel, und der lokale Merker `amountSetLocally` wird ausgewertet, aber nicht gesendet. Verworfen: Basis `amountMl: 0` mit `threeWayMerge`; das ignoriert den Merker, und aus „auf 300 setzen“ würden 800 ml.
- **Sync, mehrere fremde Stände:** Der Pull wendet jeden Stand des ersten Geräts einzeln an. Die Arbeitskopie behält deshalb bis zur Bestätigung den eigenen Anteil (Zugaben seit der Anlage oder gesetzte Menge) unter dem lokalen Schlüssel `ownShare`, zusammen mit der Serverversion, für die er gilt. Jeder weitere fremde Stand wird mit diesem Anteil zusammengeführt, und spätere Eingaben schreiben ihn fort. Rückt die Version durch die Bestätigung weiter, gilt er nicht mehr. Verworfen: nur den Merker behalten; an der Obergrenze gekappte Zugaben gingen bei einer späteren Korrektur verloren, und nach der Bestätigung gälte eine alte gesetzte Menge weiter.
- **Eingabe, gleiche Menge:** Setzt der Nutzer ausdrücklich die Menge, die schon angezeigt wird, speichert die App das bei einem neuen, noch nicht bestätigten Tag trotzdem, sofern seine Menge bisher als Zugabe zählt. Sonst gälte die gesetzte Menge beim nächsten fremden Stand als Zugabe.
- **Sync, gleicher Stand:** Abweichend vom Lösungsschritt 3 in #1197 wartet die Änderung eines neuen Wassertags auch dann weiter, wenn ihr Ergebnis dem fremden Stand entspricht. Entfiele sie, überschriebe ein weiterer Stand im selben Pull die gesetzte Menge. Der Preis ist höchstens eine zusätzliche Mutation mit unveränderter Menge.
- **Wiederholung und Duplikate:** Eigene Batches erkennt die App an `originMutationId` und führt sie nicht zusammen. Nach dem Merge hat der Tag eine Basis, deshalb zählt ein weiterer Lauf nichts doppelt.
- **Modell `formal/sync`:** unverändert. Es bildet nur den Merge mit gezogener Basis und keine typspezifischen Regeln ab; Ablauf und Outbox in `mergeForeignChange` bleiben gleich.
- **Lokale Persistenz:** kein neues Schema. `ownShare` steht wie `amountSetLocally` im JSON der Arbeitskopie; der Payload an den Server nennt nur die vier vereinbarten Felder.
- UI, API, Fachdaten, Analytics, RAG und AI-Integration bleiben unverändert; keine neuen Dependencies.

## Risks / Trade-offs

- [Beide Geräte erfassen dasselbe Glas] → Es zählt zweimal. Das gilt heute schon für Tage mit Basis; der Nutzer kann die Menge setzen.
- [Tagesübernahme bei anderer ID (`adoptLocalDay`) und danach mehrere fremde Stände] → unverändert, gehört nicht zu #1197.
