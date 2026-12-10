## MODIFIED Requirements

### Requirement: Gegliederte Startseite

Die Startseite des Sheets SHALL von der Suche ausgehen: oben die Mahlzeit-Auswahl, darunter das Suchfeld „Lebensmittel oder Marke“ mit Barcode-Knopf, dann gleich breite Schnellaktionen „Barcode“, „KI-Schätzung“, „Etikett scannen“ und „Manuell“. Danach folgt „Zuletzt verwendet“ (Speisen in 600), dann ruhige Zeilen „Gespeicherte Lebensmittel“ mit Anzahl, „Gespeicherte Gerichte“ und „Salz“, zuletzt „Mehrere hinzufügen“. Eine Unterseite SHALL oben beginnen, auch nach Scrollen der Startseite.

#### Scenario: Reihenfolge
- **GIVEN** das Sheet „Hinzufügen“ ist offen und es gibt zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** steht das Suchfeld über den Schnellaktionen, „Zuletzt verwendet“ folgt direkt darauf, „Salz“ steht nach den Zuletzt-Einträgen, und der Schalter „Mehrere hinzufügen“ steht zuletzt

#### Scenario: Ausblenden unter dem Kopf
- **GIVEN** die Startseite ist länger als das Sheet
- **WHEN** der Nutzer nach unten scrollt
- **THEN** blendet der Inhalt, der unter Kopf und Mahlzeit-Auswahl gleitet, am oberen Rand aus

#### Scenario: Inhalte vor Aktionen
- **GIVEN** es gibt mehr als fünf zuletzt verwendete Lebensmittel
- **WHEN** der Nutzer die Startseite ansieht
- **THEN** ist „Zuletzt verwendet“ eine Überschrift, die Namen der Lebensmittel stehen in 600 und „Alle anzeigen ›“ in 500 mit Chevron

#### Scenario: Gespeicherte Lebensmittel vor Gerichten
- **GIVEN** der Nutzer hat drei aktive und ein archiviertes gespeichertes Lebensmittel
- **WHEN** er die Startseite des Hinzufügen-Sheets ansieht
- **THEN** steht die Zeile „Gespeicherte Lebensmittel“ mit der Anzahl 3 direkt vor „Gespeicherte Gerichte“

### Requirement: Übernehmen schließt und setzt zurück

Ein Treffer aus Suche, Barcode, „Zuletzt verwendet“ oder „Gespeicherte Lebensmittel“ SHALL den Mengenschritt öffnen; erst dort speichert „Hinzufügen“. Nach erfolgreichem Speichern eines Treffers, eines manuellen Eintrags, von Salz oder über „+“ SHALL das Sheet schließen, außer „Mehrere hinzufügen“ ist an. Schlägt das Speichern fehl, MUST das Sheet offen bleiben und den Fehler zeigen. Jedes Öffnen SHALL auf der Startseite mit leerer Suche, ohne alte Treffer und mit Quelle „Alle“ beginnen.

#### Scenario: Treffer übernehmen
- **GIVEN** die Suche zeigt „Hafer Flocken“
- **WHEN** der Nutzer den Treffer antippt und im Mengenschritt „Hinzufügen“ tippt
- **THEN** ist der Eintrag mit 100 g in der Mahlzeit gespeichert und das Sheet geschlossen

#### Scenario: Nächstes Öffnen
- **GIVEN** der Nutzer hat zuvor „Haferflocken“ gesucht und übernommen
- **WHEN** er das Sheet erneut öffnet und ins Suchfeld tippt
- **THEN** ist das Suchfeld leer und es stehen keine Treffer da

#### Scenario: Zeile aus Zuletzt verwendet antippen
- **GIVEN** die Startseite zeigt „Banane · 120 g · 112 kcal“ unter „Zuletzt verwendet“
- **WHEN** der Nutzer auf die Zeile selbst tippt
- **THEN** öffnet der Mengenschritt mit 120 g, und es ist noch nichts gespeichert

### Requirement: Online-Wege nur mit Anbindung

