import '../cardio/cardio_session.dart';

/// Feste Inhalte der geteilten Seite einer Cardio-Einheit (#844), wie der
/// Server sie aus der Momentaufnahme nennt (`SharePage.CardioParts`): mit
/// Strecke „Strecke“, sonst „Distanz, Tempo“, danach Splits, Höhe,
/// Bestzeiten und Energie, soweit die Einheit sie hat. Geschätzte Energie
/// zeigt die Seite nie, weil sie das Körpergewicht verriete (#930). Liegt eine
/// aufgezeichnete Strecke 7 Tage nach dem Ende noch nicht beim Server, zeigt
/// die Seite sie trotzdem nicht; das weiß nur der Server.
String cardioShareContents(CardioSession session) => [
  if (session.trackRecorded) 'Strecke' else ...['Distanz', 'Tempo'],
  if (session.splits.isNotEmpty) 'Splits',
  if (session.elevationGainM != null) 'Höhe',
  if (session.bestEfforts.isNotEmpty) 'Bestzeiten',
  if (session.energyKcal != null &&
      !(session.energyMethod?.isEstimate ?? false))
    'Energie',
].join(', ');
