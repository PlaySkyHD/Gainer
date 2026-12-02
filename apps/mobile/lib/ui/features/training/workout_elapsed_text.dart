import 'dart:async';

import 'package:flutter/cupertino.dart';

import 'training_format.dart';

/// Laufzeit eines aktiven Trainings, sekundengenau wie in der kompakten
/// Leiste. Die Uhr ist einstellbar, damit Tests und Vorschauen eine feste
/// Zeit zeigen. Der Stil kommt vom umgebenden `DefaultTextStyle`.
class WorkoutElapsedText extends StatefulWidget {
  const WorkoutElapsedText({
    required this.startedAtUtc,
    this.now = _systemNow,
    this.prefix = '',
    super.key,
  });

  final DateTime startedAtUtc;
  final DateTime Function() now;

  /// Steht vor der Zeit, etwa „Trainingszeit “.
  final String prefix;

  static DateTime _systemNow() => DateTime.now();

  @override
  State<WorkoutElapsedText> createState() => _WorkoutElapsedTextState();
}

class _WorkoutElapsedTextState extends State<WorkoutElapsedText> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = formatElapsed(
      widget.now().toUtc().difference(widget.startedAtUtc),
    );
    return Semantics(
      label: 'Trainingszeit $time',
      excludeSemantics: true,
      child: Text('${widget.prefix}$time'),
    );
  }
}
