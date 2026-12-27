## ADDED Requirements

### Requirement: Bewegung reduzieren aus iOS

Ist in iOS „Bewegung reduzieren“ aktiv, SHALL die App überall ohne Bewegung oder nur mit Überblendung reagieren, wo sie reduzierte Bewegung vorsieht. Das MUST ab dem ersten Bild und beim Umschalten in der offenen App ohne Neustart gelten. Beim Umschalten MUST offene Seiten, Eingaben und Fokus erhalten bleiben. Aufklappende Bereiche und Sheets, die ihre Höhe ändern, MUST dann im selben Bild ihre neue Größe haben.

#### Scenario: Start mit aktiver Einstellung
- **GIVEN** „Bewegung reduzieren“ ist in iOS aktiv
- **WHEN** der Nutzer die App öffnet
- **THEN** gilt reduzierte Bewegung schon im ersten Bild

#### Scenario: Umschalten in der offenen App
- **GIVEN** eine Seite mit einer begonnenen Eingabe ist offen
- **WHEN** der Nutzer „Bewegung reduzieren“ ein- oder ausschaltet
- **THEN** folgt die App ohne Neustart, und Seite, Eingabe und Fokus bleiben erhalten

#### Scenario: Mengenschritt im Hinzufügen-Sheet
- **GIVEN** „Bewegung reduzieren“ ist aktiv und das Hinzufügen-Sheet ist offen
- **WHEN** der Nutzer ein Lebensmittel antippt und das Sheet zum Mengenschritt wechselt
- **THEN** hat das Sheet im selben Bild seine neue Höhe, ohne zu gleiten
