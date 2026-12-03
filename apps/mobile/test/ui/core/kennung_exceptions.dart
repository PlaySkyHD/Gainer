/// Panelkennungen (`GainerPanelHeader(kennung: '…')`, `GainerKennung('…')`),
/// die die Kennungsregel (Spec 4.3, Punkt 3: höchstens zwei Wörter aus
/// Buchstaben und 20 Zeichen) nicht erfüllen und begründet zur Laufzeit auf
/// Geist `footnote` zurückfallen (`gainerPanelKennung`).
///
/// Abschnittsköpfe (`header: '…'`, `GainerSectionHeader(title: '…')`) sind
/// seit R5 Sans-Titel (D.3) und stehen nicht mehr hier; damit ist die Liste
/// leer. `kennung_rules_test.dart` prüft, dass sie nur schrumpft.
///
/// Zugeordnet wird über Datei und Text; die Zeile ist nur ein Hinweis.
library;

/// Eine Panelkennung, die auf Geist zurückfällt.
typedef KennungException = ({String file, int line, String text});

/// Stand R5: keine Ausnahme.
const List<KennungException> kennungExceptions = [];
