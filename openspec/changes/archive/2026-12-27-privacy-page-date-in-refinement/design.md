# Design

Die Regel steht dort, wo das Refinement schon die Anforderungen an die Datenschutzseite in den Scope nimmt. Sie nutzt dieselbe Bedeutung wie `ios-app` „Datenschutzseite nennt ihren Stand“: Datum der letzten inhaltlichen Änderung.

Verworfen: ein CI-Check, der jede Änderung in `handle /datenschutz` ohne neues Datum ablehnt. Er kann Tippfehler und Markup nicht von inhaltlichen Änderungen unterscheiden.
