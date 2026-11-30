# Design

## Körperziel ohne Fremdschlüssel

`BodyGoalId` ist eine nullable UUID ohne Fremdschlüssel. Zielphasen und Körperziele sind getrennte Aggregates; endet oder verschwindet ein Körperziel, bleibt der Verlauf der Zielphasen unverändert lesbar.

## Herleitung als undurchsichtiges JSON-Objekt

- Spalte `jsonb`, im Entity ein `string`, in Domäne, API, Sync-Snapshot und MCP ein `JsonElement`, damit der Pull die Herleitung als Objekt und nicht als Text liefert. In der App `Map<String, Object?>`.
- Der Server prüft nur „JSON-Objekt“ und die Größe; das Schema legt #414 fest.
- Die Größe zählt wie `utf8.encode(jsonEncode(...))` in der App: kompakt, Strings mit ihrem unescapten Wert plus Escapes nur für `"`, `\` und Zeichen unter U+0020, Zahlen mit dem Rohtext des Clients. Kein `JavaScriptEncoder` verhält sich so (auch der lockere escaped Emoji, U+00A0, U+2028 und DEL), deshalb zählt `CompactJsonSize` selbst.
- Die Größe wird nur beim Schreiben geprüft. `jsonb` schreibt Zahlen mit Exponent aus (`1e-7` wird `0.0000001`), eine gültige Herleitung kann beim Lesen also größer sein. `Restore` prüft die Größe deshalb nicht. Weil ein Sync-Payload alle älteren Versionen mitschickt, prüft der Handler nur eine Herleitung, die er neu oder geändert speichert; bei gleichem Inhalt behält er den gespeicherten Text.
- Ein Check-Constraint verlangt bei „Manual“ leere Rechner-Felder und bei „Calculated“ Rechner-Version, Begründung und ein JSON-Objekt (`jsonb_typeof`).

## Unveränderlichkeit

`Matches` im Handler vergleicht `BodyGoalId` direkt und die Herleitung mit `JsonElement.DeepEquals`, weil `jsonb` den gespeicherten Text umformatiert. Ein Textvergleich würde das Beenden einer berechneten Vorgängerin als Änderung werten und ablehnen.

## Bearbeiten macht manuell

`saveTargets` ersetzt eine heute beginnende Phase unter derselben ID (der Server lehnt das Entfernen begonnener Versionen ab) und setzt dabei Herkunft „Manual“, leert Rechner-Version, Begründung, Körperziel-ID und Herleitung und benennt eine Phase „Berechnet“ in „Ziele“ um. Beginnt die laufende Phase früher, endet sie unverändert gestern, und die neue manuelle Phase beginnt heute.

Ist die laufende Phase berechnet und ändern sich Trainingstag, Ruhetag, Salz und Ballaststoffe nicht, schreibt `saveTargets` nichts. Verglichen wird mit zwei Nachkommastellen und bei Prozenteingabe ohne Gramm, weil der Editor die Werte so zeigt und die Gramm neu berechnet.

## Zusammenführen

Der Drei-Wege-Merge führt Maps sonst schlüsselweise zusammen. Die Herleitung ist undurchsichtig und gilt als ein Wert; der Merge entfernt darin auch keine abgeleiteten Schlüssel wie `totals`.

## Alte Apps

Ohne Protokoll-Bump liest eine alte App berechnete Phasen, verwirft aber `bodyGoalId` und `derivation`. Beendet oder bearbeitet sie eine solche Phase, sendet sie Herkunft „Calculated“ ohne Herleitung; der Server lehnt die Mutation als `invalid_payload` ab, statt die Phase manuell zu machen. Das betrifft nur Konten, die schon berechnete Ziele haben, also erst nach #416. Die Entscheidung über einen Protokoll-Bump fällt dort.
