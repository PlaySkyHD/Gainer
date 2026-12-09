/// Gemeinsame Regeln der Export-Ledger (`health-ledger:workout-export:<id>`,
/// `health-ledger:cardio-export:<id>`) in den Sync-Metadaten des Kontos.
library;

/// Status eines Ledger-Eintrags, dessen Workout in Apple Health liegt: frisch
/// gespeichert, schon vorhanden oder nach einem gescheiterten Löschversuch.
bool isInHealthLedgerStatus(Object? status) =>
    status == 'saved' || status == 'alreadyPresent' || status == 'deleteFailed';

/// Ob Apple Health zum Eintrag etwas halten kann, das eine Löschung in Gainer
/// mitnehmen muss: ein Workout laut Status oder ein gescheiterter Versuch mit
/// Kennung. Ein Cardio-Export kann Workout und Proben gespeichert haben, bevor
/// er beim Aufräumen scheiterte.
bool mayBeInHealth(Object? entry) =>
    entry is Map &&
    (isInHealthLedgerStatus(entry['status']) ||
        (entry['status'] == 'failed' && entry['syncIdentifier'] is String));
