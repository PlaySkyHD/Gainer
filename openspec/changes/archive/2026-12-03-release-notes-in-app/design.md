## Context

Das Design ist in Issue #596 mit dem Nutzer geklärt (Quelle im Build, nur zwei Abschnitte, TestFlight im selben Issue, Auslöser nur nach Update). `release.yml` hat die Jobs `validate → backend → ios → publish`; `mobile.yml` baut im Job `signed-ipa` und lädt per `altool` hoch, das keinen Testhinweis setzt. Die App kennt ihre Version zur Laufzeit nicht und hat einen installationsweiten Key-Value-Speicher `InstallationMetadata`.

## Goals / Non-Goals

**Goals:** Notes aus dem bestätigten Draft automatisch in App und TestFlight bringen; Sheet genau einmal nach Update; fail closed bei unklaren Daten.

**Non-Goals:** siehe Proposal (kein Backend, keine Historie, keine Lokalisierung, kein Eintrag unter „Mehr“).

## Decisions

### Workflow und Fachdaten

- **Quelle im Build statt Abruf.** Das JSON aus `release_app_notes.app_notes()` wird als Asset gebündelt. Die Notes-Version ersetzt eine Laufzeit-Abfrage der App-Version, daher kein `package_info_plus`. Builds ohne Release bündeln `{}` und zeigen nichts.
- **Ein Parser für App und TestFlight.** `release_app_notes.py` enthält nur reine Funktionen; `release_guard.py` (Validierung) und `testflight_whats_new.py` (Klartext) importieren ihn. So stimmen beide Texte überein.
- **Übergabe nur über `env:`.** Der Notes-Input wird in `signed-ipa` über eine Umgebungsvariable gelesen, per `python3 -c` validiert (JSON-Objekt, `version == APP_MARKETING_VERSION`) und geschrieben. Kein `${{ inputs.release_notes }}` in `run:`, damit Notes-Text keine Shell-Injektion auslöst.
- **`testflight-notes` blockiert `publish` nicht.** Der Upload ist zu diesem Zeitpunkt erfolgt; ein Fehlschlag beim Testhinweis soll weder Tag noch Release verhindern. Der Lauf wird rot, das RUNBOOK beschreibt den Handweg.
- **App Store Connect ohne Abhängigkeit.** JWT ES256 mit `openssl dgst -sha256 -sign`, DER → JOSE `r||s` in der Standardbibliothek; ein Token pro Anfrage (600 s). Netzwerk, Uhr und Schlafen sind injizierbar, damit Tests offline laufen. HTTP-Timeout 30 s, höchstens 3 Wiederholungen bei 429, 5xx und Netzwerkfehlern; ein wiederholtes POST, das schon angelegt hatte, endet in 409 und damit im PATCH-Weg.

### UI und lokale Persistenz

- **Entscheidung beim Start.** `MobileAuthController` merkt sich `restoredAccountAtStartup`: `true`, wenn `initialize()` ein Konto (online oder offline) geöffnet hat; jedes spätere `_openAccount` über eine Anmeldung setzt es auf `false`. Ohne gespeicherte Version zeigt die App das Sheet nur bei `true`, sonst speichert sie still.
- **Speicher pro Installation.** `InstallationReleaseNotesSeenStore` auf `InstallationMetadata`, Schlüssel `releaseNotes.lastSeenVersion`, nach dem Muster von `InstallationHealthImportAuthorizationFlag`. Der Controller stellt ihn bereit, solange die Installationsdatenbank offen ist; sie bleibt über Abmelden hinweg offen.
- **Wrapper `ReleaseNotesPrompt`** innerhalb von `InvitationLinkPrompt` um `MobileShell`, ohne Key, damit er Kontowechsel überlebt. Er prüft nach dem ersten Frame und bei jeder Controller-Benachrichtigung, mit `_checking`/`_handled`-Sperre.
- **Einladung hat Vorrang.** Bei `pendingInvitationToken != null` wartet die Prüfung. Trifft ein Link ein, während das Sheet offen ist, schließt der Wrapper das Sheet programmatisch **ohne** zu speichern; das Sheet erscheint nach Erledigung der Einladung erneut, sofern die Regeln es dann noch verlangen. „Jedes Schließen speichert“ gilt für Schließen durch den Nutzer (Weiter, Wischen, X, Hintergrund). So erscheinen Sheet und Einladungsdialog nie gleichzeitig.
- **Gestaltung** mit `showGainerSheet` ohne `heightFactor`, Titel und Abschnittstitel als `Semantics(header: true)`, Punkte als eigene Semantics-Elemente ohne `•`, scrollender Inhalt mit festem primärem Button „Weiter“, Stile aus `theme.dart`. Keine neue Animation, keine Haptik.
- **Versionsvergleich** numerisch über drei Komponenten; eine unlesbare gespeicherte Version gilt als älter.
- **MCP-Connector nicht betroffen:** Die Notes sind Build-Metadaten, keine Nutzerdaten, und neue Eingaben gibt es nicht.

## Risks / Trade-offs

- Apple nimmt `whatsNew` erst sicher an verarbeiteten Builds an → Warten auf `VALID` bis 45 min (Job-Timeout 60 min).
- Die Grenze von 4000 Zeichen ist eine Annahme; bei 422 schlägt nur `testflight-notes` sichtbar fehl.
- Wer mehrere Versionen überspringt, sieht nur die aktuellen Notes (bewusst).
- Erster echter Lauf ist der nächste Release; die Delivery prüft nur über Tests und Strukturprüfungen.
