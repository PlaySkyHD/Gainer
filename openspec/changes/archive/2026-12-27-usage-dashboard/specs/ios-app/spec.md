## ADDED Requirements

### Requirement: Datenschutzseite nennt Nutzungssummen

Die Seite `/datenschutz` MUST nennen, dass die API alle 15 Minuten Summen zu Konten, aktiven Konten und genutzten Funktionen ins Betriebsprotokoll schreibt und dass diese weder Konto-ID noch eingetragene Werte enthalten. Die Rechtsgrundlage der Betriebsprotokolle MUST die Weiterentwicklung von Gainer als weiteres Interesse nennen.

#### Scenario: Summen und Zweck genannt

- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Diese Summen enthalten weder Konto-ID noch eingetragene Werte.“ und „welche Funktionen genutzt werden, um Gainer weiterzuentwickeln“
