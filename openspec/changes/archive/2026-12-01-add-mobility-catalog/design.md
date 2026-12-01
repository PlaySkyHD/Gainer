# Design

## D1 – Eigene Tabelle statt neuer Übungstyp

Der Katalog ist statisch und serverseitig ausgeliefert. Eine eigene Tabelle hält Kraftkatalog, Volumen, PRs und Alternativen frei von Dehn- und Mobilitätseinträgen. Es gibt keine Sync-Ressource und deshalb keinen Protokoll-Bump.

## D2 – Regionen

`Regions` enthält Körperregionen-Schlüssel aus `MuscleRegions` (`chest`, `back`, `shoulders`, `arms`, `legs`, `core`), dieselben wie Filter und MCP des Kraftkatalogs. Die Zuordnung dient nur der Filterung.

## D3 – Suche

Wie im Kraftkatalog: jedes Suchwort muss im deutschen oder englischen Namen stehen, ein abschließendes „s“ bei Wörtern ab vier Zeichen ist optional (`ExerciseSearchTerms`). Der Server filtert im Speicher, weil der Katalog klein ist; die App filtert lokal mit `matchesCatalogSearch`-Logik.

## D4 – Auswahl

Aufgenommen: Dehnungen, Mobilitäts- und Kreisübungen, Faszienrolle. Ausgelassen: Cardio-Geräte und -Bewegungen (werden Cardio-Arten in #421) sowie Plyometrie und Kondition (eigenes späteres Thema).
