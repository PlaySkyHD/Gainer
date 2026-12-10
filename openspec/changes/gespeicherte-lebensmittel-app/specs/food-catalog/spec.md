## MODIFIED Requirements

### Requirement: Barcode-Lookup mit manuellem Fallback

Die App SHALL einen Barcode mit der nativen iPhone-Kamera erfassen oder manuell eingeben, zuerst in den eigenen aktiven gespeicherten Lebensmitteln suchen (auch offline) und erst ohne Treffer online über den Backend-Adapter nachschlagen. Der Scanner MUST mindestens EAN-8, EAN-13, UPC-A und UPC-E erkennen. Kamera-Zugriff MUST erst nach einer Nutzeraktion angefordert werden; eine verweigerte Berechtigung DARF die manuelle Eingabe nicht blockieren. Nach einem Treffer MUST der Scanner schließen.

#### Scenario: Bekannten Barcode scannen
- **GIVEN** der Nutzer erlaubt den Kamerazugriff und Open Food Facts kennt den gescannten Barcode
- **WHEN** der Scan abgeschlossen ist
- **THEN** schließt der Scanner und die App zeigt einen normalisierten Produktvorschlag mit Quelle und verfügbaren Nährwerten zur ausdrücklichen Übernahme an

#### Scenario: Kamera wird abgelehnt
- **GIVEN** der Nutzer verweigert den Kamerazugriff
- **WHEN** er ein Produkt hinzufügen möchte
- **THEN** bleiben manuelle Barcodeeingabe, Suche und manueller Lebensmitteleintrag verfügbar

#### Scenario: Unbekannter Barcode
- **GIVEN** weder die gespeicherten Lebensmittel noch Open Food Facts kennen den Barcode
- **WHEN** der Lookup endet
- **THEN** zeigt die App einen Nicht-gefunden-Zustand und bietet „Als eigenes Lebensmittel anlegen“ mit vorausgefülltem Barcode sowie einen manuellen Eintrag an, ohne den Barcode zu erfinden oder extern zu schreiben

#### Scenario: Gespeicherter Barcode
- **GIVEN** der Barcode gehört zum aktiven gespeicherten Lebensmittel „Skyr natur“
- **WHEN** der Nutzer ihn online oder offline scannt
- **THEN** öffnet direkt der Mengenschritt für „Skyr natur“, ohne Aufruf an Open Food Facts

### Requirement: Quelle, Qualität und Lizenzhinweis

Die UI MUST Open Food Facts als Quelle benennen, auf mögliche Unvollständigkeit beziehungsweise Fehler hinweisen und die für verwendete Daten und gegebenenfalls Bilder erforderliche Attribution bereitstellen. Gemerkte Katalog-Lebensmittel MUST ihre Quelle behalten und nach einer Änderung von Name, Marke oder Werten „von dir geändert“ zeigen. Die App SHALL keine Produktbilder übernehmen, solange deren CC-BY-SA-Darstellung und Caching nicht umgesetzt sind.

#### Scenario: Externes Produkt anzeigen

- **GIVEN** ein normalisierter Open-Food-Facts-Treffer wird angezeigt
- **WHEN** der Nutzer dessen Details öffnet
- **THEN** sieht er Quelle, Datenstand und einen Hinweis, Nährwerte bei Bedarf mit der Verpackung abzugleichen

#### Scenario: Gemerktes Produkt bearbeiten
- **GIVEN** der Nutzer hat ein Open-Food-Facts-Produkt gemerkt
- **WHEN** er es in „Lebensmittel bearbeiten“ öffnet
- **THEN** steht über den Feldern „Open Food Facts“ als Quelle, nach einer Änderung der Werte mit „von dir geändert“

### Requirement: Nährwerttabelle per Foto lesen

Der Server SHALL ein Foto einer Nährwerttabelle mit dem OpenAI-Bildmodell lesen und kcal, Eiweiß, Kohlenhydrate und Fett pro 100 g als Vorschlag zurückgeben. Das Modell MUST nur gedruckte Werte mit Textbeleg liefern. Die Umrechnung auf 100 g MUST der Server deterministisch vornehmen. Ein Scan MUST NOT etwas speichern; erst die Bestätigung in der App legt einen Eintrag an, im Formular „Eigenes Lebensmittel“ erst „Sichern“.

#### Scenario: Etikett pro 100 g
- **GIVEN** ein Foto mit „Energie 1580 kJ / 377 kcal, Eiweiß 13,5 g“ pro 100 g
- **WHEN** die App das Foto an `/nutrition/label-scans` sendet
- **THEN** antwortet der Server mit Bezug `Per100Grams`, 377 kcal und 13,5 g Eiweiß pro 100 g, jeweils mit Status `Confirmed`, und `canConfirm` ist wahr

#### Scenario: Nur Portionswerte
- **GIVEN** ein Etikett mit 120 kcal pro Portion zu 30 g
- **WHEN** der Server das Etikett liest
- **THEN** meldet er 400 kcal pro 100 g mit Status `Converted` und Originalwert 120

#### Scenario: Portion ohne Gewicht
- **GIVEN** ein Etikett nur mit Werten pro Portion und ohne Portionsgewicht
- **WHEN** der Server das Etikett liest
- **THEN** sind die Werte pro 100 g leer und `canConfirm` ist falsch

#### Scenario: Etikett im Formular
- **GIVEN** das Formular „Eigenes Lebensmittel“ ist offen
- **WHEN** der Nutzer „Etikett scannen“ wählt und der Server 377 kcal und 13,5 g Eiweiß je 100 g liest
- **THEN** stehen diese Werte in den Feldern, und gespeichert ist noch nichts, bis der Nutzer „Sichern“ tippt
