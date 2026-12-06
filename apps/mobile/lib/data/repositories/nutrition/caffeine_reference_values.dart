/// Koffein-Richtwerte in mg pro 100 g (ml ≈ g) für genau diese
/// BLS-4.0-Codes. Alle anderen BLS-Einträge bleiben ohne Koffein, auch
/// entkoffeinierte Varianten wie `N415000` „Kaffee (Getränk) entkoffeiniert“.
///
/// Quelle: [caffeineReferenceSource]. Umrechnung der dort genannten Mengen
/// je Portion auf 100 g, z. B. Espresso 80 mg je 60 ml ≈ 133 mg.
const caffeineReferenceValues = <String, double>{
  // Kaffee (Getränk): 90 mg je 200 ml.
  'N410100': 45,
  // Espresso (Getränk): 80 mg je 60 ml.
  'N411100': 133,
  // Schwarztee (Getränk): 45 mg je 200 ml.
  'N630000': 22.5,
  // Grüntee (Getränk): 30 mg je 200 ml.
  'N610100': 15,
  // Colagetränk koffeinhaltig, auch mit Süßungsmitteln: 35 mg je 330 ml.
  'N330000': 10.6,
  'N331000': 10.6,
  // Bitterschokolade: 25 mg je 50 g.
  'S570000': 50,
  // Vollmilchschokolade: 10 mg je 50 g.
  'S539900': 20,
};

/// Quellenangabe der Richtwerte für die Lizenzseite.
const caffeineReferenceSource =
    'Koffein-Richtwerte für Kaffee, Espresso, Schwarz- und Grüntee, Cola '
    'und Schokolade aus dem BLS: BfR-FAQ Koffein (Stand 05/2026, nach '
    'EFSA 2015), umgerechnet auf 100 g.';
