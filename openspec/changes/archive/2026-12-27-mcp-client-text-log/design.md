# Design

Alle betroffenen Zeilen stammen aus der Kategorie `ModelContextProtocol.Server.McpServer` (nachgestellt mit Werkzeug, Ressource und Methode; laut Quelltext des SDK 2.4.1 auch Clientname und Abbruchgrund). Ein Filter auf `None` erfasst sie vollständig, wie schon bei `Microsoft.AspNetCore.Hosting.Diagnostics`.

Der äußerste Call-Tool-Filter zählt Aufrufe bereits und sieht jede Exception eines Werkzeugs. Er loggt sie mit Event 3203, wenn das Werkzeug registriert ist und die Exception weder `McpException` noch Abbruch noch Rückfrage (`InputRequiredException`) ist, und reicht sie unverändert weiter.

Verworfen: nur den Werkzeugnamen ersetzen (Ressourcen und Methoden blieben); Text in einem eigenen Log-Provider schwärzen (hängt am Wortlaut des SDK).
