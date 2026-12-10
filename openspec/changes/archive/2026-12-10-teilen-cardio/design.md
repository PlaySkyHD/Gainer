# Design

## Context

Motivation siehe proposal.md. Grundlage ist der Stand nach #824, #842 und #843:

- Tabelle `share_links` (Schema `tracking`) mit `Kind` als Text und Prüfbedingungen je Art.
- Momentaufnahme `schemaVersion: 1` als JSON mit höchstens 256 KB, gerendert von `SharePage` mit strenger CSP (Stil und Skript per Hash, `img-src 'self' data:`).
- `ShareSnapshotBuilder` verzweigt nach Art; `ShareLinkService` prüft Größe und Anzahl.
- `create_share_link` mit Bestätigungstoken; `includeHeartRate` mit Standard an.

#823 speichert die Strecke spaltenweise in `cardio_tracks` (`ICardioTrackStore`). Splits, Höhe und Bestzeiten liegen in der Einheit (`CardioSessionSnapshot`), Bestzeiten mit `EarlierBestEffortsAsync` und `CardioPersonalBests` wie in `get_cardio_session`. `GpsTrack`, `GpsTrackThinning` und `GpsRouteSummary` sind Ports der App.

## Goals / Non-Goals

Goals:
- Eine Cardio-Einheit als Momentaufnahme teilen, deren Strecke ohne Koordinaten und ohne die Bereiche um Start und Ziel gespeichert ist.
- Seite ohne fremde Hosts; der Server ruft beim Erstellen keinen externen Dienst.
- Schalter „Puls“ mit Standard aus für Cardio, ohne Krafttraining und Tag zu ändern.

Non-Goals: siehe proposal.md. Außerdem rechnet der Server Splits, Anstieg und Bestzeiten nicht neu, sondern übernimmt die gespeicherten Werte der Einheit.

## Decisions

### 1. Eigene Spalte `CardioSessionId`

`share_links` bekommt `CardioSessionId uuid null`. Die Prüfbedingungen ändern sich so:

- `CK_share_links_kind` erlaubt `Cardio`.
- `CK_share_links_target`: Bei `Cardio` ist nur `CardioSessionId` gesetzt; bei den anderen Arten ist sie null.
- `CK_share_links_meals` und `CK_share_links_body_weight` (neu): Cardio speichert beides als aus.
- `CK_share_links_notes` und `CK_share_links_heart_rate` erlauben Cardio.

Verworfene Alternative: die Id in `WorkoutId` speichern. Das spart eine Spalte, vermischt aber zwei Ressourcenarten in einer Spalte, verwirrt den Kontoexport und `list_share_links` und erschwert spätere Fremdschlüssel. Der Satz „Keine neue Spalte“ im Issue bezog sich auf das entfallene Kartenbild (Kommentar vom 2026-12-10: `MapImage` entfällt).

### 2. Verdecken und Vereinfachen (`ShareCardioRoute`, Core)

Eingabe ist die ganze Strecke mit den Pausen der Einheit. Start ist der erste, Ziel der letzte Punkt.

1. Verdecken:
   - Ein Punkt fällt weg, wenn seine Haversine-Distanz zu Start oder Ziel unter 200 m liegt.
   - Zwischen zwei verbliebenen Nachbarpunkten bleibt die Verbindung nur, wenn sie im selben Segment liegt (keine Pause dazwischen) und ihr kürzester Abstand zu Start und Ziel mindestens 200 m beträgt. Der Abstand wird in einer lokalen ebenen Projektion um den jeweiligen Mittelpunkt gerechnet.
   - Sonst beginnt ein neues Stück.
   - Stücke mit nur einem Punkt fallen weg.
