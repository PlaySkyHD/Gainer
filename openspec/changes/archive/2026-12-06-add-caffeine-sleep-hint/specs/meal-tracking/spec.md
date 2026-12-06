## MODIFIED Requirements

### Requirement: Koffein-Hinweise

Das Sheet SHALL unter der Kurve genau einen Satz mit gerundeter Restmenge R zur Schlafenszeit und Toleranz T zeigen: bei R > T „über deiner Toleranz“ mit Symbol und Folgen für Einschlafen und Tiefschlaf, sonst „unter deiner Toleranz“; heute und künftig „voraussichtlich“, vergangene Tage „rechnerisch“. Über 400 mg Tagessumme SHALL es auf den BfR/EFSA-Richtwert hinweisen. VoiceOver MUST die Kurve zusammenfassen; bei großer Schrift MUST das Sheet scrollen.

#### Scenario: Tagesmenge
- **GIVEN** ein Tag mit 401 mg Koffein
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt es den 400-mg-Hinweis, bei genau 400 mg nicht

#### Scenario: VoiceOver
- **GIVEN** 150 mg um 15:00, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** VoiceOver das Diagramm erreicht
- **THEN** liest es Tagessumme 150 mg, zur Schlafenszeit etwa 49 mg und Toleranz 30 mg

#### Scenario: Über der Toleranz heute
- **GIVEN** heute, Restmenge zur Schlafenszeit 60 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** steht unter der Kurve mit Warnsymbol „Zur Schlafenszeit sind voraussichtlich noch etwa 60 mg aktiv, über deiner Toleranz von 30 mg. Das kann Einschlafen und Tiefschlaf beeinträchtigen.“

#### Scenario: Gleichstand zählt als unter
- **GIVEN** heute, Restmenge zur Schlafenszeit 30 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** steht dort ohne Warnsymbol „Zur Schlafenszeit voraussichtlich etwa 30 mg, unter deiner Toleranz von 30 mg.“

#### Scenario: Vergangener Tag
- **GIVEN** gestern, Restmenge zur Schlafenszeit 60 mg bzw. 20 mg, Toleranz 30 mg
- **WHEN** der Nutzer das Sheet von gestern öffnet
- **THEN** steht dort „Zur Schlafenszeit waren rechnerisch noch etwa 60 mg aktiv, über deiner Toleranz von 30 mg. Das konnte Einschlafen und Tiefschlaf beeinträchtigen.“ bzw. „Zur Schlafenszeit rechnerisch etwa 20 mg, unter deiner Toleranz von 30 mg.“

## ADDED Requirements

### Requirement: Koffein und Schlaf

Das Koffein-Sheet SHALL unter dem Tageshinweis und über dem Schätzungshinweis einen einklappbaren Bereich „Wie wirkt Koffein auf den Schlaf?“ zeigen, bei jedem Öffnen eingeklappt. Ausgeklappt MUST er die mittleren Studienwerte nach Gardiner et al. 2023, die Abstände Kaffee ≈ 9 h und Pre-Workout ≈ 13 h, „Durchschnittswerte aus Studien, nicht deine persönliche Wirkung.“ und die Quelle zeigen. Das Sheet MUST NOT persönliche Minutenangaben zum Schlaf machen.

#### Scenario: Auf- und zuklappen
- **GIVEN** ein Tag mit Koffein
- **WHEN** der Nutzer das Sheet öffnet, den Bereich antippt und erneut antippt
- **THEN** ist er zuerst eingeklappt, zeigt dann Gesamtschlafzeit −45 min, Schlafeffizienz −7 %, Einschlaflatenz +9 min, Wachzeit nach dem Einschlafen +12 min, leichter Schlaf (N1) +6,1 min, Tiefschlaf (N3/N4) −11,4 min, die beiden Abstände, den Durchschnittshinweis und die Quelle, und ist danach wieder eingeklappt; VoiceOver liest den Zustand eingeklappt bzw. ausgeklappt

#### Scenario: Erneut öffnen
- **GIVEN** der Bereich war ausgeklappt
- **WHEN** der Nutzer das Sheet schließt und wieder öffnet
- **THEN** ist der Bereich eingeklappt
