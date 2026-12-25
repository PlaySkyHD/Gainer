/// Sync-Protokoll dieser App, für jede Registrierung, jeden Push und Pull.
///
/// Trainingsoperationen verlangen Version 3, die Wassermenge Version 4,
/// eigene Übungen ohne Kategorien Version 5. Version 6 heißt: Die App führt
/// fremde Änderungen (z. B. vom Assistenten) mit ihren wartenden Änderungen
/// zusammen; erst dann schreibt der Server selbst. Version 7 führt auch
/// Trainingspläne, den Rhythmus, Trainings und eigene Übungen zusammen; erst
/// dann schreibt der Server diese Typen. Version 8 kennt das Nutzerprofil
/// (`UserProfile`, persönliche Daten). Version 9 kennt alle Cardio-Sportarten
/// (Laufen, Rudern …); Cardio-Einheiten verlangen sie. Version 10 kennt die
/// Tagesaktivität aus Apple Health (`DailyActivityDay`) und die Herkunft
/// importierter Cardio-Einheiten (`source`, `sourceName`). Version 11 kennt
/// den Rhythmus-Modus Reihenfolge (`sequence`) mit Plan „als Nächstes“
/// (`nextPlanId`, `nextSetAtUtc`) und Wochenziel; der Rhythmus verlangt
/// sie. Version 12 kennt die Pausenvorgaben (`TrainingRestSettings`,
/// Aufwärm- und normale Pause). Version 13 kennt gespeicherte Lebensmittel
/// (`SavedFood`, eigene und gemerkte). Version 14 kennt die Pulsreihe eines
/// Krafttrainings (`heartRate`) und die Satzzeit (`completedAtUtc`);
/// Trainings verlangen sie. Version 15 kennt die Energie einer Einheit mit
/// Methode und Algorithmus (`energyKcal`, `energyMethod`, `energyAlgorithm`);
/// Trainings und Cardio-Einheiten verlangen sie. Version 16 kennt den
/// Aktivitätsausgleich einer Zielversion (`activityAdjustment`); der
/// Assistent schaltet ihn nur ein, wenn kein aktives Gerät älter ist.
/// Version 17 kennt nachgetragene Cardio-Einheiten (Herkunft `manual`,
/// `averageHeartRateBpm`); Cardio-Einheiten verlangen sie. Version 18 kennt
/// die Strecke einer Cardio-Einheit (`trackRecorded`, `elevationGainM`,
/// `elevationLossM`, `splits`, `bestEfforts`, #823); Cardio-Einheiten
/// verlangen sie. Version 19 kennt eigene Intervall-Vorlagen
/// (`CardioTemplate`). Version 20 kennt die Sportart Laufband (`Treadmill`)
/// und die Ø-Steigung (`inclinePercent`, #937); Cardio-Einheiten,
/// Trainingspläne und Trainings verlangen sie. Version 21 kennt die
/// Erholungswerte aus Apple Health (`DailyRecoveryDay`, #1187). Version 22
/// kennt Übungen auf Zeit und Strecke (`duration`, `durationLoaded`, `carry`,
/// Dauer und Strecke eines Satzes, #1189); Trainings und eigene Übungen
/// verlangen sie, und der Katalog liefert neue Typen erst mit ihr. Version 23
/// kennt Pausen und frühere Wochenziele des Rhythmus (`breaks`, `goalHistory`,
/// #1192); der Rhythmus verlangt sie. Version 24 kennt Körpermaße
/// (`BodyMeasurementDay`, #1191). Ältere Versionen beantwortet
/// der Server mit `upgrade_required`, soweit sie eine Ressource nicht kennen.
/// Alle Wege (Sync und Geräteübergabe) nutzen diese eine Konstante, damit
/// keine Registrierung die gespeicherte Version des Geräts zurücksetzt.
const nativeSyncProtocolVersion = 24;
