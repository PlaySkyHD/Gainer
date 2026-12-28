import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';

/// Einfache eigene Zeichnung eines Vergleichsobjekts in einem Feld von
/// 200 × 120 Einheiten: Körper in [ink], Einzelheiten in [paper].
class YearObjectPainter extends CustomPainter {
  const YearObjectPainter({
    required this.object,
    required this.ink,
    required this.paper,
  });

  final YearVolumeObject object;
  final Color ink;
  final Color paper;

  static const viewBox = Size(200, 120);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / viewBox.width,
      size.height / viewBox.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - viewBox.width * scale) / 2,
        (size.height - viewBox.height * scale) / 2,
      )
      ..scale(scale);
    switch (object) {
      case YearVolumeObject.elephant:
        _elephant(canvas);
      case YearVolumeObject.blueWhale:
        _whale(canvas);
      case YearVolumeObject.spaceStation:
        _station(canvas);
      case YearVolumeObject.eiffelTower:
        _tower(canvas);
    }
    canvas.restore();
  }

  Paint get _fill => Paint()..color = ink;

  Paint _stroke(double width, [Color? color]) => Paint()
    ..color = color ?? ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  void _elephant(Canvas canvas) {
    canvas.drawOval(const Rect.fromLTRB(28, 22, 132, 88), _fill);
    for (final left in [38.0, 60.0, 90.0, 110.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(left, 66, left + 17, 114, const Radius.circular(5)),
        _fill,
      );
    }
    canvas
      ..drawCircle(const Offset(142, 46), 25, _fill)
      ..drawPath(
        Path()
          ..moveTo(158, 48)
          ..cubicTo(176, 60, 166, 88, 172, 104)
          ..quadraticBezierTo(176, 112, 184, 106),
        _stroke(11),
      )
      ..drawPath(
        Path()
          ..moveTo(30, 46)
          ..quadraticBezierTo(16, 56, 20, 76),
        _stroke(4),
      )
      ..drawOval(const Rect.fromLTRB(112, 26, 140, 68), _stroke(3, paper))
      ..drawCircle(const Offset(152, 40), 2.6, Paint()..color = paper);
  }

  void _whale(Canvas canvas) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(190, 66)
          ..cubicTo(186, 38, 140, 30, 104, 36)
          ..cubicTo(70, 42, 48, 58, 30, 54)
          ..cubicTo(26, 42, 16, 34, 6, 34)
          ..cubicTo(8, 46, 12, 54, 20, 60)
          ..cubicTo(14, 66, 10, 74, 10, 84)
          ..cubicTo(22, 82, 32, 74, 36, 66)
          ..cubicTo(58, 84, 96, 98, 134, 94)
          ..cubicTo(166, 92, 190, 84, 190, 66)
          ..close(),
        _fill,
      )
      ..drawPath(
        Path()
          ..moveTo(116, 88)
          ..quadraticBezierTo(104, 108, 88, 112)
          ..quadraticBezierTo(90, 96, 98, 86)
          ..close(),
        _fill,
      )
      ..drawPath(
        Path()
          ..moveTo(188, 70)
          ..quadraticBezierTo(166, 78, 142, 74),
        _stroke(2.5, paper),
      )
      ..drawCircle(const Offset(150, 62), 2.8, Paint()..color = paper)
      ..drawPath(
        Path()
          ..moveTo(150, 28)
          ..quadraticBezierTo(148, 14, 138, 10)
          ..moveTo(150, 28)
          ..quadraticBezierTo(152, 14, 162, 10),
        _stroke(4),
      );
  }

  void _station(Canvas canvas) {
    canvas.drawRect(const Rect.fromLTRB(12, 57, 188, 63), _fill);
    for (final left in [12.0, 40.0, 138.0, 166.0]) {
      for (final top in [8.0, 68.0]) {
        final panel = Rect.fromLTWH(left, top, 22, 44);
        canvas.drawRect(panel, _fill);
        canvas.drawLine(
          panel.topCenter,
          panel.bottomCenter,
          _stroke(1.5, paper),
        );
        for (var line = 1; line < 4; line++) {
          final y = top + line * 11;
          canvas.drawLine(
            Offset(left, y),
            Offset(left + 22, y),
            _stroke(1.5, paper),
          );
        }
      }
    }
    for (final module in const [
      Rect.fromLTRB(90, 18, 110, 52),
      Rect.fromLTRB(86, 48, 114, 74),
      Rect.fromLTRB(90, 72, 110, 104),
      Rect.fromLTRB(72, 76, 128, 90),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(module, const Radius.circular(5)),
        _fill,
      );
    }
  }

  void _tower(Canvas canvas) {
    canvas.drawPath(
      Path()
        ..moveTo(99, 2)
        ..lineTo(101, 2)
        ..cubicTo(103, 48, 112, 88, 136, 116)
        ..lineTo(118, 116)
        ..quadraticBezierTo(100, 84, 82, 116)
        ..lineTo(64, 116)
        ..cubicTo(88, 88, 97, 48, 99, 2)
        ..close(),
      _fill,
    );
    for (final bar in const [
      Rect.fromLTRB(76, 84, 124, 89),
      Rect.fromLTRB(87, 56, 113, 60),
      Rect.fromLTRB(94, 18, 106, 21),
    ]) {
      canvas.drawRect(bar, _fill);
    }
    canvas.drawPath(
      Path()
        ..moveTo(100, 62)
        ..lineTo(94, 80)
        ..lineTo(106, 80)
        ..close(),
      Paint()..color = paper,
    );
  }

  @override
  bool shouldRepaint(YearObjectPainter old) =>
      old.object != object || old.ink != ink || old.paper != paper;
}
