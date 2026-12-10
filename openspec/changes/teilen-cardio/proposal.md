# Proposal

## Why

#824 teilt Krafttraining und Tag, #842 Woche und Monat. Wer draußen läuft oder Rad fährt, möchte eine einzelne Einheit mit Strecke zeigen: Streckenverlauf, Tempo je Kilometer, Höhe und auf Wunsch Puls, ohne dass Empfänger ein Konto brauchen (Issue #844). Seit #823 speichert Gainer Strecke, Splits, Höhe und Bestzeiten auf dem Server; seit #843 kennt das Teilen den Schalter „Puls“.

## What Changes

- Neue Art `kind = cardio` für `POST /api/v1/share-links` mit `cardioSessionId`:
  - nur eigene Einheiten mit Strecke oder Distanz;
  - Migration `ShareLinksCardio`: Spalte `CardioSessionId` und angepasste Prüfbedingungen;
  - REST-Liste und Kontoexport liefern `cardioSessionId`.
- Momentaufnahme `schemaVersion: 1` mit neuem optionalem Objekt `cardio`:
  - Kopfwerte (Sportart, Start, aktive Zeit, Distanz, Tempo Ø bzw. km/h auf dem Rad, Anstieg und Abstieg, Energie mit Herkunft), Splits, Höhenprofil mit höchstens 300 Punkten und Bestzeiten mit „Neue Bestzeit“;
  - Strecke ohne Koordinaten: Punkte mit weniger als 200 m Luftlinie zu Start oder Ziel fallen weg, der Rest wird mit Ramer-Douglas-Peucker auf höchstens 500 Punkte vereinfacht und als Meter relativ zur Bounding Box gespeichert, je Punkt eine Tempostufe;
  - Kilometermarken nur außerhalb der verdeckten Bereiche;
  - mit Schalter „Puls“ und Pulsdaten: Ø- und Max-Puls, Pulskurve mit höchstens 300 Punkten, Zielbereich bzw. Phasen und die Zeit im Zielbereich, Puls je Split. Ohne Schalter steht kein bpm-Wert in der Momentaufnahme.
- Seite `/s/<token>` für Cardio:
  - Streckenlinie als SVG ohne Kartenhintergrund, nach Tempo gefärbt wie in der App, mit Legende und Kilometermarken;
  - Splits-Tabelle, Höhenprofil, Bestzeiten, Pulskarte, Notiz.
  - Kein Kartendienst: Weder beim Erstellen noch beim Aufruf ruft der Server einen fremden Host; CSP und Header bleiben die aus #824.
- Schalter „Puls“ für Cardio mit Standard aus, in App-Sheet und MCP. Krafttraining und Tag behalten Standard an.
- App: Taste „Teilen“ in der Werkzeugleiste des Cardio-Details (#824, Ansicht 12), nur für Einheiten mit Strecke oder Distanz. Das Teilen-Sheet zeigt Art „Cardio“, die festen Inhalte, den Hinweis zum Verdecken sowie die Schalter „Puls“ (nur mit Pulsdaten, Standard aus) und „Notizen“. „Geteilte Links“ nennt die Art „Cardio“.
- MCP:
  - `create_share_link` nimmt `kind: cardio` und `cardioSessionId`. `includeHeartRate` ist jetzt optional: Standard an für Training und Tag, aus für Cardio.
  - Die Zusammenfassung vor der Bestätigung nennt bei einer Einheit mit Strecke „Start und Ziel sind auf 200 m verdeckt“.
  - `list_share_links` liefert `cardioSessionId`.
- Datenschutzerklärung: „Geteilte Seiten“ beschreibt die geteilte Cardio-Einheit; „Standort“ nennt die verdeckte Strecke der geteilten Seite, die auch nach dem Löschen der Einheit bis zum Beenden oder Ablauf des Links bleibt.

Non-Goals:
- Kartenbild oder Kartenkacheln jeder Art (Apple Maps Web Snapshots, MapKit JS, andere Anbieter) und eine interaktive Karte.
- Verdecken mit wählbarem Radius und Teilen ohne Strecke und ohne Distanz.
- Pulszonen 1–5: Sie sind eine Geräte-Einstellung ohne Sync (Ausnahme 4 der MCP-Parität). Die Seite zeigt den gespeicherten Zielbereich bzw. die Phasen der Einheit.

Security:
- Die Seite bleibt öffentlich mit Rate Limit je IP und `noindex`.
- Die Momentaufnahme enthält keine geografischen Koordinaten, nur Meter relativ zur Bounding Box der verdeckten Strecke. Start und Ziel fehlen auf 200 m.
- Ein Link entsteht nur für eigene Einheiten; die Einheit kommt aus dem Nutzer der Sitzung.
- Puls nur mit Schalter.

Keine Breaking Changes:
- Neue optionale Felder in Vertrag und Momentaufnahme.
- Der MCP-Parameter `includeHeartRate` bleibt mit demselben Standard für Training und Tag.
- Kein Sync-Feld, keine Erhöhung der Sync-Protokollversion.

Phase: private Kernjourney „Teilen“ (Erweiterung von #824).

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `sharing`: Art Cardio mit Ansicht, Verdecken, Inhalten und App-Einstieg; Schalter „Puls“ mit Standard aus für Cardio.
- `ai-connector`: `create_share_link` mit `kind: cardio`; Standard von `includeHeartRate` je Art.
- `ios-app`: Datenschutzseite nennt die geteilte Cardio-Einheit.

## Impact

- Core:
  - `ShareLink.cs`: `ShareLinkKind.Cardio`, `CardioSessionId`, Prüfung.
  - `ShareSnapshot.cs`: neue Records.
  - Neu: `ShareCardioSnapshots.cs` (Kopf, Splits, Höhe, Bestzeiten, Puls) und `ShareCardioRoute.cs` (Verdecken, Vereinfachen, Tempo, Marken).
  - `GpsTrackThinning`: Überladung mit eigenen Segmentanfängen.
- Infrastructure: `AppDbContext`, Migration `ShareLinksCardio`, `ShareLinkStore`, `AccountDataExportQuery`.
- Api: `ShareSnapshotBuilder`, neu `ShareCardioSource.cs`, `SharePage` und neu `SharePageCardio.cs`, `ShareLinksController`, `AccountExportController`, `GainerShareTools`, Skill `fitness-data-principles`.
- Contracts: `ShareLinkContracts.cs`, `contracts/openapi/Gainer.Api.json`.
- App: `share_link.dart`, `share_link_api_models.dart`, `share_link_heart_rate.dart`, `share_link_sheet.dart`, `cardio_detail_screen.dart`, `CardioFeature`, `mobile_shell.dart`. „Geteilte Links“ (`share_links_screen.dart`) zeigt die Art über `ShareLinkKind.label` ohne eigene Änderung.
- Edge: `deploy/Caddyfile` (Datenschutz) und die Prüfung der Sätze in `.github/workflows/ci.yml`.
- Community-Dateien: `SECURITY.md` (neuer öffentlicher Datenfluss der verdeckten Strecke), `ACCESSIBILITY.md` (Streckenlinie, Höhenprofil, Puls), `README.md` (Funktionsliste).
