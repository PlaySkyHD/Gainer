/// Gemeinsame Regeln der Export-Ledger (`health-ledger:workout-export:<id>`,
/// `health-ledger:cardio-export:<id>`) in den Sync-Metadaten des Kontos.
library;

/// Status eines Ledger-Eintrags, dessen Workout in Apple Health liegt: frisch
/// gespeichert, schon vorhanden oder nach einem gescheiterten Löschversuch.
bool isInHealthLedgerStatus(Object? status) =>
    status == 'saved' || status == 'alreadyPresent' || status == 'deleteFailed';
