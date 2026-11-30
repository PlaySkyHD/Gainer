# Design

## Körperziel ohne Fremdschlüssel

`BodyGoalId` ist eine nullable UUID ohne Fremdschlüssel. Zielphasen und Körperziele sind getrennte Aggregates; endet oder verschwindet ein Körperziel, bleibt der Verlauf der Zielphasen unverändert lesbar.

## Herleitung als undurchsichtiges JSON-Objekt

- Spalte `jsonb`, im Entity ein `string`, in Domäne, API, Sync-Snapshot und MCP ein `JsonElement`, damit der Pull die Herleitung als Objekt und nicht als Text liefert. In der App `Map<String, Object?>`.
- Der Server prüft nur „JSON-Objekt“ und die Größe; das Schema legt #414 fest.
- Die Größe zählt das kompakte UTF-8-JSON ohne Leerraum und ohne `\u`-Escapes für Umlaute, wie `utf8.encode(jsonEncode(...))` in der App. `jsonb` sortiert Schlüssel um und fügt Leerzeichen ein; eine Prüfung des Rohtexts würde eine gespeicherte Herleitung nahe 8 KB beim nächsten Lesen ablehnen.
- Ein Check-Constraint verlangt bei „Manual“ leere Rechner-Felder und bei „Calculated“ Rechner-Version, Begründung und ein JSON-Objekt (`jsonb_typeof`).

## Unveränderlichkeit

`Matches` im Handler vergleicht `BodyGoalId` direkt und die Herleitung mit `JsonElement.DeepEquals`, weil `jsonb` den gespeicherten Text umformatiert. Ein Textvergleich würde das Beenden einer berechneten Vorgängerin als Änderung werten und ablehnen.

## Bearbeiten macht manuell

`saveTargets` ersetzt eine heute beginnende Phase unter derselben ID (der Server lehnt das Entfernen begonnener Versionen ab) und setzt dabei Herkunft „Manual“, leert Rechner-Version, Begründung, Körperziel-ID und Herleitung und benennt eine Phase „Berechnet“ in „Ziele“ um. Beginnt die laufende Phase früher, endet sie unverändert gestern, und die neue manuelle Phase beginnt heute.

## Alte Apps

Ohne Protokoll-Bump liest eine alte App berechnete Phasen, verwirft aber `bodyGoalId` und `derivation`. Beendet oder bearbeitet sie eine solche Phase, sendet sie Herkunft „Calculated“ ohne Herleitung; der Server lehnt die Mutation als `invalid_payload` ab, statt die Phase manuell zu machen. Das betrifft nur Konten, die schon berechnete Ziele haben, also erst nach #416. Die Entscheidung über einen Protokoll-Bump fällt dort.
