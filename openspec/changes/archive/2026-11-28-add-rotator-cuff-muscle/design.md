# Design

## Schlüssel und Reihenfolge

`rotatorCuff` steht in `MuscleKeys.Known` und `Muscle.values` an Position 5, direkt nach `rearDelts`. Die Reihenfolge entscheidet Gleichstände in der Muskelrangliste, deshalb ist sie auf beiden Seiten gleich und durch die Fixture abgesichert.

## Gruppe in der Auswahl

Eine eigene Gruppe „Schultern“ gibt es nicht: vordere und seitliche Schulter stehen unter „Oberkörper“, die hintere Schulter unter „Rücken“. Die Rotatorenmanschette (Supraspinatus, Infraspinatus, Teres minor, Subscapularis) liegt überwiegend am Schulterblatt und kommt deshalb unter „Rücken“ direkt nach der hinteren Schulter. So bleibt sie neben dem Muskel, mit dem sie meist zusammen trainiert wird.

## Körperkarte

Die Rückansicht bekommt eine kleine gespiegelte Fläche auf dem Schulterblatt (Bereich des Infraspinatus), zwischen hinterer Schulter, Trapez und Latissimus. Sie wird als letzte Fläche der Rückansicht gemalt und liegt damit über Trapez und Latissimus. Die Vorderansicht zeigt sie nicht, weil der Subscapularis dort verdeckt liegt.

Jede Ansicht führt ihre Flächen als ausdrücklich geordnete Liste von Ebenen (`(Muscle, Path)`, von unten nach oben) statt als Map-Literal. Das Malen läuft von unten nach oben, der Treffertest über eine einmal vorberechnete umgekehrte Liste von oben nach unten. Ein Tipp trifft damit den sichtbaren Muskel. Bisher lieferte der Treffertest bei Überlappung die untere Fläche. Betroffen sind die bestehenden Überlappungen Brust über vorderer Schulter, Latissimus über hinterer Schulter und hintere Schulter über Trapez; Widget-Tests decken sie und die Rotatorenmanschette über dem Latissimus ab. Vordere und seitliche Schulter sowie Latissimus und Trapez berühren sich nicht.

## Ältere App-Versionen und künftige Schlüssel

Bis zu diesem Change verwarfen App-Versionen unbekannte Schlüssel beim Lesen (`Muscle.listFromJson`). Diese älteren Builds zeigen die Rotatorenmanschette nicht an, und speichert eines von ihnen eine solche Übung, fehlt der Schlüssel danach. Abhilfe ist, alle Geräte zu aktualisieren; weil nur ein Gerät Schreibgerät ist und die App über TestFlight verteilt wird, ist das Risiko klein. Eine neue Sync-Ressource oder Protokollversion ist nicht nötig.

Ab diesem Change behält die App unbekannte Schlüssel: `CatalogExercise` führt sie getrennt (`unknownPrimaryMuscles`, `unknownSecondaryMuscles`), zählt sie nirgends mit, schickt sie beim Speichern unverändert am Ende derselben Liste zurück und rechnet sie in die Höchstzahlen ein (Editor und Validierung). Künftige Muskeln gehen auf diesem Build also nicht mehr verloren.

## KI-Vorschlag mit unbekannten Muskeln

Nennt die KI Schlüssel, die die App nicht kennt, ist das kein Formatfehler mehr (die Anfrage ist dann schon bezahlt). Bleibt kein bekannter Muskel übrig, zeigt das Sheet einen Hinweis statt „Übernehmen“; sonst zeigt es die bekannten Muskeln und weist auf die fehlenden hin. Unbekannte Schlüssel aus dem Vorschlag übernimmt der Editor nicht.
