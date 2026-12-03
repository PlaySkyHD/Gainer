/// Abschnittsköpfe, die die Kennungsregel (Spec 4.3, Punkt 3: höchstens
/// zwei Wörter aus Buchstaben und 20 Zeichen) nicht erfüllen. Sie fallen zur
/// Laufzeit auf Geist `footnote` zurück (`gainerSectionTitle`).
///
/// `kennung_rules_test.dart` prüft jeden `header: '…'` und
/// `GainerSectionHeader(title: '…')` in `lib/` gegen diese Liste:
///
/// - Ein neuer zu langer Kopf, der hier fehlt, lässt den Test scheitern.
/// - Ein Eintrag, dessen Kopf es nicht mehr gibt oder der inzwischen passt,
///   ebenfalls: Die Liste darf nur schrumpfen.
///
/// Zugeordnet wird über Datei und Text; die Zeile ist nur ein Hinweis und
/// darf veralten. `text` ist der Inhalt des Literals wie im Quelltext,
/// Interpolationen eingeschlossen. Seit Paket Z (Graphit Signal) stehen hier
/// nur begründete Rückfälle: dynamische Texte und Eigennamen. Feste Köpfe
/// werden gekürzt, statt hier zu landen.
library;

/// Ein Abschnittskopf, der auf Geist zurückfällt.
typedef KennungException = ({String file, int line, String text});

/// Stand Paket Z: ein dynamischer Kopf mit Eigennamen.
const List<KennungException> kennungExceptions = [
  // Dynamisch mit Eigennamen: der Anbieter der Schätzung, etwa „Open Food
  // Facts“; seine Länge steht nicht fest.
  (
    file: 'lib/ui/features/nutrition/nutrition_screen_cupertino.dart',
    line: 2158,
    text: r'Vorschlag prüfen · ${estimate.provider}',
  ),
];
