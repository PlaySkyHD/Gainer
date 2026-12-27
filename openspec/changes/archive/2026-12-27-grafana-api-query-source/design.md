# Design

Der Formatter `simple` schreibt jede Zeile als `<Stufe>: <Kategorie>[<Event-ID>] <Meldung>`. Ein am Zeilenanfang verankerter Filter auf diesen Kopf lässt sich über den Text einer Meldung nicht erfüllen, weil vor der Meldung immer der Kopf der wirklichen Quelle steht.

- Request-Zeile: `info`, `Gainer.Api.Middleware.CorrelationIdMiddleware`, Event 1000.
- API-Start: `info`, `Microsoft.Hosting.Lifetime`, Event 0, Meldung ab `Application started`.

Die Panels zu Warnungen und Fehlern werten alle Zeilen ab `warn` aus und verlangen die Stufe schon am Zeilenanfang; sie bleiben.

Verworfen: nur den bekannten Auslöser im MCP-SDK abschalten (#1317); die lose Zuordnung bliebe.
