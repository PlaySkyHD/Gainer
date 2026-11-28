# Design

## Schlüssel und Reihenfolge

`rotatorCuff` steht in `MuscleKeys.Known` und `Muscle.values` an Position 5, direkt nach `rearDelts`. Die Reihenfolge entscheidet Gleichstände in der Muskelrangliste, deshalb ist sie auf beiden Seiten gleich und durch die Fixture abgesichert.

## Gruppe in der Auswahl

Eine eigene Gruppe „Schultern“ gibt es nicht: vordere und seitliche Schulter stehen unter „Oberkörper“, die hintere Schulter unter „Rücken“. Die Rotatorenmanschette (Supraspinatus, Infraspinatus, Teres minor, Subscapularis) liegt überwiegend am Schulterblatt und kommt deshalb unter „Rücken“ direkt nach der hinteren Schulter. So bleibt sie neben dem Muskel, mit dem sie meist zusammen trainiert wird.

## Körperkarte

Die Rückansicht bekommt eine kleine gespiegelte Fläche auf dem Schulterblatt (Bereich des Infraspinatus), zwischen hinterer Schulter, Trapez und Latissimus. Sie wird als letzte Fläche der Rückansicht gemalt und liegt damit über Trapez und Latissimus. Die Vorderansicht zeigt sie nicht, weil der Subscapularis dort verdeckt liegt.

Der Treffertest prüfte die Flächen bisher in Malreihenfolge und lieferte bei Überlappung die untere. Er prüft jetzt von oben nach unten, damit ein Tipp den Muskel trifft, der sichtbar ist. Das betrifft auch bestehende Überlappungen (vordere über seitlicher Schulter, Latissimus über Trapez) und macht sie konsistent mit dem Bild.

## Ältere App-Versionen

Ältere Apps verwerfen unbekannte Schlüssel beim Lesen (`Muscle.listFromJson`). Sie zeigen die Rotatorenmanschette also nicht an. Speichert eine ältere App eine solche Übung, fehlt der Schlüssel danach. Weil nur ein Gerät Schreibgerät ist und die App über TestFlight aktualisiert wird, ist das hinnehmbar; eine neue Sync-Ressource oder Protokollversion ist nicht nötig.
