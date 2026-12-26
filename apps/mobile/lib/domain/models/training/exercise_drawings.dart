/// Mitgelieferte Übungszeichnungen und die Katalogübungen, die sie zeigen.
///
/// Jede Zuordnung ist einzeln anhand von Zeichnung, Gerät, Griff, Position und
/// Bewegungsrichtung geprüft; im Zweifel fehlt sie, denn ein falsches Bild ist
/// schlechter als keines. Maßgeblich sind die Zeichnung und der Originaltitel
/// bei Everkinetic (Kommentar), nicht der Dateiname: Der ist in der Quelle
/// teils falsch.
///
/// Aufgenommen sind nur Zeichnungen, deren beide Phasen als Everkinetic-
/// Original belegt sind. Dateien, Quelle und Lizenz: `assets/exercises/`,
/// erzeugt mit `tool/extract_exercise_drawings.py`.
enum ExerciseDrawing {
  // Bench Press: Barbell
  benchPress('bench-press', '0042', {
    '0159d8e1-ec7a-527a-9887-5cb4f70b1c83': 'Bankdrücken (Langhantel)',
  }),
  // Bench Press: Barbell (Incline)
  inclineBenchPress('incline-bench-press', '0043', {
    'd93ac4fe-bc50-5a04-adbc-3ce7284d25c8': 'Schrägbankdrücken (Langhantel)',
  }),
  // Bench Press: Dumbbell (Incline)
  // Neutraler Griff.
  inclineDumbbellPress('incline-dumbbell-press', '0061', {
    'c2161d33-d258-55f1-aba5-34fc9e36be28':
        'Schrägbankdrücken Hammergriff (Kurzhantel)',
    '83342e5f-58e4-5b7f-897e-cb5daa4b038f':
        'Schrägbankdrücken Handflächen innen (Kurzhantel)',
  }),
  // Bench Press: Dumbbell
  dumbbellBenchPress('dumbbell-bench-press', '0055', {
    '2d3197eb-0518-5851-b49e-b8f81a60665e': 'Bankdrücken (Kurzhantel)',
  }),
  // Bench Press: Barbell (Decline)
  declineBenchPress('decline-bench-press', '0051', {
    '10e59c06-7d69-5c46-82e1-6ccc7abc94d4': 'Negativbankdrücken (Langhantel)',
  }),
  // Bench Press: Machine
  machineChestPress('machine-chest-press', '0066', {
    '986c4b0b-a86e-5a91-88bd-31c12295de92': 'Brustpresse (Maschine)',
  }),
  // Cable Crossover
  cableFly('cable-fly', '0048', {
    '6bca7c42-b716-5990-bd5a-a364ac0ccb93': 'Cable Crossover (Kabelzug)',
  }),
  // Push Up: Body Weight
  pushUp('push-up', '0077', {
    '2b8f7aee-2d29-4d6e-8dc8-d5b39bff5f9d': 'Liegestütze',
  }),
  // Lateral Dumbbell Raises
  lateralRaise('lateral-raise', '0018', {
    '66f8d486-cedf-54ee-8154-6b295371d2f7': 'Seitheben (Kurzhantel)',
  }),
  // Front Dumbbell Raise
  frontRaise('front-raise', '0033', {
    '7e364c6d-572f-5b03-a4c1-b962b8c84138': 'Frontheben (Kurzhantel)',
  }),
  // Upright Barbell Rows
  uprightRow('upright-row', '0014', {
    'e253632a-58d3-5586-8e8d-ab655d4ddd61': 'Aufrechtes Rudern (Langhantel)',
  }),
  // Reverse Grips Bent Over Barbell Rows
  // Die Quelle nennt sie „barbell-row“, sie zeigt aber den Untergriff.
  barbellRow('barbell-row', '0026', {
    'e5bc8f96-318f-50c2-a123-51220c557d04': 'Langhantelrudern im Untergriff',
  }),
  // T-Bar Rows
  tBarRow('t-bar-row', '0029', {
    'ad879102-4b1e-50b6-882a-d3dcf69d1d7c': 'T-Bar-Rudern',
  }),
  // Seated Cable Rows
  seatedRow('seated-row', '0025', {
    '4ec1e1c8-e2c9-56ac-bec1-4ba0936f6a97': 'Rudern sitzend (Kabelzug)',
    '4743d013-9437-5b07-a61d-2519f311fbbc':
        'Rudern sitzend mit geradem Rücken (Kabel)',
  }),
  // Pull Down: Underhand
  // Untergriff, nicht der weite Obergriff.
  latPulldown('lat-pulldown', '0093', {
    'b4ff4597-e7ff-5c0f-955f-4e0aec2bb096':
        'Latziehen im Untergriff (Kabelzug)',
  }),
  // Pull Down: V Bar
  closeGripLatPulldown('close-grip-lat-pulldown', '0096', {
    '60225c4d-b00a-5a31-870b-c906bf1673bb': 'Latziehen mit V-Griff (Kabelzug)',
    '44c0cd21-56dd-5f2f-bf59-35bc94f3e063': 'Latziehen enger Griff (Kabelzug)',
  }),
  // Straight Arm Push Down
  straightArmPulldown('straight-arm-pulldown', '0092', {
    '31fe22ef-0c3e-57e8-aa32-e65ae591d7bb': 'Geradarm-Latziehen am Kabel',
    'f7939d2f-d3d2-5636-9c97-07512964e64a': 'Überzüge am Kabel',
  }),
  // Pull Ups
  pullUp('pull-up', '0087', {
    '42ce4803-05e3-5f07-92b6-326c9aa95658': 'Klimmzüge',
  }),
  // Barbell Squat
  squat('squat', '0122', {
    '07859f08-0fa6-5da4-882f-f5db0a7c310d': 'Kniebeugen (Langhantel)',
  }),
  // Front Squat with Barbell
  frontSquat('front-squat', '0138', {
    'c5c78e54-fa76-5877-8f32-a792e08ff84c': 'Frontkniebeugen (Langhantel)',
  }),
  // Hack Squat: Machine
  hackSquat('hack-squat', '0123', {
    'fa4b8b08-f7ad-59f3-b0a1-c789f19be41f':
        'Hackenschmidt-Kniebeugen (Maschine)',
  }),
  // Leg Press
  legPress('leg-press', '0127', {
    '45da1d33-f437-5704-a7c9-0c171ee6f569': 'Beinpresse',
  }),
  // Lunges: Dumbbell (Walking)
  walkingLunge('walking-lunge', '0121', {
    'f7859df9-614c-5a43-8d34-c6b87f7f30ee':
        'Ausfallschritte gehend (Kurzhantel)',
  }),
  // Leg Extensions
  legExtension('leg-extension', '0142', {
    '9a23aa0d-a43b-5d10-a25e-b22db398578e': 'Beinstrecker (Maschine)',
  }),
  // Lying Leg Curl Machine
  legCurl('leg-curl', '0117', {
    '85c4145d-e045-5153-a18a-1934d16ad4de': 'Beinbeuger liegend (Maschine)',
  }),
  // Seated Leg Curl
  seatedLegCurl('seated-leg-curl', '0119', {
    '45659e6e-0a11-5297-b807-50efe2f621ba': 'Beinbeuger sitzend (Maschine)',
  }),
  // Bridging
  gluteBridge('glute-bridge', '0109', {
    'a83bab61-2249-5820-921d-772b161cd3c6': 'Glute Bridge',
    '8a640c51-c857-5cc1-9b7c-8c294b713ce1': 'Hüftheben (angewinkelte Knie)',
  }),
  // Good Mornings: Barbell
  goodMorning('good-morning', '0101', {
    '05243d54-7f56-59b6-a901-76abb7272c44': 'Good Mornings (Langhantel)',
  }),
  // Standing Calf Raises using Machine
  standingCalfRaise('standing-calf-raise', '0282', {
    '6effd19e-2690-55e4-8f7a-9000525295b4': 'Wadenheben stehend (Maschine)',
  }),
  // Seated Calf Raise using Machine
  seatedCalfRaise('seated-calf-raise', '0279', {
    '1e1bfeca-1578-5879-b3b3-1e605d2d2ef2': 'Wadenheben sitzend (Maschine)',
  }),
  // Biceps Curl: Dumbbell
  bicepCurl('bicep-curl', '0224', {
    'b33d40e4-e84e-5317-83e2-9df3ddb6bc4d': 'Bizepscurls (Kurzhantel)',
    'eccee73d-7568-5319-92e6-00ccb768b1d2': 'Bizepscurls stehend (Kurzhantel)',
  }),
  // Biceps Curl: Dumbbell (Hammer)
  hammerCurl('hammer-curl', '0227', {
    'c67400a6-ca5b-5e56-b067-411c73b5864d': 'Hammercurls (Kurzhantel)',
  }),
  // Preacher Curl: Machine
  preacherCurl('preacher-curl', '0236', {
    '22bd79cf-1f95-5f33-b469-a9d57075d3a2': 'Scottcurls (Maschine)',
    'aa3a48cb-b062-5c1f-9897-98d942edbc7d': 'Bizepsmaschine',
  }),
  // Standing Biceps Curl with Cable
  cableCurl('cable-curl', '0212', {
    '8a0227e3-674f-5423-9c80-a2a489fb0296': 'Bizepscurls am Kabel',
  }),
  // Triceps Pushdown: Cable
  tricepPushdown('tricep-pushdown', '0205', {
    'c6fb4053-2f69-597f-890e-e7bd58444a3e': 'Trizepsdrücken am Kabel',
  }),
  // Lying Triceps Press with Barbell
  skullCrusher('skull-crusher', '0183', {
    '03c30e76-1060-5c0c-b21f-a598181d7019': 'Stirndrücken (Langhantel)',
    '2a009312-d945-5428-89e7-017117d7c09c':
        'Trizepsstrecken liegend (Langhantel)',
    '30d502cf-6b97-514f-b0ee-8ac9d865e3ac':
        'Trizepsstrecken liegend eng (Langhantel)',
  }),
  // Bench Press: Barbell (Close Grip)
  closeGripBenchPress('close-grip-bench-press', '0049', {
    '4f33f384-aa43-5609-9c20-f1a7fa8b6b1a':
        'Enges Drücken liegend (Langhantel)',
  }),
  // Triceps Dips: Body Weight
  dip('dip', '0172', {
    '679b0f26-ac2b-4dc8-bb45-4121b2d3b8e6': 'Dips',
    '5f928d77-df21-5343-8d06-fabbb1bac314': 'Trizepsdips',
  }),
  // Triceps Dips: Machine
  assistedDip('assisted-dip', '0171', {
    '641a2f34-5596-5101-9cd9-19c7c471fb10': 'Dips-Maschine',
  }),
  // Side Plank
  sidePlank('side-plank', '0113', {
    'e218ff8a-a6d2-541d-babe-3b6fff7715d5': 'Seitstütz',
  }),
  // Seated Ab Crunch with Cable
  // Sitzend, nicht kniend.
  cableCrunch('cable-crunch', '0288', {
    '19492321-0c25-5bdc-83c5-1f1300aa66c5': 'Crunches sitzend am Kabel',
  }),
  // Ab Rollout with Barbell
  // Langhantel und Stand, kein Bauchroller.
  abWheel('ab-wheel', '0285', {
    '4b87216c-9395-5ae8-aaf0-0db9854db0f7': 'Rollout stehend (Langhantel)',
  }),
  // Dumbbell Flys
  // Gezeichnet ist eine Schrägbank.
  dumbbellFly('dumbbell-fly', '0056', {
    'e35d1e64-b74b-57d1-ab82-34b329ffef7f': 'Schrägbank-Fliegende (Kurzhantel)',
  }),
  // Incline Cable Flys
  inclineCableFly('incline-cable-fly', '0060', {
    '7cc0b080-ea17-5f3e-904f-d942b122be64': 'Schrägbank-Fliegende am Kabel',
  }),
  // Bench Press: Dumbbell (Decline)
  declineDumbbellPress('decline-dumbbell-press', '0052', {
    '85dd18ae-fd2c-518b-952f-f77c197b4f45': 'Negativbankdrücken (Kurzhantel)',
  }),
  // Bench Press: Smith Machine
  smithMachineBenchPress('smith-machine-bench-press', '0078', {
    'c4731fdc-153b-5430-baf7-9ce7d0492ff1': 'Bankdrücken (Smith-Maschine)',
  }),
  // Chest Dips
  chestDip('chest-dip', '0054', {
    '97d07ea6-8e20-50f0-a409-37ff0456f386':
        'Brust-Dips im Dip-Klimmzug-Gestell',
  }),
  // Body Row
  invertedRow('inverted-row', '0086', {
    '94d5b795-73fc-5442-bef7-3e862e49fd38': 'Rudern mit Körpergewicht',
  }),
  // Hyperextensions
  backExtension('back-extension', '0103', {
    'f4057df2-d82e-5aff-a826-9428a7ffcdd2': 'Hyperextensions',
  }),
  // Shoulder Shrugs: Dumbbell
  dumbbellShrug('dumbbell-shrug', '0005', {
    'a58cd97f-0716-5e81-8f90-1e04fb8bbc8f': 'Shrugs (Kurzhantel)',
  }),
  // Squats: Smith Machine
  smithMachineSquat('smith-machine-squat', '0124', {
    'b15c581a-cc26-517a-b30c-1c5ca6a896fa': 'Kniebeugen (Smith-Maschine)',
  }),
  // One Legged Cable Kickback
  cableKickback('cable-kickback', '0112', {
    'dabb98cb-24ec-5323-bb22-ee5832da9aa2': 'Gesäß-Kickbacks am Kabel',
    '42f35e10-28a9-52e5-ba4d-01c48fbb2d21': 'Hüftstrecken stehend am Kabel',
  }),
  // Alternating Incline Curl with Dumbbell
  inclineDumbbellCurl('incline-dumbbell-curl', '0214', {
    'e57a1210-e482-5bca-9a45-f8cddd6474e3': 'Schrägbank-Curls (Kurzhantel)',
  }),
  // Concentration Curls with Dumbbell
  concentrationCurl('concentration-curl', '0220', {
    '7c4c128e-d0d5-5ed5-85f3-4eb927e51ca1': 'Konzentrationscurls (Kurzhantel)',
  }),
  // EZ Bar Curl with Barbell
  ezBarCurl('ez-bar-curl', '0226', {
    '29cc1745-868d-5339-9c2f-38b8efa2cfaa': 'Bizepscurls (SZ-Stange)',
  }),
  // Hammer Curls with Rope and Cable
  ropeHammerCurl('rope-hammer-curl', '0216', {
    '3af7bf8f-7698-571d-9268-285b1166789f': 'Hammercurls mit Seil am Kabel',
  }),
  // Drag Curl with Barbell
  dragCurl('drag-curl', '0222', {
    'd0825aaa-36e6-53ae-a599-884aeab6fb28': 'Drag Curls (Langhantel)',
  }),
  // Triceps Pushdown: Cable (Rope)
  ropeTricepPushdown('rope-tricep-pushdown', '0206', {
    'bab9f487-2071-5e56-a7b6-14b0e3f3feda': 'Trizepsdrücken mit Seil',
  }),
  // Seated Triceps Press with Dumbbell
  dumbbellOverheadTricepExtension(
    'dumbbell-overhead-tricep-extension',
    '0194',
    {
      '8e49beee-4784-5a4f-92e3-ab7ba778a81c':
          'Trizepsstrecken sitzend, eine Hantel (Kurzhantel)',
      '9226da76-685c-5f7d-9401-656478d870c1':
          'Trizepsstrecken über Kopf (Kurzhantel)',
    },
  ),
  // Bench Dips
  // Füße auf einer zweiten Bank.
  benchDip('bench-dip', '0162', {
    '0ffab67a-dc50-53d4-b211-b33f47114b74':
        'Trizepsdips an der Bank (Beine auf der Bank)',
    'dc7d7950-3188-5bea-be4c-e400168b82e3': 'Trizepsdips zwischen zwei Bänken',
  }),
  // Triceps Kickback with Dumbbell
  tricepKickback('tricep-kickback', '0204', {
    'd6ca007d-0b7f-556e-b162-b797b0b13e40':
        'Trizeps-Kickbacks einarmig (Kurzhantel)',
    '4abccd2a-994c-5e49-afc0-9c953554a51e': 'Trizeps-Kickbacks (Kurzhantel)',
  }),
  // Bent Knee Hip Raise
  reverseCrunch('reverse-crunch', '0287', {
    '6333d8d3-e29b-5331-9b2c-4aff577169a3': 'Reverse Crunches',
  }),
  // Air Bike
  bicycleCrunch('bicycle-crunch', '0284', {
    'a81eebf1-bc92-555a-b81e-1687a48c373c': 'Air Bike',
  });

  const ExerciseDrawing(this.fileName, this.everkineticNumber, this.exercises);

  /// Name in der Quelle und Anfang der Asset-Dateien.
  final String fileName;

  /// Nummer der Originalzeichnung in `everkinetic/data`, `dist/svg`.
  final String everkineticNumber;

  /// Dauerhafte Katalog-ID und deutscher Name der gezeigten Übungen. Der Name
  /// dient nur der Prüfung; zugeordnet wird über die ID.
  final Map<String, String> exercises;

  /// Erste Position, zugleich das Standbild.
  String get startAsset => 'assets/exercises/$fileName-1.svg';

  /// Zweite Position.
  String get endAsset => 'assets/exercises/$fileName-2.svg';

  static final Map<String, ExerciseDrawing> _byExerciseId = {
    for (final drawing in values)
      for (final id in drawing.exercises.keys) id: drawing,
  };

  /// Zeichnung einer Katalogübung oder null. Eigene Übungen haben andere IDs
  /// und deshalb nie eine Zeichnung, auch bei gleichem Namen.
  static ExerciseDrawing? forExercise(String exerciseId) =>
      _byExerciseId[exerciseId.toLowerCase()];
}