2. Vereinfachen:
   - Ramer-Douglas-Peucker je Stück über die neue Methode `GpsTrackThinning.KeptIndicesOfSegments(track, segmentStarts, maxPoints)`, die die bestehende Toleranzsuche wiederverwendet.
   - Danach wird jede vereinfachte Verbindung erneut gegen beide Kreise geprüft. Schneidet sie einen, bleibt der ausgelassene Zwischenpunkt erhalten, der Start oder Ziel am nächsten liegt, und beide Hälften werden erneut geprüft, bis alle Verbindungen frei sind. Benachbarte Messpunkte schneiden nie, weil die Stücke dort schon getrennt sind.
   - Übersteigt die Zahl dadurch 500, läuft die Vereinfachung mit entsprechend kleinerem Budget erneut.
   - Reichen 500 Punkte nicht für zwei Punkte je Stück, bleiben die längsten Stücke.
3. Speichern:
   - Lokale abstandstreue Projektion um die Mitte der Bounding Box der verbliebenen Punkte.
   - Ganze Meter relativ zur linken unteren Ecke: `x` nach Osten, `y` nach Norden.
   - Dazu die Breite und Höhe der Box in Metern.
   - Lat/Lon verlassen den Server nicht.
4. Tempo:
   - Port von `CardioTrackMapData.tempoFractions` auf der ganzen Strecke: aktive Sekunden, Geschwindigkeit vom Vorgänger im Segment, Glättung über ±2 Nachbarn, Lage zwischen dem 10- und dem 90-%-Quantil, unter 0,1 m/s Spanne 0,5.
   - Je verbliebenem Punkt wird die Stufe `min(4, ⌊Anteil · 5⌋)` gespeichert. Die Seite färbt jede Verbindung nach der Stufe ihres Endpunkts in 5 Stufen zwischen den Farben `info` und `text` der Seite, wie die App zwischen `info` und `primaryText` mischt.
5. Kilometermarken: wie `CardioTrackMapData.markersOf` (Schritt 1, 2, 5, 10 … km, höchstens 20 Marken), aber nur Marken mit mindestens 200 m Abstand zu Start und Ziel, projiziert wie die Punkte.

Verworfene Alternativen:
- Den Rand des Kreises interpolieren: Das erzeugt Punkte genau auf 200 m und macht den Radius und damit den Mittelpunkt leichter rekonstruierbar als das Abschneiden an echten Messpunkten.
- Koordinaten speichern und erst beim Rendern projizieren: Dann stünden Koordinaten in der Datenbank der Momentaufnahme, obwohl die Seite sie nie braucht.

### 3. Momentaufnahme `cardio`

`ShareSnapshot.Cardio` (`SharedCardioSession`) enthält:

- Sportart als Schlüssel und als deutschen Namen (`CardioActivityTypes.Label`), Start und Ende lokal, aktive Sekunden (`CardioPauses.ActiveDuration`).
- Distanz in km und ob sie per GPS gemessen ist, Anstieg und Abstieg, Energie (`SharedEnergy`).
- Splits als Index, Meter, aktive Sekunden, Anstieg, Abstieg und Puls (nur mit Puls).
- Höhenprofil: Distanz und geglättete Höhe je Punkt. Port von `GpsElevation` (Lücken linear füllen, gleitender Median über 5 Punkte), auf höchstens 300 gleichmäßig verteilte Punkte ausgedünnt. Das Profil enthält keine Koordinaten und deckt die ganze Distanz.
- Bestzeiten mit Distanz, Sekunden und `isPersonalBest`.
- Strecke (siehe 2), Notiz (nur mit Schalter), Puls (siehe 4).
- Bleibt nach dem Verdecken kein Stück übrig, steht `route` mit leeren Stücken in der Momentaufnahme, damit die Seite den Hinweis zum verdeckten Bereich zeigt.

`Workouts` bleibt leer. Schnellster Kilometer und Befunde rechnet die Seite aus den Splits, damit die Momentaufnahme nur Daten trägt.

### 4. Puls

