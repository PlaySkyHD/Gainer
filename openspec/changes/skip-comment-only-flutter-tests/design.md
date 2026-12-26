# Design

## Context

Das Skript nimmt jede Dart-Datei aus `git diff --name-only` gegen die Merge-Basis. Zentrale Dateien ziehen fast alle Tests nach.

## Goals / Non-Goals

**Goals:** reine Kommentaränderungen lösen keine Tests aus, ohne eine Codeänderung zu übersehen.

**Non-Goals:** jede wirkungslose Änderung erkennen.

## Decisions

- **Zeilenvergleich:** Inhalt an der Merge-Basis und im Arbeitsbaum ohne Leerzeilen und ohne Zeilen, die mit `//` beginnen. Verworfen: Vergleich der Token mit dem Dart-Analyzer; er braucht ein eingerichtetes Werkzeug und startet langsamer.
- **Im Zweifel geändert:** neue, gelöschte und nicht lesbare Dateien sowie Dateien mit `'''`, `"""`, `/*` oder `// @dart` in einer der Fassungen. In mehrzeiligen Strings ist `//` Text, eine Zeile `// */` kann einen Blockkommentar beenden, `// @dart` setzt die Sprachversion.
- **Hinweis auf stderr:** stdout behält sein Format, die letzte Zeile bleibt der Testbefehl.
- UI, lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration sind nicht betroffen; keine neuen Dependencies.

## Risks / Trade-offs

- [Eine Codeänderung wird übersehen] → Vorsichtsregel mit Tests je Fall; die CI testet die ganze Suite.
