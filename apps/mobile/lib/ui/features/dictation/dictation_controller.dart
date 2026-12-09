import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../data/services/platform/platform_ports.dart';

/// Schreibt ein Diktat live in ein Textfeld, etwa die Beschreibung der
/// Mahlzeiten-Schätzung oder des Feedbacks. Vorhandener Text bleibt stehen,
/// das Diktat wird angehängt.
class DictationController extends ChangeNotifier {
  DictationController({
    required this.platform,
    required this.text,
    this.localeId = 'de-DE',
    this.pollInterval = const Duration(milliseconds: 150),
    this.failedMessage = 'Das Diktat hat nichts erkannt. Versuche es erneut oder tippe den Text ein.',
    this.maxLength,
  });

  final DictationPlatform platform;
  final TextEditingController text;
  final String localeId;
  final Duration pollInterval;

  /// Hinweis, wenn die Erkennung scheitert; nennt, was der Nutzer eintippt.
  final String failedMessage;

  /// Obergrenze des Feldes in UTF-16-Einheiten wie auf dem Server; längeres
  /// Diktat wird an einer Zeichengrenze abgeschnitten.
  final int? maxLength;

  bool isListening = false;
  bool isStarting = false;
  String? message;
  String _prefix = '';
  Timer? _poll;
  bool _reading = false;
  bool _disposed = false;
  bool _cancelRequested = false;
  Completer<void>? _done;

  Future<void> toggle() => isListening ? stop() : start();

  Future<void> start() async {
    if (isListening || isStarting) return;
    final starting = _starting = Completer<void>();
    try {
      await _start();
    } finally {
      if (identical(_starting, starting)) _starting = null;
      starting.complete();
    }
  }

  /// Ob das letzte Diktat wegen [maxLength] gekürzt oder verworfen wurde.
  bool _cut = false;

  /// Hinweis nach einem Diktat, das nicht mehr ganz ins Feld passte.
  static const cutMessage =
      'Die Höchstlänge ist erreicht. Das Diktat wurde gekürzt.';

  /// Läuft, solange [start] auf die Plattform wartet.
  Completer<void>? _starting;

  Future<void> _start() async {
    isStarting = true;
    _cancelRequested = false;
    message = null;
    _cut = false;
    _prefix = text.text.trim();
    _notify();
    DictationState state;
    try {
      state = await platform.startDictation(localeId: localeId);
    } catch (_) {
      state = const DictationState(
        status: DictationStatus.failed,
        transcript: '',
      );
    }
    isStarting = false;
    if (_disposed || _cancelRequested) {
      _cancelRequested = false;
      if (state.status == DictationStatus.listening) {
        unawaited(platform.cancelDictation().catchError((Object _) {}));
      }
      _notify();
      return;
    }
    if (state.status != DictationStatus.listening) {
      message = _messageFor(state.status, failedMessage);
      _notify();
      return;
    }
    isListening = true;
    _done = Completer<void>();
    _notify();
    _poll = Timer.periodic(pollInterval, (_) => _read());
  }

  /// Beendet die Aufnahme; der endgültige Text kommt mit dem nächsten Abruf.
  Future<void> stop() async {
    if (!isListening) return;
    try {
      await platform.stopDictation();
    } catch (_) {
      _finish(DictationStatus.failed);
    }
  }

  /// Beendet ein laufendes Diktat und wartet kurz auf den endgültigen Text.
  /// Startet das Diktat gerade noch, bricht [finish] den Start ab und wartet
  /// auf dessen Ende; danach schreibt kein Diktat mehr in das Feld.
  Future<void> finish({Duration timeout = const Duration(seconds: 2)}) async {
    final starting = _starting;
    if (isStarting && starting != null) {
      _cancelRequested = true;
      await starting.future;
      return;
    }
    final done = _done;
    if (!isListening || done == null) return;
    await stop();
    await done.future.timeout(timeout, onTimeout: () {});
  }

  /// Bricht ein laufendes Diktat ab, ohne den Text weiter zu ändern.
  void cancel() {
    if (isStarting) {
      // Das Mikrofon geht erst nach der Antwort von startDictation an;
      // start() bricht dann selbst ab.
      _cancelRequested = true;
      return;
    }
    if (!isListening) return;
    unawaited(platform.cancelDictation().catchError((Object _) {}));
    _finish(DictationStatus.idle);
  }

  Future<void> _read() async {
    if (_reading || !isListening) return;
    _reading = true;
    try {
      final state = await platform.readDictation();
      if (_disposed || !isListening) return;
      _apply(state.transcript);
      if (state.status != DictationStatus.listening) _finish(state.status);
    } catch (_) {
      if (!_disposed) _finish(DictationStatus.failed);
    } finally {
      _reading = false;
    }
  }

  void _apply(String transcript) {
    var spoken = transcript.trim();
    if (maxLength case final limit?) {
      // Gekürzt wird nur das Diktat; getippter Text bleibt immer stehen.
      final room = limit - _prefix.length - (_prefix.isEmpty ? 0 : 1);
      final kept = room > 0 ? limitUtf16Length(spoken, room) : '';
      _cut = kept.length < spoken.length;
      spoken = kept;
    }
    final value = [_prefix, spoken].where((part) => part.isNotEmpty).join(' ');
    if (value == text.text) return;
    text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _finish(DictationStatus status) {
    _poll?.cancel();
    _poll = null;
    isListening = false;
    message = switch (status) {
      DictationStatus.failed => failedMessage,
      _ when _cut => cutMessage,
      _ => null,
    };
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
    _notify();
  }

  static String? _messageFor(DictationStatus status, String failed) =>
      switch (status) {
        DictationStatus.denied => 'Erlaube Mikrofon und Spracherkennung in den iOS-Einstellungen, um zu diktieren.',
        DictationStatus.unavailable => 'Diktat auf dem Gerät ist für Deutsch gerade nicht verfügbar. Prüfe unter Einstellungen › Allgemein › Tastatur, ob Diktieren und Deutsch geladen sind.',
        DictationStatus.failed => failed,
        _ => null,
      };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    if (isListening) unawaited(platform.cancelDictation());
    super.dispose();
  }
}

/// Kürzt [text] auf höchstens [limit] UTF-16-Einheiten, ohne ein Zeichen
/// (Graphem, etwa ein Emoji) zu zerteilen.
String limitUtf16Length(String text, int limit) {
  if (text.length <= limit) return text;
  final kept = StringBuffer();
  for (final character in text.characters) {
    if (kept.length + character.length > limit) break;
    kept.write(character);
  }
  return kept.toString();
}
