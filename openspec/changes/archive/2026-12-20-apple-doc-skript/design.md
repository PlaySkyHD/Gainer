# Design

## Context

Apples DocC-JSON (`schemaVersion` mit `metadata`, `abstract`, `primaryContentSections`, `references`) ist am 2026-12-20 belegt: `wkbackgroundmodes.json` liefert HTTP 200 `application/json` mit `metadata.platforms` = watchOS `introducedAt` 3.0 und einem Abschnitt `kind: possibleValues` (`values[].name`, `values[].content`). Datenobjekte wie `appstoreserverapi/jwstransactiondecodedpayload` tragen `kind: properties` mit `items[]` (`name`, `required`, `attributes[]` mit `kind`/`value` oder `values`, `content`). `watchconnectivity/wcsession/transferfile` liefert 404 mit `text/html`; die Elternseite `watchconnectivity/wcsession.json` nennt in `references` die URL `/documentation/watchconnectivity/wcsession/transferfile(_:metadata:)`. Inline-Knoten: `text` als String, `code` als String (`codeVoice`) oder Liste (`codeListing`), `inlineContent` als Liste; Verweise (`type: reference`) tragen nur eine `identifier`, Titel stehen in `references`.

## Goals / Non-Goals

**Goals:**
- Ein Aufruf liefert den Klartext einer Apple-Doku-Seite samt Plattformen, erlaubten Werten und Feldern.
- 404 führt ohne weiteres Snippet zum richtigen Pfad.
- Tests ohne Netz.

**Non-Goals:**
- Kein Cache, keine Bilder, keine Themenlisten (`topicSections`), keine anderen Doku-Quellen.

## Decisions

- **Ein Skript, nur Standardbibliothek** (`urllib`, `json`, `re`, `argparse`), wie die übrigen `scripts/*.py`; keine neue Dependency.
- **Generischer Textleser:** Eine rekursive Funktion liest String, Liste und Knoten; `reference` wird über `references[identifier].title` aufgelöst (sonst der letzte Teil der Kennung). So brechen neue Knotentypen nicht ab, sondern liefern ihren Text. Verworfen: feste Liste bekannter Knotentypen (die Ursache der `TypeError` in #845).
- **Abschnitte:** `content` als Absätze (Überschriften, Hinweise mit Namen, Listen, Code), `possibleValues` und `properties` als Liste `name: Text`, Einträge mit Typ, `(required)` und Attributen (etwa `minimum=0`, `allowedValues=a, b`). Zusätzlich `declarations` (Signatur), `parameters` und `details` (Typ), weil Methoden- und Plist-Seiten ihre Aussagen dort tragen; sonst bräuchte es wieder ein Snippet. REST-Seiten der App Store Connect API: `restEndpoint` als `URL: <Methode> <Pfad>`, `restParameters` und `restResponses` als Einträge (Antworten als `<Status> <Grund> (<Typ>)`), `restBody` mit Typ, MIME-Typ und Parametern. Eine unbekannte Abschnittsart nennt das Skript mit Titel und Art, statt sie still auszulassen; nur `mentions` entfällt.
- **Netz:** Timeout 20 s je Abruf, bis zu 2 Wiederholungen bei Netzfehler (auch abgebrochener Antwort, `http.client.HTTPException`), 429 und 5xx mit Pause 2 s und 4 s; danach Exit 1 mit kurzer Meldung auf stderr. 404 oder eine Antwort, die kein JSON ist, wird nicht wiederholt.
- **404-Weg:** Exit 2; das Skript lädt die Elternseite (Pfad ohne letzten Teil) und gibt jede `references[].url` aus, deren Pfad mit `/documentation/<eltern>/<letzter Teil>` beginnt (ohne Groß-/Kleinschreibung), ohne führendes `/documentation/`. Findet sich nichts, nennt es das. Ist die Elternseite nicht lesbar, bleibt es bei Exit 2 mit diesem Hinweis. Verworfen: Suche über alle Referenzen ohne Filter (zu viele Treffer bei großen Klassen).
- **Pfad:** akzeptiert auch eine volle URL `https://developer.apple.com/documentation/…`, auch prozentkodiert, und ein angehängtes `.json`; der Pfad wird einmal dekodiert und für die URL neu kodiert, der Host ist fest.
- **`--grep`:** Titelzeile bleibt; sonst nur Sätze (Trennung nach `.`, `!`, `?` mit Leerzeichen) und Listeneinträge, auf die der reguläre Ausdruck ohne Groß-/Kleinschreibung passt.
- **Testbarkeit:** `main(argv, fetch=…, sleep=…)` nimmt Abruf und Pause als Parameter; Tests laufen mit gespeicherten, gekürzten JSON-Fixtures unter `tests/skills/fixtures/apple_doc/`.

## Risks / Trade-offs

- Apple kann das JSON-Format ändern → der generische Leser liefert dann weiter Text, unbekannte Abschnitte fehlen höchstens; die Fixtures sind gekürzte echte Antworten vom 2026-12-20.
- Akzeptanzkriterium mit Netz (`wkbackgroundmodes`) ist nur manuell prüfbar; die Tests decken dieselbe Ausgabe offline ab.
