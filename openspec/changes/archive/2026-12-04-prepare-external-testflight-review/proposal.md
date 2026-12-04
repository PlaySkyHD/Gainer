# Proposal

## Why

Für die externe Beta (#628) verlangt Apple eine Beta App Review mit Login, weil Gainer nur per Einladung erreichbar ist (Guideline 2.1(a)), sowie ausgefüllte Test Information. Heute beschreibt kein Betriebsdokument, wie der Betreiber Prüfkonto, Demodaten und App Store Connect einrichtet (Issue #636).

## What Changes

- `deploy/RUNBOOK.md`: neuer Abschnitt „Externes TestFlight / Beta App Review“ direkt nach „Release“ mit Prüfkonto, Demodaten, Feldtabelle für Test Information, Prüfungen vor der ersten Einreichung (Platzhalter-Prüfbefehl, Zugriffslogs, Build mit KI-Zustimmung), Verwaltung der externen Gruppe, Umgang mit Löschanfragen (Verweis auf #637, Deaktivieren ist keine Löschung) und kopierfertigen Texten auf Deutsch und Englisch.

Non-Goals: keine Änderung an Code, Workflows, Datenschutzseite oder am Abschnitt „Automatic TestFlight refresh“; keine Einstellungen in App Store Connect oder GitHub; keine Kontolöschung.

Security: Der Abschnitt enthält keine Zugangsdaten, Mail-Adressen oder Namen, nur Platzhalter wie `<GAINER_SITE>`. Das Prüfkonto enthält nur ausgedachte Daten und hat keine Adminrechte.

Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `operations`: neue Anforderung „Externes TestFlight vorbereitet“.