Ohne Online-Anbindung MUST das Hinzufügen-Sheet die Schnellaktionen „KI-Schätzung“ und „Etikett scannen“ gesperrt zeigen, damit kein Foto erst danach scheitert. Eine Zeile unter den Schnellaktionen SHALL nennen, welche Wege fehlen („KI-Schätzung und Etikett scannen: Nur mit Verbindung.“). Suche, gespeicherte Lebensmittel und der Barcode-Scan bleiben verfügbar; der Scan findet dann nur gespeicherte Lebensmittel.

#### Scenario: Ohne Anbindung
- **GIVEN** der Nutzer ist ohne Online-Anbindung angemeldet
- **WHEN** er das Hinzufügen-Sheet für eine Mahlzeit öffnet
- **THEN** sind „KI-Schätzung“ und „Etikett scannen“ blass und nicht tippbar, darunter steht „KI-Schätzung und Etikett scannen: Nur mit Verbindung.“, und Suchfeld, Barcode-Knopf und Kachel „Barcode“ bleiben verfügbar

### Requirement: Barcode direkt scannen

Die Kachel „Barcode“ und der Barcode-Knopf im Suchfeld der Startseite SHALL sofort die Kamera öffnen, auch ohne Online-Anbindung; während einer Online-Aktion MUST beide gesperrt sein. Ein Treffer führt direkt in den Mengenschritt. Ohne Treffer zeigt die Seite „Produkt nicht gefunden“ bzw. ohne Verbindung „Offline nicht gefunden“ mit dem Barcode, der Hauptaktion „Als eigenes Lebensmittel anlegen“, „Erneut scannen“ und „Manuell erfassen“. Abbrechen führt zur Startseite.

#### Scenario: Produkt nicht gefunden
- **GIVEN** der gescannte Barcode ist unbekannt
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Produkt nicht gefunden“ mit dem Barcode und bietet „Als eigenes Lebensmittel anlegen“, „Erneut scannen“ und „Manuell erfassen“ an

#### Scenario: Barcode-Knopf im Suchfeld
- **GIVEN** die Startseite des Hinzufügen-Sheets mit Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf rechts im Suchfeld tippt
- **THEN** öffnet sich sofort die Kamera wie bei der Kachel „Barcode“

#### Scenario: Barcode-Knopf ohne Verbindung
- **GIVEN** die Startseite des Hinzufügen-Sheets ohne Online-Anbindung
- **WHEN** der Nutzer den Barcode-Knopf im Suchfeld tippt
- **THEN** öffnet sich die Kamera wie bei der Kachel „Barcode“, und VoiceOver nennt den Knopf „Barcode scannen“

#### Scenario: Offline nicht gefunden
- **GIVEN** der Nutzer ist offline und hat kein gespeichertes Lebensmittel mit dem gescannten Barcode
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Offline nicht gefunden“ mit denselben Aktionen, ohne einen Aufruf an Open Food Facts

#### Scenario: Verbindung während der Sitzung verloren
- **GIVEN** die App wurde online gestartet, die Verbindung ist inzwischen weg, und kein gespeichertes Lebensmittel trägt den gescannten Barcode
- **WHEN** der Scan endet
- **THEN** zeigt die Seite „Offline nicht gefunden“ mit „Als eigenes Lebensmittel anlegen“ statt eines Fehlers

### Requirement: Fertig nur ohne eigene Hauptaktion

Im Modus „Mehrere hinzufügen“ SHALL „Fertig“ als Signal-Kopftaste im Kopf der Seiten ohne eigene Hauptaktion stehen (Startseite, Zuletzt verwendet, Suche, Gespeicherte Lebensmittel, Gespeicherte Gerichte). Seiten mit eigener gefüllter Hauptaktion (Menge, Manuell, Salz, Etikett, Schätzen, Barcode) MUST kein „Fertig“ zeigen.

#### Scenario: Manuell ohne Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“ auf der Startseite offen
- **WHEN** der Nutzer „Manuell“ öffnet
- **THEN** zeigt der Kopf kein „Fertig“, und „Hinzufügen“ ist die einzige gefüllte Aktion

