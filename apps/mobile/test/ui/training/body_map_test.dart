import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/muscles.dart';
import 'package:gainer_mobile/ui/features/training/body_map.dart';

import 'training_test_support.dart';

/// Punkte in Kartenkoordinaten (Maßstab 1), an denen sich Flächen
/// überlappen. Die Rückansicht beginnt bei [bodyMapBackOffset].
const _shoulderBlade = Offset(bodyMapBackOffset + 80, 105);
const _chestOverFrontDelt = Offset(72, 94);
const _latsOverRearDelt = Offset(bodyMapBackOffset + 65, 107);
const _rearDeltOverTraps = Offset(bodyMapBackOffset + 68, 84);

void main() {
  test('overlapping layers are listed from top to bottom', () {
    expect(bodyMapMusclesAt(_shoulderBlade), [Muscle.rotatorCuff, Muscle.lats]);
    expect(bodyMapMusclesAt(_chestOverFrontDelt), [
      Muscle.chest,
      Muscle.frontDelts,
    ]);
    expect(bodyMapMusclesAt(_latsOverRearDelt), [
      Muscle.lats,
      Muscle.rearDelts,
    ]);
    expect(bodyMapMusclesAt(_rearDeltOverTraps), [
      Muscle.rearDelts,
      Muscle.traps,
    ]);
  });

  testWidgets('a tap hits the topmost layer', (tester) async {
    final tapped = <Muscle>[];
    await tester.pumpWidget(
      trainingTestApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.fromSize(
            size: bodyMapSize,
            child: BodyMap(fills: const {}, onMuscleTap: tapped.add),
          ),
        ),
      ),
    );
    final origin = tester.getTopLeft(find.byType(BodyMap));
    expect(tester.getSize(find.byType(BodyMap)), bodyMapSize);

    for (final point in [
      _shoulderBlade,
      _chestOverFrontDelt,
      _latsOverRearDelt,
      _rearDeltOverTraps,
    ]) {
      await tester.tapAt(origin + point);
    }

    expect(tapped, [
      Muscle.rotatorCuff,
      Muscle.chest,
      Muscle.lats,
      Muscle.rearDelts,
    ]);
  });
}
