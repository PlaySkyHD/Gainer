## MODIFIED Requirements

### Requirement: Aktives Lesen der Pflichtpfade
Der Abschnitt „Pflichtpfade“ des von `review_brief.py` erzeugten Briefs SHALL verlangen, jeden im Modus zu lesenden Pfad selbst zu lesen, auch wenn Regeln automatisch geladen sind, und dafür fertige `cat`-Befehle ausgeben. Er SHALL nennen, dass `code-review.instructions.md` nie automatisch geladen wird und alle Pfade ohne den Vermerk „fehlt (geprüft)“ existieren. Meldet der Reviewer einen Pfad als fehlend, SHALL er das mit `git ls-files <pfad>` belegen.

#### Scenario: Brief verlangt aktives Lesen
- **GIVEN** eine beliebige Basis und ein beliebiger Head
- **WHEN** der Agent den Brief mit `review_brief.py --base <basis> --head <head> --level low` erzeugt
- **THEN** verlangt der Abschnitt „Pflichtpfade“, jeden ausgegebenen `cat`-Befehl einzeln auszuführen und gekürzte oder ausgelagerte Ausgaben nachzulesen, nennt, dass `code-review.instructions.md` nie automatisch geladen wird, und verlangt für einen als fehlend gemeldeten Pfad den Beleg `git ls-files <pfad>`

## ADDED Requirements

### Requirement: Aufteilung der Lesebefehle im Review-Brief
Die `cat`-Befehle des Review-Briefs SHALL zusammen jeden vorhandenen, im Modus zu lesenden Pflichtpfad genau einmal in Listenreihenfolge und für die Shell gequotet nennen: in voller Runde und Fix-Nachprüfung alle, in der Merge-Nachprüfung nur die von main geänderten. Ein Befehl mit mehreren Dateien SHALL höchstens 20.000 Bytes umfassen. Ohne zu lesenden Pfad SHALL der Brief weder Befehl noch Anweisung zum Ausführen enthalten.

#### Scenario: Aufteilung über der Grenze
- **GIVEN** Pflichtdateien, die zusammen mehr als 20.000 Bytes haben, darunter eine einzelne Datei über 20.000 Bytes
- **WHEN** der Agent den Brief für eine volle Runde oder eine Fix-Nachprüfung erzeugt
- **THEN** stehen die Dateien in mehreren Befehlen, keiner mit mehreren Dateien überschreitet 20.000 Bytes, und die größere Einzeldatei steht allein

#### Scenario: Fehlende Einstiegsdatei
- **GIVEN** ein Repository ohne `AGENTS.md`
- **WHEN** der Agent den Brief erzeugt
- **THEN** steht `AGENTS.md` mit „fehlt (geprüft)“ in der Pfadliste und in keinem Befehl

#### Scenario: Merge-Nachprüfung mit von main geändertem Pflichtpfad
- **GIVEN** ein Main-Merge auf einen vollständig geprüften Vor-Head, bei dem main eine Pflichtdatei geändert hat
- **WHEN** der Agent den Brief mit `--merge-of <vor-head>` erzeugt
- **THEN** nennen die Befehle nur diese Pflichtdatei

#### Scenario: Merge-Nachprüfung ohne von main geänderten Pflichtpfad
- **GIVEN** ein Main-Merge auf einen vollständig geprüften Vor-Head, bei dem main keine Pflichtdatei geändert hat
- **WHEN** der Agent den Brief mit `--merge-of <vor-head>` erzeugt
- **THEN** enthält der Abschnitt „Pflichtpfade“ weder einen Befehl noch die Anweisung, einen auszuführen
