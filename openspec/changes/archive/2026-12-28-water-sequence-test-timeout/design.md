# Design

Beide Aufrufer von `expectEverySequence` erhalten `timeout: const Timeout(Duration(minutes: 2))`, wie der Folgentest in `progress_photo_store_test.dart`. Der Fehler hängt von der Last ab; einen deterministischen roten Test gibt es nicht.

Verworfen: weniger Folgen, weil Abdeckung verloren ginge, und ein höheres Limit für alle Tests, weil es hängende Tests verdeckt.
