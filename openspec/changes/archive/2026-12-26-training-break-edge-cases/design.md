# Design

## Context

App und Server rechnen den Rhythmus getrennt mit derselben Fixture. Zusammengefasste Pausen dürfen länger als 366 Tage sein; die Grenze gilt nur beim Eintragen.

## Goals / Non-Goals

**Goals:** die fünf Randfälle aus #1212 beheben, App und Server gleich halten.

**Non-Goals:** neue Pausenaktionen, geänderte Grenzen für neue Pausen, Protokollerhöhung.

## Decisions

- **Fachdaten, Suche nach dem nächsten Training:** Trifft die Suche auf eine Pause, springt sie auf deren letzten Tag, ohne einen der 60 Tage zu verbrauchen. An Pausentagen gibt es kein geplantes Training. Nach 9999-12-31, dem letzten Tag des Vertrags, endet sie ohne Treffer; der Sync begrenzt das Ende einer Pause nicht. Verworfen: ein größerer Horizont; er verschiebt die Lücke und findet sehr späte Einzeltermine.
- **UI, Kontext-Sheet:** Es verzweigt nur noch danach, ob ein Plan dran ist, nicht nach der Pause. Die Pausenaktionen kommen wie im Menü aus `trainingBreakEntries`, und der gewählte Wert wird weitergegeben. Die Karte „Pause“ ohne Training heute behält ihr eigenes Sheet.
- **MCP, Verschieben und Überspringen:** Status `OnBreak` wird vor den Zeitprüfungen abgelehnt. `Restore` durchläuft die Prüfung nicht.
- **MCP, Kürzen:** Die Grenzen entfallen nur, wenn `replacesFrom` eine vorhandene Pause trifft, `from` gleich bleibt und `through` nicht später liegt. Verworfen: Grenzen ganz streichen; sie schützen neue Einträge vor Tippfehlern.
- Lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration bleiben unverändert; keine neuen Dependencies.

## Risks / Trade-offs

- [App und Server weichen ab] → gemeinsame Fixture und einmaliger differenzieller Vergleich mit erzeugten Rhythmen.
- [Viele Pausen verlängern die Suche] → höchstens 200 Pausen, je Pause ein Sprung.
