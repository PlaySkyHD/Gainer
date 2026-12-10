import 'muscles.dart';

/// Punkt der Körperkarte im Raster einer Ansicht (200 × 430).
final class BodyMapPoint {
  const BodyMapPoint(this.x, this.y);

  final double x;
  final double y;
}

/// Kubisches Bézier-Segment: zwei Kontrollpunkte und der Endpunkt.
typedef BodyMapCubic = ({BodyMapPoint c1, BodyMapPoint c2, BodyMapPoint end});

/// Geschlossene Form der Körperkarte.
sealed class BodyMapShape {
  const BodyMapShape();
}

/// Geschlossene Catmull-Rom-Kurve durch alle [points].
final class BodyMapCurve extends BodyMapShape {
  const BodyMapCurve(this.points);

  final List<BodyMapPoint> points;

  /// Startpunkt und je Stützpunkt ein Segment bis zum nächsten.
  List<BodyMapCubic> get segments {
    final n = points.length;
    return [
      for (var i = 0; i < n; i++)
        _segment(
          points[(i - 1 + n) % n],
          points[i],
          points[(i + 1) % n],
          points[(i + 2) % n],
        ),
    ];
  }

  static BodyMapCubic _segment(
    BodyMapPoint p0,
    BodyMapPoint p1,
    BodyMapPoint p2,
    BodyMapPoint p3,
  ) => (
    c1: BodyMapPoint(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6),
    c2: BodyMapPoint(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6),
    end: p2,
  );
}

/// Oval um [center].
final class BodyMapOval extends BodyMapShape {
  const BodyMapOval(this.center, this.width, this.height);

  final BodyMapPoint center;
  final double width;
  final double height;
}

/// Muskelfläche aus einer symmetrischen Form oder einem gespiegelten Paar.
typedef BodyMapLayer = ({Muscle muscle, List<BodyMapShape> shapes});

/// Vorder- oder Rückansicht mit Ebenen von unten nach oben.
final class BodyMapView {
  BodyMapView(this.offsetX, this.isFront, List<BodyMapLayer> layers)
    : layers = List.unmodifiable(layers);

  final double offsetX;
  final bool isFront;
  final List<BodyMapLayer> layers;
}

/// Geometrie der Körperkarte ohne Flutter, damit die App sie zeichnet und
/// `tool/export_body_map.dart` sie für die Teilen-Seite des Servers ausgibt.
/// Stützpunkte gelten für die linke Bildhälfte und werden an x = 100
/// gespiegelt.
abstract final class BodyMapGeometry {
  static const figureWidth = 200.0;
  static const gap = 8.0;
  static const width = figureWidth * 2 + gap;
  static const height = 430.0;

  /// Trennlinien im Bauch der Vorderansicht: Höhen und waagerechte Grenzen.
  static const abdominalLineYs = [146.0, 166.0];
  static const abdominalLineStartX = 84.0;
  static const abdominalLineEndX = 116.0;

  static final views = [
    BodyMapView(0, true, _front),
    BodyMapView(figureWidth + gap, false, _back),
  ];

  /// Körperteile einzeln, weil gespiegelte Formen gegenläufig umlaufen und
  /// sich in einem gemeinsamen Pfad an Überlappungen auslöschen würden.
  static final List<BodyMapShape> silhouette = [
    const BodyMapOval(BodyMapPoint(100, 34), 38, 48),
    _symmetric(_neck),
    _symmetric(_torso),
    for (final part in [
      _upperArm,
      _forearm,
      _hand,
      _thigh,
      _lowerLeg,
      _foot,
    ]) ...[BodyMapCurve(part), BodyMapCurve(_mirror(part))],
  ];

