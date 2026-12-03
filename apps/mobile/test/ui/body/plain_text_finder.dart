import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Findet einen `Text`, dessen Inhalt ohne geschützte Leerzeichen und
/// Wortverbinder [text] ist; der Ziel-Fortschritt hält „−0,29 kg/Woche“ so
/// zusammen.
Finder findPlainText(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      widget.data?.replaceAll('\u00A0', ' ').replaceAll('\u2060', '') == text,
  description: 'Text „$text“ (ohne Umbruchschutz)',
);
