import 'training_plan_model.dart';
import 'workout_model.dart';

/// Übung eines Startplans: ID und Name im Übungskatalog des Servers
/// (`exercise-catalog.v3.json`) und der Kurzname für die Vorschau.
enum StarterExercise {
  squat(
    '07859f08-0fa6-5da4-882f-f5db0a7c310d',
    'Kniebeugen',
    'Kniebeugen (Langhantel)',
  ),
  benchPress(
    '0159d8e1-ec7a-527a-9887-5cb4f70b1c83',
    'Bankdrücken',
    'Bankdrücken (Langhantel)',
  ),
  row(
    '4ec1e1c8-e2c9-56ac-bec1-4ba0936f6a97',
    'Rudern',
    'Rudern sitzend (Kabelzug)',
  ),
  lateralRaise(
    '66f8d486-cedf-54ee-8154-6b295371d2f7',
    'Seitheben',
    'Seitheben (Kurzhantel)',
  ),
  plank(
    '236f46fc-a6a9-58c0-835a-6fe98a944ec4',
    'Plank',
    'Unterarmstütz (Plank)',
  ),
  romanianDeadlift(
    '173d2d47-c8a1-5967-8f5b-88de90a30659',
    'Rumänisches Kreuzheben',
    'Rumänisches Kreuzheben (Langhantel)',
  ),
  latPulldown(
    '28d6db67-f2d0-5e15-a63b-759fc96e01cb',
    'Latziehen',
    'Latziehen (Kabelzug)',
  ),
  inclinePress(
    'bc15eeae-3bb8-57d8-b24c-12e57c1532f6',
    'Schrägbankdrücken',
    'Schrägbankdrücken (Kurzhantel)',
  ),
  legPress('45da1d33-f437-5704-a7c9-0c171ee6f569', 'Beinpresse', 'Beinpresse'),
  calfRaise(
    '6effd19e-2690-55e4-8f7a-9000525295b4',
    'Wadenheben',
    'Wadenheben stehend (Maschine)',
  ),
  shoulderPress(
    'f061fbb1-0ccb-549c-be30-9ef995a1aebf',
    'Schulterdrücken',
    'Schulterdrücken (Kurzhantel)',
  ),
  bicepsCurl(
    'b33d40e4-e84e-5317-83e2-9df3ddb6bc4d',
    'Bizepscurls',
    'Bizepscurls (Kurzhantel)',
  ),
  tricepsPushdown(
    'c6fb4053-2f69-597f-890e-e7bd58444a3e',
    'Trizepsdrücken',
    'Trizepsdrücken am Kabel',
  ),
  legExtension(
    '9a23aa0d-a43b-5d10-a25e-b22db398578e',
    'Beinstrecker',
    'Beinstrecker (Maschine)',
  ),
  legCurl(
    '45659e6e-0a11-5297-b807-50efe2f621ba',
    'Beinbeuger',
    'Beinbeuger sitzend (Maschine)',
  ),
  facePull(
    '70a2ddbc-6995-5679-9ea3-25132a51e778',
    'Face Pulls',
    'Face Pulls (Kabelzug)',
  );

  const StarterExercise(this.id, this.shortName, this.catalogName);

  final String id;
  final String shortName;
  final String catalogName;
}

/// Wiederholungsbereich eines Startplans. Er steht als Hinweis in den Notizen
/// des Eintrags; ein Wiederholungsziel ([PlanEntry.repetitionTarget]) legt nur
/// der Nutzer fest.
enum StarterRange {
  heavy('6–12'),
  light('12–20'),

  /// Unterarmstütz: auf Zeit statt Wiederholungen.
  hold(null);

  const StarterRange(this.repetitions);

  final String? repetitions;

  String get notes => switch (repetitions) {
    final range? => '$range Wdh., 2–3 Wdh. Reserve',
    null => 'Halten, solange die Haltung sauber bleibt',
  };
}

class StarterPlanExercise {
  const StarterPlanExercise(this.exercise, this.sets, this.range);

  final StarterExercise exercise;
  final int sets;
  final StarterRange range;

  /// „Kniebeugen 3 × 6–12“ oder „Plank 2 Sätze“.
  String get preview => switch (range.repetitions) {
    final repetitions? => '${exercise.shortName} $sets × $repetitions',
    null => '${exercise.shortName} $sets Sätze',
  };
}

class StarterPlan {
  const StarterPlan({required this.name, required this.exercises});

  final String name;
  final List<StarterPlanExercise> exercises;

  /// Normaler Plan mit neuen IDs aus [newId].
  TrainingPlanModel toModel(
    String Function() newId, {
    required int sortOrder,
  }) => TrainingPlanModel(
    planId: newId(),
    name: name,
    previousValueSource: PreviousValueSource.exercise,
    sortOrder: sortOrder,
    entries: [
      for (final item in exercises)
        PlanEntry(
          entryId: newId(),
          exerciseId: item.exercise.id,
          workingSets: item.sets,
          notes: item.range.notes,
        ),
    ],
  );
}

