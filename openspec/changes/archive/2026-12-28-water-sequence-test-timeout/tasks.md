# Tasks

- [x] 1.1 Beiden Tests „neuer Wassertag …: jede Folge ergibt …“ ein Zeitlimit von 2 Minuten geben. Prüfung: `git grep -c 'Timeout(Duration(minutes: 2))' -- apps/mobile/test/data/sync/foreign_change_merge_test.dart` ergibt 2, `flutter test test/data/sync/foreign_change_merge_test.dart` ist grün, und der Diff der Testdatei enthält nur die `timeout`-Argumente und Formatierung.
