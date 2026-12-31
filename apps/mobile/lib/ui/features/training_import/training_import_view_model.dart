import 'package:flutter/foundation.dart';

import '../../../data/repositories/privacy/ai_consent_repository.dart';
import '../../../data/repositories/training/training_import_repository.dart';
import '../../../data/services/platform/platform_ports.dart';
import '../../../domain/models/training/training_import_draft.dart';

/// Warum das Auslesen kein Ergebnis hat.
enum TrainingImportFailure { failed, noTraining, limitReached }

/// Bildauswahl und Auslesen. Der Entwurf geht danach an die Prüfung; die
/// Bilder bleiben für einen neuen Versuch gewählt.
class TrainingImportViewModel extends ChangeNotifier {
  TrainingImportViewModel(this.repository);

  final TrainingImportRepository repository;

  List<CapturedImage> _images = const [];
  TrainingImportFailure? _failure;
  int _unreadable = 0;
  bool _choosing = false;
  bool _disposed = false;

  /// Zählt Leseläufe; ein abgebrochener Lauf meldet nichts mehr.
  int _run = 0;
  bool _reading = false;

  List<CapturedImage> get images => _images;
  TrainingImportFailure? get failure => _failure;

  /// Zählt Fehlversuche, damit derselbe Fehler erneut angesagt wird.
  int failures = 0;

  /// Bilder der letzten Auswahl, die sich nicht laden ließen.
  int get unreadable => _unreadable;
  bool get isReading => _reading;

  /// Die Auswahl ist offen, oder iOS lädt gewählte Bilder noch, etwa aus
  /// iCloud.
  bool get isChoosing => _choosing;
  bool get online => repository.online;
  int? get remainingToday => repository.remainingToday;
  bool get canAdd => _images.length < maxImportScreenshots;
  bool get canRead =>
      _images.isNotEmpty &&
      online &&
      !_reading &&
      !_choosing &&
      remainingToday != 0;

  /// Ergänzt Bilder bis zur Höchstzahl.
  Future<void> addImages() => _choose(replace: false);

  /// Ersetzt die Auswahl für „Andere Bilder wählen“. Ohne neues Bild, etwa
  /// nach einem Abbruch, bleibt die bisherige.
  Future<void> replaceImages() => _choose(replace: true);

  Future<void> _choose({required bool replace}) async {
    // Nach dem Warten neu gelesen: Der Nutzer kann inzwischen Bilder entfernen.
    List<CapturedImage> kept() => replace ? const [] : _images;
    if (_choosing || kept().length >= maxImportScreenshots) return;
    _choosing = true;
    _notify();
    try {
      final picked = await repository.chooseImages(
        maxImportScreenshots - kept().length,
      );
      if (picked.images.isEmpty && picked.unreadable == 0) return;
      _unreadable = picked.unreadable;
      if (picked.images.isEmpty) return;
      _images = [...kept(), ...picked.images];
      _failure = null;
    } on Object {
      _unreadable = 1;
    } finally {
      _choosing = false;
      _notify();
    }
  }

  void removeImage(int index) {
    _images = [..._images]..removeAt(index);
    _failure = null;
    _unreadable = 0;
    _notify();
  }

  /// Liest die Bilder aus. Liefert `null` bei Fehler oder nach [cancel]. Fehlt
  /// dem Server die KI-Zustimmung, fragt [renewConsent] einmal nach.
  Future<TrainingImportDraft?> read({
    required Future<bool> Function() renewConsent,
  }) async {
    if (!canRead) return null;
    final run = ++_run;
    _reading = true;
    _failure = null;
    _unreadable = 0;
    _notify();
    try {
      final draft = await _read(run, renewConsent);
      return run == _run && !_disposed ? draft : null;
    } on Object catch (error) {
      if (run == _run) {
        failures++;
        _failure = _failureOf(error);
      }
      return null;
    } finally {
      if (run == _run) {
        _reading = false;
        _notify();
      }
    }
  }

  Future<TrainingImportDraft?> _read(
    int run,
    Future<bool> Function() renewConsent,
  ) async {
    try {
      return await repository.read(_images);
    } on Object catch (error) {
      if (!isAiConsentRequired(error)) rethrow;
      if (run != _run || _disposed || !await renewConsent()) return null;
      return run == _run ? await repository.read(_images) : null;
    }
  }

  static TrainingImportFailure _failureOf(Object error) => switch (error) {
    _ when isImportLimitReached(error) => TrainingImportFailure.limitReached,
    _ when isNoTrainingFound(error) => TrainingImportFailure.noTraining,
    _ => TrainingImportFailure.failed,
  };

  /// Beendet das Warten; ein spätes Ergebnis erscheint nicht.
  void cancel() {
    if (!_reading) return;
    _run++;
    _reading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _run++;
    super.dispose();
  }
}