  static const _neck = [
    BodyMapPoint(100, 50),
    BodyMapPoint(90, 52),
    BodyMapPoint(88, 76),
  ];
  static const _torso = [
    BodyMapPoint(100, 70),
    BodyMapPoint(86, 72),
    BodyMapPoint(68, 78),
    BodyMapPoint(56, 86),
    BodyMapPoint(56, 102),
    BodyMapPoint(62, 118),
    BodyMapPoint(66, 142),
    BodyMapPoint(68, 172),
    BodyMapPoint(66, 196),
    BodyMapPoint(70, 212),
    BodyMapPoint(100, 218),
  ];
  static const _upperArm = [
    BodyMapPoint(54, 82),
    BodyMapPoint(62, 94),
    BodyMapPoint(60, 120),
    BodyMapPoint(57, 146),
    BodyMapPoint(48, 154),
    BodyMapPoint(39, 146),
    BodyMapPoint(37, 120),
    BodyMapPoint(40, 96),
    BodyMapPoint(46, 86),
  ];
  static const _forearm = [
    BodyMapPoint(40, 148),
    BodyMapPoint(57, 148),
    BodyMapPoint(56, 168),
    BodyMapPoint(50, 196),
    BodyMapPoint(42, 200),
    BodyMapPoint(33, 188),
    BodyMapPoint(33, 164),
  ];
  static const _hand = [
    BodyMapPoint(36, 196),
    BodyMapPoint(49, 196),
    BodyMapPoint(50, 212),
    BodyMapPoint(44, 226),
    BodyMapPoint(36, 224),
    BodyMapPoint(31, 210),
  ];
  static const _thigh = [
    BodyMapPoint(68, 196),
    BodyMapPoint(99, 206),
    BodyMapPoint(98, 238),
    BodyMapPoint(94, 278),
    BodyMapPoint(90, 300),
    BodyMapPoint(74, 302),
    BodyMapPoint(66, 270),
    BodyMapPoint(62, 230),
  ];
  static const _lowerLeg = [
    BodyMapPoint(72, 296),
    BodyMapPoint(92, 296),
    BodyMapPoint(93, 322),
    BodyMapPoint(89, 362),
    BodyMapPoint(87, 394),
    BodyMapPoint(76, 396),
    BodyMapPoint(70, 360),
    BodyMapPoint(67, 322),
  ];
  static const _foot = [
    BodyMapPoint(74, 392),
    BodyMapPoint(88, 392),
    BodyMapPoint(92, 406),
    BodyMapPoint(86, 414),
    BodyMapPoint(70, 414),
    BodyMapPoint(68, 404),
  ];

  /// Ebenen von unten nach oben; spätere liegen über früheren.
  static final List<BodyMapLayer> _front = [
    (muscle: Muscle.sideDelts, shapes: _pair(_sideDelt)),
    (
      muscle: Muscle.frontDelts,
      shapes: _pair(const [
        BodyMapPoint(59, 84),
        BodyMapPoint(68, 80),
        BodyMapPoint(74, 86),
        BodyMapPoint(70, 100),
        BodyMapPoint(63, 108),
        BodyMapPoint(59, 100),
      ]),
    ),
    (
      muscle: Muscle.chest,
      shapes: _pair(const [
        BodyMapPoint(77, 84),
        BodyMapPoint(97, 86),
        BodyMapPoint(97, 114),
        BodyMapPoint(89, 122),
        BodyMapPoint(78, 120),
        BodyMapPoint(71, 110),
        BodyMapPoint(72, 94),
      ]),
    ),
    (muscle: Muscle.biceps, shapes: _pair(_upperArmMuscle)),
    (muscle: Muscle.forearms, shapes: _pair(_forearmMuscle)),
    (
      muscle: Muscle.abs,
      shapes: _pair(const [
        BodyMapPoint(87, 128),
        BodyMapPoint(97, 128),
        BodyMapPoint(97, 190),
        BodyMapPoint(93, 196),
        BodyMapPoint(87, 188),
        BodyMapPoint(85, 156),
      ]),
    ),
    (
      muscle: Muscle.obliques,
      shapes: _pair(const [
        BodyMapPoint(73, 128),
        BodyMapPoint(82, 130),
        BodyMapPoint(83, 160),
        BodyMapPoint(82, 186),
        BodyMapPoint(76, 182),
        BodyMapPoint(70, 158),
        BodyMapPoint(69, 138),
      ]),
    ),
    (
      muscle: Muscle.quads,
      shapes: _pair(const [
        BodyMapPoint(71, 214),
        BodyMapPoint(88, 216),
        BodyMapPoint(91, 242),
        BodyMapPoint(89, 272),
        BodyMapPoint(84, 290),
        BodyMapPoint(76, 290),
        BodyMapPoint(70, 268),
        BodyMapPoint(67, 238),
      ]),
    ),
    (
      muscle: Muscle.adductors,
      shapes: _pair(const [
        BodyMapPoint(92, 216),
        BodyMapPoint(98, 218),
        BodyMapPoint(97, 238),
        BodyMapPoint(94, 258),
        BodyMapPoint(91, 240),
      ]),
    ),
    (
      muscle: Muscle.calves,
      shapes: _pair(const [
        BodyMapPoint(71, 318),
        BodyMapPoint(78, 314),
        BodyMapPoint(80, 336),
        BodyMapPoint(77, 362),
        BodyMapPoint(72, 360),
        BodyMapPoint(69, 338),
      ]),
    ),
  ];