#### Scenario: Zurück zur Startseite
- **GIVEN** das Sheet zeigt im Modus „Mehrere hinzufügen“ die Seite „Manuell“
- **WHEN** der Nutzer „Zurück“ tippt
- **THEN** steht „Fertig“ wieder im Kopf und schließt bei einem Tipp das Sheet

#### Scenario: Gespeicherte Lebensmittel mit Fertig
- **GIVEN** das Sheet ist im Modus „Mehrere hinzufügen“
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** stehen im Kopf „+“ für ein neues Lebensmittel und „Fertig“

### Requirement: Direkte Aktionen bei Gerichten und Vorlagen

Gespeicherte Gerichte SHALL im Hinzufügen-Sheet je eine tonale Werkzeugtaste „+“ (44 × 44 pt) zeigen, die das Gericht in Standardportion zur gewählten Mahlzeit hinzufügt; ein Tipp öffnet die Portion, langes Drücken „Bearbeiten“. Darunter steht „Neues Gericht anlegen“. Die „Bibliothek“ SHALL „Heute als Vorlage speichern“ (sonst mit Datum) anbieten, ohne Einträge deaktiviert mit Grund. Verweise auf das Menü „…“ MUST entfallen; es ist ein Pull-down am Knopf.

#### Scenario: Gericht bearbeiten
- **GIVEN** das gespeicherte Gericht „Overnight Oats“
- **WHEN** der Nutzer im Hinzufügen-Sheet „Gespeicherte Gerichte“ öffnet, lange auf „Overnight Oats“ drückt und „Bearbeiten“ wählt
- **THEN** öffnet der Editor des Gerichts, ohne Umweg über das Menü „…“, und der Tag bleibt unverändert

#### Scenario: Gericht mit Plus hinzufügen
- **GIVEN** das Hinzufügen-Sheet für das Frühstück zeigt „Gespeicherte Gerichte“ mit „Overnight Oats“ (Portion 1×)
- **WHEN** der Nutzer auf „+“ neben „Overnight Oats“ tippt
- **THEN** stehen seine Bestandteile in Standardportion im Frühstück, das Sheet schließt, und die Bestätigung bietet „Rückgängig“ an; VoiceOver nennt die Taste „Overnight Oats, 1 Portion, zum Frühstück hinzufügen“

## ADDED Requirements

### Requirement: Bibliothek

Die Planungsseite SHALL „Bibliothek“ heißen und über den Menüpunkt „Bibliothek“ öffnen. Sie MUST zuerst den Abschnitt „Lebensmittel“ mit „Neues Lebensmittel anlegen“, „Gespeicherte Lebensmittel“ und „Archiviert“ zeigen, danach Gerichte, Tagesvorlagen und Ziele. „Gespeicherte Lebensmittel“ öffnet die Liste; ein Tipp auf eine Zeile öffnet dort „Lebensmittel bearbeiten“. „Archiviert“ listet archivierte; Wiederherstellen geht per Wischen oder Kontext-Sheet, ohne Inline-Textknöpfe.

#### Scenario: Abschnitte der Bibliothek
- **GIVEN** der Nutzer öffnet im Menü der Ernährung „Bibliothek“
- **WHEN** die Seite erscheint
- **THEN** heißt sie „Bibliothek“, und der erste Abschnitt „Lebensmittel“ steht vor „Gerichte“, „Tagesvorlagen“ und „Ziele“

#### Scenario: Aus dem Archiv wiederherstellen
- **GIVEN** „Skyr natur“ ist archiviert
- **WHEN** der Nutzer unter „Archiviert“ nach links wischt und „Wiederherstellen“ wählt
- **THEN** ist „Skyr natur“ wieder aktiv und steht in „Gespeicherte Lebensmittel“

#### Scenario: Wiederherstellen mit vergebenem Barcode
- **GIVEN** der Barcode des archivierten Lebensmittels gehört inzwischen einem aktiven
- **WHEN** der Nutzer es wiederherstellt
- **THEN** bleibt es archiviert, und die Meldung nennt das andere Lebensmittel

