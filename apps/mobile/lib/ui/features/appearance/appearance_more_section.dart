import 'package:flutter/cupertino.dart';

import '../../../data/services/appearance/appearance_controller.dart';
import '../../core/components/components.dart';
import 'appearance_scope.dart';
import 'appearance_screen.dart';
import 'appearance_texts.dart';

/// Gruppe „App“ in Mehr (Spec 8.3, 9.6): Zeile „Darstellung“ mit der
/// aktuellen Wahl als Wert; bei großer Schrift steht der Wert unter dem
/// Titel. Öffnet die Seite „Darstellung“ per `Navigator.push`, denn sie hat
/// keinen Einstieg von außen.
///
/// Ohne `GainerMobileApp` darüber (einzelne Screens in Tests und
/// Screenshots) gilt eine Wahl nur im Speicher dieser Gruppe.
class AppearanceMoreSection extends StatefulWidget {
  const AppearanceMoreSection({super.key});

  @override
  State<AppearanceMoreSection> createState() => _AppearanceMoreSectionState();
}

class _AppearanceMoreSectionState extends State<AppearanceMoreSection> {
  AppearanceController? _fallback;

  @override
  void dispose() {
    _fallback?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller =
        AppearanceScope.maybeOf(context) ??
        (_fallback ??= AppearanceController.inMemory());
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => GainerGroupedSection(
        header: 'App',
        children: [
          GainerListRow(
            key: const ValueKey('more-appearance'),
            title: 'Darstellung',
            leadingIcon: CupertinoIcons.circle_lefthalf_fill,
            value: appearanceSummary(controller.value),
            showChevron: true,
            onTap: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => AppearanceScreen(controller: controller),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