  /// Ebenen von unten nach oben; spätere liegen über früheren.
  static final List<BodyMapLayer> _back = [
    (
      muscle: Muscle.traps,
      shapes: [
        _symmetric(const [
          BodyMapPoint(100, 62),
          BodyMapPoint(90, 70),
          BodyMapPoint(74, 80),
          BodyMapPoint(68, 86),
          BodyMapPoint(84, 94),
          BodyMapPoint(90, 120),
          BodyMapPoint(96, 140),
          BodyMapPoint(100, 142),
        ]),
      ],
    ),
    (muscle: Muscle.sideDelts, shapes: _pair(_sideDelt)),
    (
      muscle: Muscle.rearDelts,
      shapes: _pair(const [
        BodyMapPoint(59, 86),
        BodyMapPoint(68, 84),
        BodyMapPoint(76, 90),
        BodyMapPoint(72, 102),
        BodyMapPoint(63, 108),
        BodyMapPoint(59, 100),
      ]),
    ),
    (muscle: Muscle.triceps, shapes: _pair(_upperArmMuscle)),
    (muscle: Muscle.forearms, shapes: _pair(_forearmMuscle)),
    (
      muscle: Muscle.lats,
      shapes: _pair(const [
        BodyMapPoint(74, 98),
        BodyMapPoint(84, 102),
        BodyMapPoint(88, 128),
        BodyMapPoint(89, 158),
        BodyMapPoint(84, 178),
        BodyMapPoint(76, 174),
        BodyMapPoint(68, 148),
        BodyMapPoint(64, 118),
        BodyMapPoint(66, 104),
      ]),
    ),
    (
      muscle: Muscle.lowerBack,
      shapes: [
        _symmetric(const [
          BodyMapPoint(100, 148),
          BodyMapPoint(94, 148),
          BodyMapPoint(91, 166),
          BodyMapPoint(92, 188),
          BodyMapPoint(100, 194),
        ]),
      ],
    ),
    (
      muscle: Muscle.glutes,
      shapes: _pair(const [
        BodyMapPoint(74, 198),
        BodyMapPoint(97, 200),
        BodyMapPoint(99, 222),
        BodyMapPoint(94, 240),
        BodyMapPoint(80, 242),
        BodyMapPoint(70, 228),
        BodyMapPoint(68, 210),
      ]),
    ),
    (
      muscle: Muscle.hamstrings,
      shapes: _pair(const [
        BodyMapPoint(70, 250),
        BodyMapPoint(94, 250),
        BodyMapPoint(95, 276),
        BodyMapPoint(90, 294),
        BodyMapPoint(78, 296),
        BodyMapPoint(70, 282),
        BodyMapPoint(67, 264),
      ]),
    ),
    (
      muscle: Muscle.calves,
      shapes: _pair(const [
        BodyMapPoint(71, 318),
        BodyMapPoint(89, 316),
        BodyMapPoint(91, 340),
        BodyMapPoint(86, 366),
        BodyMapPoint(77, 368),
        BodyMapPoint(69, 346),
      ]),
    ),
    // Rotatorenmanschette (Infraspinatus auf dem Schulterblatt): zuletzt,
    // damit sie über Trapez und Latissimus liegt.
    (
      muscle: Muscle.rotatorCuff,
      shapes: _pair(const [
        BodyMapPoint(74, 97),
        BodyMapPoint(81, 95),
        BodyMapPoint(86, 101),
        BodyMapPoint(85, 111),
        BodyMapPoint(79, 116),
        BodyMapPoint(74, 111),
        BodyMapPoint(73, 103),
      ]),
    ),
  ];

  static const _sideDelt = [
    BodyMapPoint(46, 90),
    BodyMapPoint(54, 84),
    BodyMapPoint(58, 90),
    BodyMapPoint(56, 104),
    BodyMapPoint(50, 112),
    BodyMapPoint(43, 106),
    BodyMapPoint(42, 96),
  ];
  static const _upperArmMuscle = [
    BodyMapPoint(44, 116),
    BodyMapPoint(54, 114),
    BodyMapPoint(57, 126),
    BodyMapPoint(55, 142),
    BodyMapPoint(48, 148),
    BodyMapPoint(41, 140),
    BodyMapPoint(40, 126),
  ];
  static const _forearmMuscle = [
    BodyMapPoint(38, 156),
    BodyMapPoint(52, 156),
    BodyMapPoint(52, 170),
    BodyMapPoint(48, 190),
    BodyMapPoint(42, 192),
    BodyMapPoint(36, 182),
    BodyMapPoint(35, 166),
  ];

  /// Linke Form und ihr Spiegelbild.
  static List<BodyMapShape> _pair(List<BodyMapPoint> left) => [
    BodyMapCurve(left),
    BodyMapCurve(_mirror(left)),
  ];

  /// Eine Form aus der linken Hälfte (von der Mitte oben bis zur Mitte unten)
  /// und ihrem Spiegelbild.
  static BodyMapCurve _symmetric(List<BodyMapPoint> leftHalf) => BodyMapCurve([
    ...leftHalf,
    ..._mirror([
      for (final point in leftHalf.reversed)
        if (point.x != figureWidth / 2) point,
    ]),
  ]);

  static List<BodyMapPoint> _mirror(List<BodyMapPoint> points) => [
    for (final point in points) BodyMapPoint(figureWidth - point.x, point.y),
  ];
}
