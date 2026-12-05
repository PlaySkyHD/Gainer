# Design

## Kontext

Die Erklärung listet Empfänger einschließlich OpenAI und MCP (`deploy/Caddyfile`, Abschnitt „Empfänger und Drittländer“). Das Runner-Manifest deklariert `NSPrivacyCollectedDataTypes` (u. a. Health, Fitness, Fotos, Nutzerinhalte) sowie die Required-Reason-APIs FileTimestamp und UserDefaults. Das Widget-Manifest deklariert kein Tracking und keine Required-Reason-APIs. Apples Manifest-Vertrag beschreibt Datentypen, Zwecke, Tracking und Required-Reason-APIs je App- oder SDK-Target, keine Empfängerliste.

## Entscheidungen

- **Ort:** Die fachliche Regel steht genau einmal im Readiness-Vertrag, weil das Refinement den Scope festlegt. Das Review verweist nur darauf und kontrolliert den veröffentlichten Auftrag und den Diff; Delivery holt die Prüfung nicht nach.
- **Targetbezug:** Ein neuer nur serverseitiger Empfänger betrifft die Erklärung, aber nicht automatisch ein Manifest. Manifeste werden je Target geprüft; das Widget wird nicht dem Runner gleichgesetzt.
- **Verworfen:** pauschale Pflicht, beide Manifeste bei jeder Datenänderung anzupassen (erzeugt falsche Befunde und kosmetische Diffs); eigene Instruction mit `paths:` auf die drei Artefakte (greift erst, wenn sie schon geändert werden, also nicht im fehlenden Fall).

## Prüfung

Gedankliche Review-Proben gegen den vorhandenen Inhalt:

1. Neuer MCP-Empfänger für bestehende Daten: Erklärung prüfen (MCP-Abschnitt existiert); Runner- und Widget-Manifest unverändert, weil die App nichts Neues erhebt und Tracking/APIs gleich bleiben.
2. Neue App-Erhebung (z. B. neuer Health-Typ): Runner-Manifest prüfen (`NSPrivacyCollectedDataTypes`); Widget nur, wenn das Widget-Target selbst erhebt.
3. Neue Required-Reason-API im Widget-Target bei gleichen Datentypen: Widget-Manifest (`NSPrivacyAccessedAPITypes`, derzeit leer) prüfen.
4. Reine Text- oder Layoutänderung ohne Datenverarbeitung: kein zusätzlicher Privacy-Scope.