### Requirement: Gespeicherte Lebensmittel auswählen

Die Seite „Gespeicherte Lebensmittel“ SHALL ohne Suche je nicht leerer Kategorie einen Abschnitt in Vertragsreihenfolge zeigen, innen alphabetisch; jede Zeile zeigt Name (bei eigenen „Eigenes“), „Marke · Standardmenge · kcal“ und „+“ (44 × 44 pt). „In Gespeichert suchen“ MUST lokal und tippfehlertolerant über Name und Marke suchen, auch offline, und zeigt eine flache Liste. „+“ SHALL wie „+“ in „Zuletzt verwendet“ eintragen; ein Tipp auf die Zeile öffnet den Mengenschritt.

#### Scenario: Gruppiert nach Kategorie
- **GIVEN** gespeichert sind „Skyr natur“ (Milchprodukte & Eier), „Apfel“ und „Banane“ (Obst & Gemüse)
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** steht der Abschnitt „Obst & Gemüse“ mit „Apfel“ vor „Banane“ über „Milchprodukte & Eier“

#### Scenario: Plus mit Rückgängig
- **GIVEN** „Skyr natur“ hat die Standardmenge 150 g, und das Sheet gilt den Snacks
- **WHEN** der Nutzer auf „+“ neben „Skyr natur“ tippt
- **THEN** steht ein Eintrag mit 150 g in den Snacks, und oben steht „Skyr natur · 150 g zu den Snacks hinzugefügt.“ mit „Rückgängig“

#### Scenario: Tippfehler offline
- **GIVEN** der Nutzer ist offline, und „Skyr natur“ ist gespeichert
- **WHEN** er „skir“ in „In Gespeichert suchen“ eingibt
- **THEN** zeigt die flache Liste „Skyr natur“

#### Scenario: Noch nichts gespeichert
- **GIVEN** der Nutzer hat kein aktives gespeichertes Lebensmittel
- **WHEN** er „Gespeicherte Lebensmittel“ öffnet
- **THEN** steht dort „Noch nichts gespeichert“ mit Hinweis und „Eigenes Lebensmittel anlegen“

#### Scenario: Keine Treffer
- **GIVEN** kein gespeichertes Lebensmittel passt zu „Quark“
- **WHEN** der Nutzer „Quark“ sucht
- **THEN** steht dort „Keine Treffer in deinen gespeicherten Lebensmitteln“ mit „In allen Lebensmitteln suchen“, das die Suche mit „Quark“ öffnet, und „Eigenes Lebensmittel anlegen“

### Requirement: Gespeicherte Lebensmittel entfernen und pflegen

Wischen nach links SHALL „Entfernen“ zeigen und vor dem Archivieren „„<Name>“ aus Gespeichert entfernen?“ mit „Einträge und Gerichte bleiben unverändert.“, „Entfernen“ (rot) und „Abbrechen“ fragen. Langes Drücken MUST ein Kontext-Sheet mit dem Namen als Titel, „Bearbeiten“, „Kategorie ändern“ und „Entfernen“ (rot) öffnen. Beides MUST als benannte VoiceOver-Aktion erreichbar sein. Vorhandene Einträge und Gericht-Bestandteile MUST unverändert bleiben.

#### Scenario: Entfernen bestätigen
- **GIVEN** „Skyr natur“ ist gespeichert und steht in zwei Einträgen
- **WHEN** der Nutzer nach links wischt und „Entfernen“ bestätigt
- **THEN** ist „Skyr natur“ archiviert, nicht mehr in der Liste, und beide Einträge sind unverändert

#### Scenario: Entfernen abbrechen
- **GIVEN** die Rückfrage „„Skyr natur“ aus Gespeichert entfernen?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** bleibt „Skyr natur“ aktiv in der Liste

#### Scenario: Kategorie ändern
- **GIVEN** „Proteinriegel“ steht unter „Sonstiges“
- **WHEN** der Nutzer lange drückt, „Kategorie ändern“ und „Snacks & Süßes“ wählt
- **THEN** steht „Proteinriegel“ im Abschnitt „Snacks & Süßes“

