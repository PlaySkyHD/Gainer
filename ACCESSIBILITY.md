# Barrierefreiheit

Gainer soll für alle Nutzer bedienbar sein, auch mit VoiceOver, großer Schrift oder eingeschränkter Motorik.

## Unser Anspruch

Wir orientieren uns an den [Apple Human Interface Guidelines zur Barrierefreiheit](https://developer.apple.com/design/human-interface-guidelines/accessibility) und, wo sinnvoll, an den [WCAG 2.2](https://www.w3.org/TR/WCAG22/) auf Stufe AA.

## Unterstützte Umgebungen

- iOS-App (Flutter) auf iPhone mit aktueller iOS-Version
- VoiceOver
- dynamische Schriftgröße (wir testen bis zur doppelten Textgröße)
- Hell- und Dunkelmodus

## Was wir umsetzen

- **VoiceOver:** Bedienelemente haben Beschriftungen und Rollen. Kennzahlen werden als Einheit aus Beschriftung und Wert gelesen („Wdh. 1.234“). Wischgesten und langes Drücken haben gleichwertige VoiceOver-Aktionen, etwa „Archivieren“, „Aktionen“, „Nach oben“ und „Nach unten“.
- **Ansagen:** Erfolg und Fehler beim Speichern werden angesagt, nicht nur angezeigt.
- **Große Schrift:** Zeilen mit Beschriftung, Eingabe und Einheit stapeln sich bei großer Schrift, statt überzulaufen; Zeilen mit Wert zeigen den Wert dann unter dem Titel. Kopfzeilen von Sheets wachsen wie iOS-Navigationsleisten nur begrenzt mit. Widget-Tests prüfen das bei doppelter Textgröße.
- **Datum, Uhrzeit und Dauer:** Statt Drehrädern gibt es eigene Auswahlen (Monatskalender, Stunden- und Minutenraster, Minus/Plus). VoiceOver liest jeden Tag mit Wochentag und Monat („Dienstag, 1. Dezember 2026, heute“), meldet die Auswahl und gesperrte Tage. Der Kalender und die Uhrzeit wachsen mit der Textgröße bis etwa zum 1,35- bzw. 1,6-Fachen; größere Stufen skalieren die Anzeige in die verfügbare Breite.
- **Trefferflächen:** Tippbare Elemente sind mindestens 44 × 44 pt groß.
- **Zahlen:** Werte sind beschriftet und deutsch formatiert, damit sie auch vorgelesen verständlich sind.
- **Haptik und Töne** ergänzen visuelle Rückmeldungen, ersetzen sie aber nicht.

Die verbindlichen Anforderungen stehen in den fachlichen Specs unter [`openspec/specs`](openspec/specs).

## Bekannte Einschränkungen

- Die App gibt es nur für iOS. Android und Web werden nicht unterstützt.
- Diagramme (zum Beispiel Verläufe und Herzfrequenz) sind visuell; VoiceOver liest Zusammenfassungen, nicht jeden Datenpunkt.
- Die Muskelkarte ist eine Grafik. VoiceOver liest eine Beschreibung und bietet jeden markierten Muskel als eigene Aktion an.
- Barcode- und Etiketten-Scan setzen das Ausrichten der Kamera voraus. Lebensmittel lassen sich alternativ per Suche, Diktat oder manuell erfassen.
- Die App ist nur auf Deutsch verfügbar.

## Barrieren melden

Wenn dich etwas an der Nutzung hindert, öffne ein [Issue mit der Vorlage „Barriere melden“](https://github.com/PlaySkyHD/Gainer/issues/new?template=accessibility.yml). Beschreibe den Bildschirm, die verwendete Hilfstechnik (zum Beispiel VoiceOver oder Textgröße) und was passiert ist. Barrieren behandeln wir wie Fehler.