Wirksam ist der Puls nur mit Schalter und Pulsdaten: Die Reihe hat einen Wert über 0 oder die Einheit hat einen Ø-Puls ohne Reihe (#834). Dann enthält die Momentaufnahme:

- Ø und Max aus `CardioAnalysis.Of`, bzw. nur den gespeicherten Ø-Puls ohne Reihe.
- Die Kurve über die aktive Zeit: Werte in Pausen fallen weg wie in `CardioAnalysis`, k = ⌈n / 300⌉ Werte werden zum größten. Der Kompressor von `ShareWorkoutHeartRates.Curve` wird dafür in eine gemeinsame Funktion mit Grenze als Parameter gezogen.
- Zielbereich bzw. Phasen mit Grenzen und Zeit und Anteil im Zielbereich aus `CardioAnalysis`.
- Puls je Split.
- Sensorname.

Ohne wirksamen Puls fehlt jeder bpm-Wert, auch der je Split.

Standardwerte:
- REST: Ein fehlendes Feld gilt als aus.
- MCP: `includeHeartRate` wird `bool?` und gilt ohne Angabe als `kind != cardio`. Krafttraining und Tag behalten damit Standard an (#843).
- App: `ShareLinkContents` erhält je Art seinen Standard; Cardio startet mit Puls aus.

### 5. Fehlende Strecke und Eignung

- Eine Einheit ohne Strecke (`TrackRecorded = false`) und ohne Distanz gibt 400 `share_link_invalid`. Die App zeigt den Einstieg nur bei Strecke oder Distanz.
- Ist `TrackRecorded` gesetzt, die Strecke aber nicht im Store:
  - Bis 7 Tage nach dem Ende gibt es 404 `share_link_not_found`, denn das Hochladen folgt meist Sekunden nach dem Sync der Einheit. Die Grenze ist dieselbe wie `StravaExportProcessor.TrackWaitLimit`.
  - Danach entsteht der Link ohne Linie und ohne Höhenprofil; Splits und Bestzeiten bleiben.
- Bestzeiten markiert der Server wie `get_cardio_session` als neu, wenn keine frühere Einheit derselben Sportart schneller war.

### 6. Seite (`SharePageCardio`, Api)

- Kopf:
  - Kicker „Cardio · {Sportart}“, Überschrift wie die Momentaufnahme (`Headline`), darunter Datum und Uhrzeit von Start bis Ende.
  - Befunde: neue Bestzeit, schnellster Kilometer, Anstieg.
- Kennzahlen:
  - Distanz (mit „· GPS“), Aktive Zeit, Tempo Ø (bei `IndoorCycling` und `OutdoorCycling` km/h), Anstieg.
  - Energie mit „≈“ bei Schätzungen, Ø/max. Puls nur mit Puls.
- Karten:
  - „Strecke“: SVG mit Stufen-Polylinien, Marken und Legende, sonst der Hinweis zum verdeckten Bereich.
  - „Splits“: Tabelle mit hervorgehobenem schnellstem vollen Kilometer, Spalte Puls nur mit Puls.
  - „Höhenprofil“ mit „Anstieg N m · Abstieg N m“, „Bestzeiten“, „Puls“, „Notiz“.
- Neue CSS-Klassen kommen in den bestehenden `Style`; der CSP-Hash wird wie bisher aus dem Stil berechnet.
- SVGs mit `role="img"` und `aria-label`, ohne Skript.

Überschrift:
- mit neuer Bestzeit „{Sportart} über {km} km mit neuer Bestzeit über {Distanz}“;
- sonst mit Distanz „{Sportart} über {km} km in {Zeit}“;
- sonst „{Sportart}, {min} min“.

### 7. App

- `ShareLinkKind.cardio` (Label „Cardio“) und `ShareLinkTarget.cardio(sessionId)`. Die Anfrage sendet `cardioSessionId` nur bei Cardio; Training, Tag, Woche und Monat senden wie bisher.
- Das Sheet heißt „Cardio · {Sportart} · {Datum}“. Es bekommt `ShareLinkSheetOptions` mit fester Zeile, Hinweis und Pulsdaten der Einheit, denn nur das Detail kennt Strecke und Pulsreihe:
  - Die feste Zeile nennt wie der Fuß der Seite (`SharePage.CardioParts`), was die Einheit hat: mit Strecke „Strecke“, sonst „Distanz, Tempo“, danach Splits, Höhe, Bestzeiten und Energie, soweit vorhanden (`cardioShareContents`). Nur eine Strecke, die 7 Tage nach dem Ende noch nicht beim Server liegt, kennt die App nicht. Die Liste der Links kennt die Einheit nicht und nennt immer „Distanz, Tempo, Energie“.
  - Der Hinweis zum Verdecken steht nur mit Strecke unter den Inhalten.
  - Cardio hat Notizen und Puls, aber weder Körpergewicht noch Mahlzeiten.
- `shareLinkHeartRateAvailable` prüft für Cardio über `readCardioSession` die Pulsreihe bzw. den Ø-Puls der Einheit (`cardioSessionHasHeartRate`); das Sheet aus dem Detail nutzt die geladene Einheit direkt.
- Das Cardio-Detail bekommt eine `GainerToolbarButton` „Teilen“ neben „Löschen“. `CardioFeature` erhält die `ShareLinkFeature`, `mobile_shell.dart` verdrahtet sie.
- 404 `share_link_not_found` zeigt bei Cardio „Die Einheit oder ihre Strecke ist noch nicht beim Server. Bitte gleich noch einmal versuchen.“

### 8. MCP-Skill

Die Zeile zu `create_share_link` in `fitness-data-principles` nennt `kind: cardio` mit `cardioSessionId` aus `list_cardio_sessions`. Eine Suche nach „share“ und „teilen“ unter `src/Gainer.Api/Mcp` findet keine weitere betroffene Aussage; `GainerMcpGuidance` bleibt.

## Risks / Trade-offs

- [Die Form einer Strecke kann auch ohne Koordinaten erkennbar sein.] → Das ist gewollt (Teilen der Strecke). Start und Ziel bleiben auf 200 m verdeckt; die Datenschutzseite sagt es.
- [Löscht der Nutzer die Einheit, bleibt die Momentaufnahme mit der verdeckten Streckenform bis zum Beenden oder Ablauf des Links öffentlich, wie bei Training und Tag.] → Die Datenschutzseite sagt das im Abschnitt „Standort“; der Link lässt sich jederzeit beenden. Links beim Löschen der Einheit automatisch zu beenden wäre eine eigene fachliche Entscheidung.
- [Ein Rundkurs nahe dem Start verschwindet ganz.] → Die Seite sagt es ausdrücklich, Splits und Distanz bleiben.
- [Schwellen beim Tempo weichen von der App ab.] → Port mit gleicher Reihenfolge der Rechenschritte; Unit-Tests mit festen Werten. Die Stufen sind Anzeige und keine Kennzahl, deshalb gibt es keine gemeinsame Fixture.
- [Momentaufnahme zu groß.] → 500 Punkte, 300 Höhen- und 300 Pulswerte liegen bei etwa 20 KB, weit unter 256 KB; ein Test prüft eine Strecke mit 15.000 Punkten.
- [Die Strecke liegt noch nicht beim Server.] → 404 mit Hinweis zum erneuten Versuch, nach 7 Tagen ohne Linie.

## Migration Plan

- Migration `ShareLinksCardio` fügt die Spalte hinzu und tauscht die Prüfbedingungen. Bestehende Zeilen erfüllen die neuen Bedingungen.
- Rollback: Migration zurück. Cardio-Links müssen dafür vorher gelöscht sein, sonst scheitert `CK_share_links_kind`.
- Keine Sync-Änderung, keine Erhöhung der Protokollversion.
