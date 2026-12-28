# Design

Produktentscheidungen und Oberfläche sind in #1217 bestätigt (28.12.2026).

## Entscheidungen

- **Gemeinsame Basisklasse:** `HealthAutoImportSync` enthält Vordergrundphasen, Schalter und Laufsteuerung aus `HealthWeightSync`. `HealthWeightSync` behält seine Schnittstelle, `HealthWaistSync` kommt dazu. Verworfen: eine Kopie (doppelte Nebenläufigkeitslogik) und der Weg von `HealthBodyCompositionSync` (nur vorhandene Tage, kein Schalter, kein Schutz vor dem Pull).
- **Bündel:** `HealthMeasurementImports` hält Gewicht und Taille zusammen und verteilt Pull, Laden und Ende. So wächst kein Konstruktor über die Parametergrenze (S107).
- **Eine Warteschlange:** Übernahme und Formular nutzen dieselbe Instanz von `BodyMeasurementRepository`. `FixedDayRepository.update` nimmt dafür `localMetadataWrites` und `mutationGuard` an; das Ledger steht im selben Commit wie die Messung.
- **Ledger:** Sync-Metadaten je Konto, Schlüssel `health-waist-import-ledger-v1`, je Tag die UUIDs aller fremden Messungen sowie der übernommene Wert und sein Messzeitpunkt. Eine UUID gilt über alle Tage als bekannt, weil dieselbe Messung nach einem Zeitzonenwechsel auf den Nachbartag fallen kann. Eine übernommene Taille weicht einer neuen Messung mit gleichem oder späterem Messzeitpunkt (gleich etwa nach einer Korrektur in der Quelle). Stehen mehrere mit demselben jüngsten Zeitpunkt nebeneinander, zählt die noch unbekannte, unabhängig von der Lieferreihenfolge; sind mehrere unbekannt und keine davon gespeichert, die mit der größten Kennung. Eine ältere, die erst danach in Apple Health ankommt, ersetzt nichts. `MutationDraft` erlaubte bisher nur Schlüssel mit `health-ledger:`; der neue Schlüssel ist dort einzeln zugelassen.

| Gespeicherte Taille | Entscheidung |
| --- | --- |
| leer, jüngste Messung nicht im Ledger | übernehmen, alle Messungen des Tages vermerken |
| leer, jüngste Messung im Ledger | leer lassen (vom Nutzer geleert) |
| gleich dem gerundeten Health-Wert | nur vermerken |
| anderer fremder Health-Wert des Tages oder laut Ledger übernommen, jüngste Messung nicht im Ledger | ersetzen und vermerken |
| sonst | Eingabe bleibt |

- **Vermerk bei behaltener Eingabe:** Auch dann stehen die Messungen des Tages im Ledger, ohne übernommenen Wert. Sonst käme nach dem Löschen der Eingabe eine schon bekannte Messung an ihre Stelle.
- **Rundung:** erst auf 0,1 cm runden, dann die Grenzen 40 und 250 cm prüfen. Das gilt für Übernahme und für „fremde Messung liegt vor“ beim Schreiben.
- **Schreiben:** `WaistHealthCoordinator` arbeitet nacheinander und verzögert das Formular nicht. Direkt vor dem Schreiben prüft er, ob der Wert noch gespeichert ist; eine inzwischen gelöschte oder geänderte Taille schreibt er nicht. Kennung `gainer-checkin-<Konto>-<Tag>-waist`.
- **Löschen:** zuerst Gainer, dann Apple Health. Vorher prüft die App höchstens eine Sekunde, ob ihr Wert dort steht; sonst gilt der heutige Ablauf. Sie sucht ihn über die Kennung mit zwei Tagen Rand, denn auch er kann nach einem Zeitzonenwechsel auf einem Nachbartag liegen. Die gemerkte Auswahl liegt in den Installations-Metadaten (`health-waist-delete`: `ask`, `delete`, `keep`; unbekannt gilt als `ask`).
- **Noch nicht angefragter Typ:** Die Abfrage scheitert dann nativ. Der Lauf zählt nicht als gelesen, das nächste Laden nach der Freigabe holt ihn nach.

## Grenzen

- Trägt der Nutzer eine Taille ein und löscht sie, bevor die Übernahme eine fremde Messung dieses Tages gelesen hat, übernimmt der nächste Lauf diese Messung (Tabelle, erste Zeile).
- Das Ledger liegt je Gerät. Ein anderes oder neu eingerichtetes iPhone kann eine gelöschte Taille erneut übernehmen, solange die fremde Messung in Apple Health steht und höchstens 90 Tage alt ist.
- Löscht der Assistent eine Taille, bleibt Gainers Wert in Apple Health.
- Trägt der Nutzer genau einen Health-Wert des Tages ein, gilt er wie beim Gewicht als übernommen.

## Nachweis nach Merge

Gerätetest mit dem nächsten TestFlight-Release: Taille in der Health-App eintragen, Gainer öffnen, der Wert erscheint. Taille in Gainer eintragen, korrigieren und löschen; in Apple Health steht je ein Wert, danach keiner.