### Requirement: Lesezeichen im Mengenschritt

Der Mengenschritt SHALL für Treffer aus BLS, Open Food Facts, „Zuletzt verwendet“ und gespeicherte ein Lesezeichen (44 × 44 pt) im Kopf zeigen, gefüllt bei passendem aktiven gespeicherten Lebensmittel. Setzen MUST es mit angezeigten Werten, Herkunft, BLS-Code bzw. Barcode und zugeordneter Kategorie anlegen und „In „Gespeichert“ unter <Kategorie>“ mit „Ändern“ bestätigen; erneutes Tippen archiviert („Nicht mehr gespeichert“, „Rückgängig“). Ungültige Katalogwerte öffnen das Formular mit Fehlern.

#### Scenario: BLS-Treffer merken
- **GIVEN** der Mengenschritt zeigt den BLS-Treffer „Apfel, roh“ mit Code `F110100`
- **WHEN** der Nutzer das Lesezeichen tippt
- **THEN** ist „Apfel, roh“ mit Herkunft BLS, Code `F110100` und Kategorie „Obst & Gemüse“ gespeichert, das Lesezeichen ist gefüllt, und oben steht „In „Gespeichert“ unter Obst & Gemüse“ mit „Ändern“

#### Scenario: Kategorie über Ändern
- **GIVEN** die Bestätigung „In „Gespeichert“ unter Sonstiges“ ist sichtbar
- **WHEN** der Nutzer „Ändern“ tippt und „Snacks & Süßes“ wählt
- **THEN** steht das Lebensmittel unter „Snacks & Süßes“

#### Scenario: Lesezeichen entfernen
- **GIVEN** das Lesezeichen ist gefüllt
- **WHEN** der Nutzer es erneut tippt
- **THEN** ist das Lebensmittel archiviert, ohne Dialog, und oben steht „Nicht mehr gespeichert“ mit „Rückgängig“

#### Scenario: Unplausible Katalogwerte
- **GIVEN** ein Open-Food-Facts-Treffer hat 1.200 kcal je 100 g
- **WHEN** der Nutzer das Lesezeichen tippt
- **THEN** öffnet das Formular mit diesen Werten und dem Fehler am Feld kcal, und ohne „Sichern“ entsteht nichts

#### Scenario: Zustand für VoiceOver
- **GIVEN** der Mengenschritt zeigt ein nicht gespeichertes Lebensmittel
- **WHEN** VoiceOver das Lesezeichen erreicht
- **THEN** liest es „Merken“, nach dem Setzen „Nicht mehr merken“

#### Scenario: Gemerkt aus Zuletzt verwendet
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist gemerkt und wurde gestern eingetragen
- **WHEN** der Nutzer „Apfel, roh“ unter „Zuletzt verwendet“ antippt
- **THEN** ist das Lesezeichen gefüllt, und erneutes Tippen archiviert das gemerkte Lebensmittel, statt es ein zweites Mal zu speichern

#### Scenario: Kein Treffer nur über den Namen
- **GIVEN** ein eigenes Lebensmittel „Haferflocken“ ohne Barcode ist gespeichert
- **WHEN** der Nutzer den BLS-Treffer „Haferflocken“ mit Code öffnet
- **THEN** ist das Lesezeichen leer

#### Scenario: Bearbeiten für VoiceOver
- **GIVEN** der Mengenschritt zeigt ein gespeichertes Lebensmittel
- **WHEN** der Nutzer am Lesezeichen die VoiceOver-Aktion „Bearbeiten“ wählt
- **THEN** öffnet „Lebensmittel bearbeiten“, und nach „Sichern“ zeigt der Mengenschritt die neuen Werte
- **AND** eingegebene Menge, Einheit und Uhrzeit bleiben; entfällt das Stückgewicht, steht eine Stückmenge in Gramm

### Requirement: Quelle eines gespeicherten Lebensmittels