/// Fertiges Studio-Programm. Die Pläne stehen in der Reihenfolge, in der sie
/// auch der Rhythmus übernimmt. Aufteilung und Sätze folgen dem MCP-Skill
/// `training-program-design`; die kleinen Programme liegen für Einsteiger
/// bewusst unter 10 Sätzen je Muskel und Woche (#1153).
enum StarterProgram {
  fullBody(
    title: 'Ganzkörper',
    days: '2–3 Tage',
    spokenDays: '2 bis 3 Tage',
    summary: 'Ganzkörper A · Ganzkörper B',
    plans: [
      StarterPlan(
        name: 'Ganzkörper A',
        exercises: [
          StarterPlanExercise(StarterExercise.squat, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.benchPress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.row, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.lateralRaise,
            2,
            StarterRange.light,
          ),
          StarterPlanExercise(StarterExercise.plank, 2, StarterRange.hold),
        ],
      ),
      StarterPlan(
        name: 'Ganzkörper B',
        exercises: [
          StarterPlanExercise(
            StarterExercise.romanianDeadlift,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.latPulldown,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.inclinePress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.legPress, 3, StarterRange.heavy),
          StarterPlanExercise(StarterExercise.calfRaise, 2, StarterRange.light),
        ],
      ),
    ],
  ),
  upperLower(
    title: 'Oberkörper / Unterkörper',
    days: '4 Tage',
    spokenDays: '4 Tage',
    summary: 'Oberkörper A, B · Unterkörper A, B',
    plans: [
      StarterPlan(
        name: 'Oberkörper A',
        exercises: [
          StarterPlanExercise(
            StarterExercise.benchPress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.row, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.shoulderPress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.latPulldown,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.bicepsCurl,
            2,
            StarterRange.light,
          ),
          StarterPlanExercise(
            StarterExercise.tricepsPushdown,
            2,
            StarterRange.light,
          ),
        ],
      ),
      StarterPlan(
        name: 'Unterkörper A',
        exercises: [
          StarterPlanExercise(StarterExercise.squat, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.romanianDeadlift,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.legExtension,
            3,
            StarterRange.light,
          ),
          StarterPlanExercise(StarterExercise.calfRaise, 3, StarterRange.light),
          StarterPlanExercise(StarterExercise.plank, 2, StarterRange.hold),
        ],
      ),
      StarterPlan(
        name: 'Oberkörper B',
        exercises: [
          StarterPlanExercise(
            StarterExercise.latPulldown,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.inclinePress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.row, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.lateralRaise,
            3,
            StarterRange.light,
          ),
          StarterPlanExercise(
            StarterExercise.bicepsCurl,
            2,
            StarterRange.light,
          ),
          StarterPlanExercise(
            StarterExercise.tricepsPushdown,
            2,
            StarterRange.light,
          ),
        ],
      ),
      StarterPlan(
        name: 'Unterkörper B',
        exercises: [
          StarterPlanExercise(StarterExercise.legPress, 3, StarterRange.heavy),
          StarterPlanExercise(StarterExercise.legCurl, 3, StarterRange.light),
          StarterPlanExercise(
            StarterExercise.legExtension,
            2,
            StarterRange.light,
          ),
          StarterPlanExercise(StarterExercise.calfRaise, 3, StarterRange.light),
          StarterPlanExercise(StarterExercise.plank, 2, StarterRange.hold),
        ],
      ),
    ],
  ),
  pushPullLegs(
    title: 'Push / Pull / Beine',
    days: '3–6 Tage',
    spokenDays: '3 bis 6 Tage',
    summary: 'Push · Pull · Beine',
    plans: [
      StarterPlan(
        name: 'Push',
        exercises: [
          StarterPlanExercise(
            StarterExercise.benchPress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.inclinePress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.shoulderPress,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(
            StarterExercise.lateralRaise,
            3,
            StarterRange.light,
          ),
          StarterPlanExercise(
            StarterExercise.tricepsPushdown,
            3,
            StarterRange.light,
          ),
        ],
      ),
      StarterPlan(
        name: 'Pull',
        exercises: [
          StarterPlanExercise(
            StarterExercise.latPulldown,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.row, 3, StarterRange.heavy),
          StarterPlanExercise(StarterExercise.facePull, 3, StarterRange.light),
          StarterPlanExercise(
            StarterExercise.bicepsCurl,
            3,
            StarterRange.light,
          ),
        ],
      ),
      StarterPlan(
        name: 'Beine',
        exercises: [
          StarterPlanExercise(StarterExercise.squat, 3, StarterRange.heavy),
          StarterPlanExercise(
            StarterExercise.romanianDeadlift,
            3,
            StarterRange.heavy,
          ),
          StarterPlanExercise(StarterExercise.legPress, 3, StarterRange.heavy),
          StarterPlanExercise(StarterExercise.legCurl, 3, StarterRange.light),
          StarterPlanExercise(StarterExercise.calfRaise, 3, StarterRange.light),
        ],
      ),
    ],
  );

  const StarterProgram({
    required this.title,
    required this.days,
    required this.spokenDays,
    required this.summary,
    required this.plans,
  });

  final String title;
  final String days;

  /// [days] für VoiceOver, ohne Bis-Strich.
  final String spokenDays;
  final String summary;
  final List<StarterPlan> plans;
}
