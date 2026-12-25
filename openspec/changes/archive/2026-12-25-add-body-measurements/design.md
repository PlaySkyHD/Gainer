## Context

Vorbild ist `DailyRecoveryDay` (#1187): feste ID je Konto und Tag, jeder Wert darf fehlen. Vollständiger Auftrag mit Entscheidungen: #1191.

## Decisions

- **Eigene Ressource statt Feldern am Check-in.** Der Check-in verlangt ein Gewicht und bleibt schlank; ältere Apps würden neue Felder leeren.
- **Ein Tag, sieben optionale Spalten** (`numeric(4,1)`), links und rechts getrennt. Frei benennbare Maße hätten keinen gemeinsamen Vertrag für Verlauf und Assistent.
- **Löschen leert den Tag.** Eine leere Zeile bleibt gespeichert und wird nirgends gezeigt. Das spart eine Löschoperation und eine Löschmarke, und ein erneutes Eintragen nutzt dieselbe ID.
- **Teiländerungen in der App.** Das Formular gibt nur bearbeitete Felder weiter; das Repository setzt sie auf den aktuellen Stand. Der Sync-Body bleibt der ganze Tag, damit wartende Änderungen zusammenfallen und erzwingbar sind.
- **Assistent legt unter neuer ID an**, wie beim Wasser. Den lokalen, unbestätigten Tag übernimmt `adoptLocalDay`; zwei Geräte mit derselben festen ID führt der Merge gegen den leeren Tag in Version 0 zusammen.
- **Veränderung** = Differenz zweier gespeicherter Werte mit einer Nachkommastelle, in der App in ganzen Zehnteln gerechnet, also ohne Rundung. Fixture `contracts/fixtures/body-measurements.json` prüft beide Seiten.
- **Nur cm**, wie die Körpergröße. Die Gewichtseinheit lbs sagt nichts über das Maßband.
- **Einwilligung bleibt Fassung 1:** gleicher Zweck, gleicher Speicherort, freiwillige Eingabe; der Text nennt die Maße, die leere Seite den Speicherort.
- **Protokoll:** nächste freie Nummer, Konstante `SyncProtocol.BodyMeasurementsVersion`.

## Risks / Trade-offs

- Ältere Apps erhalten `upgrade_required`, sobald eine Messung gespeichert ist, wie bei jeder neuen Ressource.
- Trägt der Assistent denselben Tag ein, während ein lokaler Tag wartet, gelten bei gleichem Maß die lokalen Werte.
- Ein weiteres Maß braucht später eine neue Protokollversion.

## Migration Plan

Neue Tabelle ohne Datenübernahme.