Ein Eintrag aus einem gespeicherten Lebensmittel SHALL im Mengenschritt die Quellenzeile „Gespeichert · <Quelle>“ zeigen, bei eigenen „Eigenes Lebensmittel“, bei geänderten Katalogwerten mit „von dir geändert“. Der Eintrag entsteht als Snapshot; späteres Bearbeiten oder Entfernen MUST nur künftige Einträge betreffen.

#### Scenario: Geändertes Open-Food-Facts-Lebensmittel
- **GIVEN** der Nutzer hat bei „Skyr“ aus Open Food Facts die kcal geändert
- **WHEN** er es aus „Gespeicherte Lebensmittel“ antippt
- **THEN** zeigt der Mengenschritt „Gespeichert · Open Food Facts (von dir geändert)“

#### Scenario: Bearbeiten wirkt nur künftig
- **GIVEN** ein Eintrag „Skyr natur“ mit 63 kcal je 100 g
- **WHEN** der Nutzer das gespeicherte Lebensmittel auf 65 kcal je 100 g ändert
- **THEN** behält der Eintrag 63 kcal je 100 g, und ein neuer Eintrag hat 65 kcal je 100 g

### Requirement: BLS-Kategoriezuordnung

Beim Merken eines BLS-Lebensmittels SHALL die App die Kategorie über das Präfix des BLS-Codes wählen: F, G, K7, H6 → „Obst & Gemüse“; B, C, E4–E9, K1–K5 → „Brot, Getreide & Beilagen“; M, E1 → „Milchprodukte & Eier“; T, U, V, W → „Fleisch & Fisch“; H außer H6 → „Hülsenfrüchte, Nüsse & Tofu“; D, S → „Snacks & Süßes“; N, P → „Getränke“; alle übrigen → „Sonstiges“. Open Food Facts, eigene und ohne Code gemerkte Lebensmittel MUST mit „Sonstiges“ beginnen.

#### Scenario: Getreide statt Ei
- **GIVEN** BLS-Codes `E410000` und `E110000`
- **WHEN** die App sie zuordnet
- **THEN** ist `E410000` „Brot, Getreide & Beilagen“ und `E110000` „Milchprodukte & Eier“

#### Scenario: Ohne Code
- **GIVEN** ein BLS-Eintrag aus „Zuletzt verwendet“ ohne Code
- **WHEN** der Nutzer ihn merkt
- **THEN** beginnt die Kategorie mit „Sonstiges“

### Requirement: Eigenes Lebensmittel anlegen

Das Formular „Eigenes Lebensmittel“ bzw. „Lebensmittel bearbeiten“ SHALL „Abbrechen“ (Rückfrage nur bei Änderungen) und „Sichern“ zeigen sowie Name, Marke, Kategorie, „Nährwerte je 100 g“ mit „Etikett scannen“, „Portionen“ und „Barcodes“ mit „Barcode scannen“. „Sichern“ MUST erst bei gültigen Werten aktiv sein; Fehler stehen am Feld und nennen die Grenze. Fehlende Makros bleiben fehlend. Nach „Sichern“ folgt im Hinzufügen-Ablauf der Mengenschritt, in der Bibliothek die Liste.

#### Scenario: Pflichtfelder
- **GIVEN** das Formular ohne Name oder ohne kcal
- **WHEN** der Nutzer es ansieht
- **THEN** ist „Sichern“ deaktiviert

#### Scenario: Grenze am Feld
- **GIVEN** der Nutzer gibt 1.200 kcal je 100 g ein und verlässt das Feld
- **WHEN** das Feld den Fokus verliert
- **THEN** steht darunter „Höchstens 950 kcal je 100 g.“

#### Scenario: Doppelter Barcode
- **GIVEN** der Barcode 4012345678901 gehört schon zu „Skyr natur“
- **WHEN** der Nutzer ein anderes Lebensmittel mit diesem Barcode sichert
- **THEN** steht am Feld „Dieser Barcode gehört schon zu „Skyr natur““ mit „Anzeigen“

