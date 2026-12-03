import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_harness.dart';

/// Szenarien für den Bereich Essen.
final nutritionScenarios = <ScreenshotScenario>[
  ScreenshotScenario('nutrition', 'Tab Essen oben: Tagesziel und Mahlzeiten', (
    d,
  ) async {
    await d.tab('Essen');
  }),
  ScreenshotScenario('nutrition-lower', 'Tab Essen weiter unten', (d) async {
    await d.tab('Essen');
    await d.scrollBy(650);
  }),
  ScreenshotScenario('nutrition-add', 'Sheet Hinzufügen (Auswahl)', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
  }),
  ScreenshotScenario(
    'nutrition-add-lower',
    'Sheet Hinzufügen bis unten gescrollt',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      await d.scrollBy(600);
    },
  ),
  ScreenshotScenario('nutrition-search', 'Lebensmittel suchen mit Treffern', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-search');
    await d.enterText(
      find.byKey(const ValueKey('nutrition-entry-search')),
      'Hafer',
    );
    await d.tester.pump(const Duration(seconds: 1));
    await d.settle();
  }),
  ScreenshotScenario(
    'nutrition-add-multiple',
    'Hinzufügen mit „Mehrere hinzufügen“ an (langes Drücken auf „+“): '
        '„Fertig“ gefüllt im Kopf, Zuletzt-Einträge mit „+“',
    (d) async {
      await d.tab('Essen');
      await d.longPressKey('nutrition-add-food');
      await d.tapText('Mehrere hinzufügen');
    },
  ),
  ScreenshotScenario('nutrition-amount', 'Menge nach Wahl aus der Suche', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-search');
    await d.enterText(
      find.byKey(const ValueKey('nutrition-entry-search')),
      'Hafer',
    );
    await d.tester.pump(const Duration(seconds: 1));
    await d.settle();
    await d.tapText('Hafer Flocken');
  }),
  ScreenshotScenario(
    'nutrition-amount-pieces',
    'Menge in Stück für ein zuletzt verwendetes Lebensmittel',
    (d) async {
      await d.tab('Essen');
      // Über das Frühstück, damit Hühnerei unabhängig von der Uhrzeit unter
      // „Zuletzt verwendet“ steht; gestern in Gramm erfasst, also auf Stück
      // umschalten.
      await d.scrollToKey('meal-add-breakfast');
      await d.tapKey('meal-add-breakfast');
      await d.tapKey('nutrition-recent-Hühnerei');
      await d.tapText('Stück');
    },
  ),
  ScreenshotScenario(
    'nutrition-manual-pieces',
    'Manuell erfassen mit Menge in Stück',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      await d.tapKey('nutrition-mode-manual');
      await d.tapKey('nutrition-piece-toggle');
      await d.enterText(
        find.byKey(const ValueKey('nutrition-piece-grams')),
        '60',
      );
    },
  ),
  ScreenshotScenario('nutrition-recent', 'Zuletzt verwendet', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-recent');
  }),
  ScreenshotScenario(
    'nutrition-saved-meals',
    'Gespeicherte Gerichte: „+“ rechts fügt in Standardportion hinzu, '
        'langes Drücken bietet Bearbeiten',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      // Bei großer Schrift steht die Zeile weiter unten.
      await d.scrollToKey('nutrition-mode-meals');
      await d.tapKey('nutrition-mode-meals');
    },
  ),
  ScreenshotScenario(
    'nutrition-r5-saved-meal-added',
    'Nach „+“ bei Overnight Oats: Sheet geschlossen, Bestätigung mit '
        '„Rückgängig“',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      await d.scrollToKey('nutrition-mode-meals');
      await d.tapKey('nutrition-mode-meals');
      await d.tapKey('reusable-meal-add-Overnight Oats');
    },
  ),
  ScreenshotScenario('nutrition-manual', 'Manuell erfassen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-manual');
  }),
  ScreenshotScenario('nutrition-estimate', 'Mahlzeit mit KI schätzen', (
    d,
  ) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    await d.tapKey('nutrition-mode-estimate');
  }),
  ScreenshotScenario('nutrition-salt', 'Salz hinzufügen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-add-food');
    // Bei großer Schrift steht die Zeile weiter unten.
    await d.scrollToKey('nutrition-mode-salt');
    await d.tapKey('nutrition-mode-salt');
  }),
  ScreenshotScenario('nutrition-entry', 'Eintrag bearbeiten', (d) async {
    await d.tab('Essen');
    await d.scrollToKey('nutrition-entry-food-entry-1');
    await d.tapKey('nutrition-entry-food-entry-1');
  }),
  ScreenshotScenario('nutrition-targets', 'Ernährungsziele', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-target-card');
  }),
  ScreenshotScenario('nutrition-menu', 'Menü „Mehr“ im Essen-Tab', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-more-menu');
  }),
  ScreenshotScenario('nutrition-planning', 'Gerichte und Vorlagen', (d) async {
    await d.tab('Essen');
    await d.tapKey('nutrition-more-menu');
    await d.tapText('Gerichte und Vorlagen verwalten');
  }),
  ScreenshotScenario(
    'nutrition-water-menu',
    'Menü im Essen-Tab nach dem Einschalten: „Wasser erfassen“ mit Haken '
        '(keine Einstellungsseite mehr)',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-more-menu');
      await d.tapKey('nutrition-menu-water');
      await d.tapKey('nutrition-more-menu');
    },
  ),
  ScreenshotScenario(
    'nutrition-water-sheet',
    'Sheet „Wasser“: Tagesmenge korrigieren und Tagesziel setzen',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-more-menu');
      await d.tapKey('nutrition-menu-water');
      await d.scrollToKey('nutrition-water-amount');
      await d.tapKey('nutrition-water-amount');
    },
  ),
  ScreenshotScenario('nutrition-averages', 'Durchschnitte', (d) async {
    await d.tab('Essen');
    await d.scrollToKey('nutrition-averages-entry');
    await d.tapKey('nutrition-averages-entry');
  }),
  ScreenshotScenario(
    'nutrition-day-picker',
    'Tag im Ernährungstagebuch wählen',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-date-pill');
    },
  ),
  ScreenshotScenario(
    'nutrition-amount-lunch',
    'Mengenschritt für das Mittagessen: der Knopf nennt die Mahlzeit',
    (d) async {
      await d.tab('Essen');
      // „+“ im Kopf des Mittagessens wählt die Mahlzeit vor.
      await d.scrollToKey('meal-add-lunch');
      await d.tapKey('meal-add-lunch');
      await d.tapKey('nutrition-recent-Brokkoli');
    },
  ),
  ScreenshotScenario(
    'nutrition-template-save',
    'Heute als Vorlage speichern aus „Gerichte und Vorlagen“',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-more-menu');
      await d.tapText('Gerichte und Vorlagen verwalten');
      await d.tapKey('day-template-save');
    },
  ),
  ScreenshotScenario(
    'nutrition-planning-templates',
    'Gerichte und Vorlagen mit einer gespeicherten Tagesvorlage',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-more-menu');
      await d.tapText('Gerichte und Vorlagen verwalten');
      await d.tapKey('day-template-save');
      await d.enterText(
        find.byKey(const ValueKey('template-name')),
        'Trainingstag',
      );
      await d.tapKey('template-kind-training');
      await d.tapKey('template-save');
    },
  ),
  ScreenshotScenario(
    'energy-calculator-sources',
    'Kalorienrechner mit aufgeklappten Quellen',
    (d) async {
      await d.tab('Check-in');
      await d.scrollToKey('body-calculate-energy');
      await d.tapKey('body-calculate-energy');
      await d.scrollToKey('energy-sources');
      await d.tapKey('energy-sources');
      await d.scrollToKey('energy-sources-list');
    },
  ),
  ScreenshotScenario(
    'nutrition-u-copy-meal',
    'Leeres Abendessen heute mit „Wie gestern“ (Lachsfilet)',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-copy-dinner');
    },
  ),
  ScreenshotScenario(
    'nutrition-u-copy-meal-done',
    'Abendessen nach „Übernehmen“: Einträge in der Karte, Bestätigung mit '
        '„Rückgängig“',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-copy-dinner');
      await d.tapKey('nutrition-copy-meal');
    },
  ),
  ScreenshotScenario(
    'nutrition-u-add-snacks',
    'Hinzufügen für Snacks: Snacks zuerst, mit gewohnter Menge und kcal; '
        '„+“ rechts trägt genau diese Menge mit einem Tipp ein',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-add-snacks');
      await d.tapKey('meal-add-snacks');
    },
  ),
  ScreenshotScenario(
    'nutrition-u-amount-recent',
    'Mengenschritt aus „Zuletzt verwendet“: 250 g vorbelegt, mit Protein',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-add-snacks');
      await d.tapKey('meal-add-snacks');
      await d.tapKey('nutrition-recent-Skyr natur');
    },
  ),
  ScreenshotScenario(
    'nutrition-u-amount-manual',
    'Manuell erfasstes Lebensmittel erneut: gewohnte Menge, ohne Quelle',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-add-breakfast');
      await d.tapKey('meal-add-breakfast');
      await d.tapKey('nutrition-recent-Haferflocken mit Joghurt');
    },
  ),
  ScreenshotScenario(
    'nutrition-r3-quick-added',
    'Nach „+“ bei Skyr natur in „Zuletzt verwendet“: Sheet geschlossen, '
        'Eintrag in den Snacks, Bestätigung nennt Menge und Mahlzeit und '
        'bietet „Rückgängig“',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-add-snacks');
      await d.tapKey('meal-add-snacks');
      await d.tapKey('nutrition-recent-add-Skyr natur');
    },
  ),
  ScreenshotScenario(
    'nutrition-r3-multiple-added',
    '„Mehrere hinzufügen“ für Snacks nach „+“ bei Banane: Sheet bleibt offen, '
        'Bestätigung mit „Rückgängig“ unter dem Kopf, „Fertig“ im Kopf',
    (d) async {
      await d.tab('Essen');
      await d.scrollToKey('meal-add-snacks');
      await d.longPressKey('meal-add-snacks');
      await d.tapText('Mehrere hinzufügen');
      // Direkt tippen: Das Sheet steht oben, ohne vorheriges Scrollen.
      await d.tester.tap(
        find.byKey(const ValueKey('nutrition-recent-add-Banane')),
      );
      await d.settle();
    },
  ),
  ScreenshotScenario(
    'nutrition-r5-empty-day',
    'Tag ohne Einträge: Mahlzeitköpfe mit „+“, ohne Zeile „Hinzufügen“ '
        'und ohne leere Karten',
    (d) async {
      await d.tab('Essen');
      for (var day = 0; day < 4; day++) {
        await d.tapSemantics('Vorheriger Tag');
      }
      await d.scrollToKey('meal-add-snacks');
    },
  ),
  ScreenshotScenario(
    'nutrition-r3-add-lower',
    'Hinzufügen bis unten: Gerichte, Salz, dann der Schalter '
        '„Mehrere hinzufügen“',
    (d) async {
      await d.tab('Essen');
      await d.tapKey('nutrition-add-food');
      await d.scrollToKey('nutrition-add-several');
    },
  ),
];