#### Scenario: Höchstzahl erreicht
- **GIVEN** der Nutzer hat 1.000 aktive gespeicherte Lebensmittel
- **WHEN** er ein neues sichert
- **THEN** steht am Formular „Du hast die Höchstzahl von 1.000 gespeicherten Lebensmitteln erreicht. Entferne eines, um ein neues anzulegen.“

#### Scenario: Offline
- **GIVEN** der Nutzer ist offline
- **WHEN** er das Formular öffnet
- **THEN** ist nur „Etikett scannen“ deaktiviert mit „Etikett scannen braucht eine Verbindung.“, und „Sichern“ speichert lokal

#### Scenario: Barcode scannen
- **GIVEN** das Formular ist offen, auch offline
- **WHEN** der Nutzer „Barcode scannen“ tippt und einen Barcode scannt
- **THEN** steht er im ersten leeren Barcode-Feld, sonst in einem neuen, und ein schon eingetragener Barcode kommt nicht doppelt dazu

#### Scenario: Unbekannter Barcode bis zum Eintrag
- **GIVEN** der Scan von 4012345678901 hat nichts gefunden
- **WHEN** der Nutzer „Als eigenes Lebensmittel anlegen“ wählt, Name und kcal eingibt und „Sichern“ tippt
- **THEN** öffnet der Mengenschritt, der Eintrag trägt Quelle „Eigenes Lebensmittel“ und den Barcode, und ein erneuter Scan findet das Lebensmittel

### Requirement: Gespeicherte Treffer in der Suche

Der Filter „Alle“ SHALL zuerst die Gruppe „Gespeichert“ mit bis zu 5 lokalen Treffern zeigen, auch offline, danach Katalog- und Online-Treffer. Katalog-Treffer mit gleichem BLS-Code bzw. Barcode wie ein dort angezeigter gespeicherter Treffer MUST nur in „Gespeichert“ erscheinen. In „Lebensmittel“ und „Marken“ SHALL ein gespeicherter Treffer ein gefülltes Lesezeichen tragen.

#### Scenario: Gespeichert zuerst
- **GIVEN** „Skyr natur“ ist gespeichert, und der BLS-Katalog kennt „Skyr“
- **WHEN** der Nutzer „skyr“ sucht
- **THEN** steht unter „Alle“ zuerst die Gruppe „Gespeichert“ mit „Skyr natur“, danach die Katalog-Treffer

#### Scenario: Keine Dublette
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist mit seinem Code gespeichert
- **WHEN** der Nutzer „apfel“ unter „Alle“ sucht
- **THEN** steht „Apfel, roh“ nur in „Gespeichert“

#### Scenario: Umbenanntes Lesezeichen
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist mit seinem Code als „Pink Lady“ gespeichert
- **WHEN** der Nutzer „apfel“ unter „Alle“ sucht
- **THEN** steht „Apfel, roh“ bei den Katalog-Treffern und trägt ein gefülltes Lesezeichen

#### Scenario: Markierung unter Lebensmittel
- **GIVEN** der BLS-Treffer „Apfel, roh“ ist gespeichert
- **WHEN** der Nutzer „apfel“ unter „Lebensmittel“ sucht
- **THEN** trägt die Zeile „Apfel, roh“ ein gefülltes Lesezeichen

### Requirement: Bedienhilfen gespeicherter Lebensmittel

Liste, Mengenschritt und Formular gespeicherter Lebensmittel MUST bei Textgröße 1,3, 1,5 und 2,0 ohne abgeschnittene Kerninformation bleiben; „+“ und Lesezeichen bleiben erreichbar, Ziele sind mindestens 44 × 44 pt, und Zahlenfelder nutzen die Dezimaltastatur mit Komma, ohne dass die Tastatur das aktive Feld verdeckt. Das Lesezeichen eines gespeicherten bietet VoiceOver zusätzlich „Bearbeiten“.

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 2,0
- **WHEN** der Nutzer „Gespeicherte Lebensmittel“ öffnet
- **THEN** sind Name und Standardmenge jeder Zeile vollständig lesbar, und „+“ bleibt tippbar
