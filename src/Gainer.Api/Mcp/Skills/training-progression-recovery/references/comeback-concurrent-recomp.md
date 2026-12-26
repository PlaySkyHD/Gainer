# Breaks and comebacks, cardio or sport alongside lifting, recomposition

Use this file when the user had or plans a break (holiday, illness, exams, injury after clearance), has a busy period, combines lifting with running, cycling or a team sport, or wants to lose fat and gain muscle at the same time.

## 1. How fast strength and muscle are lost

| Finding | Evidence | Source |
|---|---|---|
| 20 trained men: leg press strength did not drop after 2 weeks off; lean mass was kept | Limited | Hwang et al. 2017, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000001807 |
| Elite athletes: strength holds "for up to 3 weeks", then falls faster; on average −14.5 % over 7.2 ± 5.8 weeks off (pre-2015) | Limited | McMaster et al. 2013, Sports Med, https://doi.org/10.1007/s40279-013-0031-3 |
| 103 studies: after stopping, submaximal strength (SMD −0.62), maximal strength (−0.46) and power (−0.20) fall, more with longer breaks, in people over 65 and in inactive people (pre-2015) | Moderate | Bosquet et al. 2013, Scand J Med Sci Sports, https://doi.org/10.1111/sms.12047 |
| Middle-aged and older adults (15 RCTs, n = 383): after ≥24 weeks of training, gains held even through an equally long or longer break (SMD 1.16); after shorter blocks only high-intensity training kept gains through 4–6 or 8–16 weeks off | Limited to moderate | Yang et al. 2022, J Aging Phys Act, https://doi.org/10.1123/japa.2020-0493 |
| Strength gains were still above controls after 16–24 weeks off, no longer significantly after 32–48 weeks | Limited | Encarnação et al. 2022, Muscles, https://doi.org/10.3390/muscles1010001 |

## 2. How fast it comes back

| Finding | Evidence | Source |
|---|---|---|
| Older men regained their previous 1RM after 12 weeks off in "less than eight weeks"; type II fibres grew 29 % during 12 weeks of retraining (cite the original, not the corrigendum) | Limited | Blocquiaux et al. 2020, Exp Gerontol, https://doi.org/10.1016/j.exger.2020.110860 |
| Women who had trained 20 weeks lost strength over 30–32 weeks off "but not to pretraining levels" and regained it fast in 6 weeks (n = 6 vs 7 untrained; pre-2015) | Limited | Staron et al. 1991, J Appl Physiol, https://doi.org/10.1152/jappl.1991.70.2.631 |
| After 10 weeks of one-leg training and 20 weeks off, size was back at baseline while strength stayed raised; the previously trained leg did not respond better to retraining (myonuclei hypothesis not cleanly tested) | Limited | Psilander et al. 2019, J Appl Physiol, https://doi.org/10.1152/japplphysiol.00917.2018 |
| Myonuclei gained during training were kept during a break, but "the physiological benefit remains to be determined" | Limited | Cumming et al. 2024, J Physiol, https://doi.org/10.1113/JP285675 |
| Epigenetic marks after reloading are mechanistic findings, not evidence of faster regrowth | Very limited | Seaborne et al. 2018, Sci Rep, https://doi.org/10.1038/s41598-018-20287-3 |
| The myonuclei model of "muscle memory" rests mainly on rodent data and is "largely ambiguous" in humans | Limited | Gundersen 2016, J Exp Biol, https://doi.org/10.1242/jeb.124495; Snijders et al. 2020, Acta Physiol, https://doi.org/10.1111/apha.13465 |

Say it this way: "You will probably rebuild faster than the first time, especially strength." Do not promise a specific muscle-memory effect.

## 3. Soreness protection and early changes

| Finding | Evidence | Source |
|---|---|---|
| 48 young men: protection from a first eccentric bout (repeated bout effect) was clear at 3 and 6 weeks, partly left at 9 weeks, gone at 12 weeks | Limited | Theodorou et al. 2026, Scand J Med Sci Sports, https://doi.org/10.1111/sms.70381 |
| Mechanisms of the repeated bout effect (neural, mechanical, extracellular matrix, signalling) | Narrative review | Hyldahl et al. 2017, Exerc Sport Sci Rev, https://doi.org/10.1249/JES.0000000000000095 |
| In the first ≤4 sessions, larger muscle size is mostly swelling; modest hypertrophy after about 10 sessions, "true" hypertrophy after about 18; muscle damage is not needed for growth | Narrative review | Damas et al. 2018, Eur J Appl Physiol, https://doi.org/10.1007/s00421-017-3792-9 |
| Tendons adapt to high loads (>70 % of maximum: stiffness SMD 0.90; lower loads 0.04) and over months (≥12 weeks SMD 0.91) | Moderate | Bohm et al. 2015, Sports Med Open, https://doi.org/10.1186/s40798-015-0009-9; overview: Magnusson & Kjaer 2019, J Physiol, https://doi.org/10.1113/JP275450 |

## 4. Restarting: what to tell the user (Derivation)

| Break | Restart |
|---|---|
| Up to 2–3 weeks (holiday, illness, exams) | Costs little or no strength. Resume the plan; the first session can be a bit lighter. After illness, the user decides with their doctor when to train again |
| About 1–2 months | Less caution needed than after a long break: lower loads and sets for the first week, then progress back |
| About 3 months or more | Start like a beginner: 1–2 weeks with 1–2 sets per exercise at RIR 3–4; add volume once soreness no longer limits the next session |
| Any long break with jumps or plyometrics | Raise jump and plyometric volume gradually; that tendons lag behind muscle is a hypothesis, not quantified |

No validated rule says how much load to drop after a given break length. Let RIR guide the first loads instead of the old logbook numbers. Tell beginners and returners that early size changes are partly swelling.

In Gainer: `get_training_schedule` shows missed workouts and breaks. When the user wants it, `save_training_break` drops the planned workouts of the break, also afterwards and without a reason, `reschedule_workout` moves or skips single workouts and `shift_training_schedule` pushes a cycle rhythm back. After the restart, `get_training_analysis` needs at least 3 sessions per exercise before it reports a trend.

### Busy periods: maintenance dose

Strength and muscle size can be kept for up to 32 weeks with 1 session per week and 1 set per exercise, "as long as exercise intensity (relative load) is maintained"; older people may need 2 sessions with 2–3 sets per exercise to keep size; endurance can be kept for up to 15 weeks with 2 sessions per week or 33–66 % less volume at the same intensity. Narrative review, limited to moderate. (Spiering et al. 2021, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003964)

## 5. Cardio and sport alongside lifting (concurrent training)

| Finding | Evidence | Source |
|---|---|---|
| 43 studies: added endurance training did not reduce maximal strength (SMD −0.06; −0.20 to 0.09) or hypertrophy (−0.01), but did reduce explosive strength (−0.28; −0.48 to −0.08), more when done in the same session than ≥3 h apart; endurance mode, frequency, training status and age did not matter | Strong to moderate | Schumann et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01587-7 |
| 21 studies: stronger interference; running, not cycling, reduced hypertrophy and strength; more and longer endurance work meant more interference (pre-2015) | Moderate | Wilson et al. 2012, J Strength Cond Res, https://doi.org/10.1519/JSC.0b013e31823a3e2d |
| Fibre hypertrophy slightly reduced (SMD −0.23); type I fibres reduced only with running (−0.81) | Moderate | Lundberg et al. 2022, Sports Med, https://doi.org/10.1007/s40279-022-01688-x |
| Leg strength reduced in trained people (ES −0.35), not in moderately trained or untrained; in trained people only in the same session (−0.66 vs −0.10 separate) | Moderate | Petré et al. 2021, Sports Med, https://doi.org/10.1007/s40279-021-01426-9 |
| 59 studies: leg strength gains blunted in men (−0.43), not in women (0.08) | Moderate | Huiberts et al. 2024, Sports Med, https://doi.org/10.1007/s40279-023-01943-9 |
| HIIT plus lifting cost some leg strength (ES −0.248); trend to more interference with cycling HIIT (−0.377) than running HIIT (−0.176) | Limited to moderate | Sabag et al. 2018, J Sports Sci, https://doi.org/10.1080/02640414.2018.1464636 |
| Network analysis: HIIT plus lifting least affected for leg strength (SMD −0.08) | Limited | Chen et al. 2024, J Exerc Sci Fit, https://doi.org/10.1016/j.jesf.2023.12.005 |
| Sprint intervals cost no strength and raised VO2max (SMD 0.78) | Limited | Ferraro-Farro et al. 2026, Int J Sports Med, https://doi.org/10.1055/a-2820-4527 |
| Lifting before endurance in one session: +6.91 % leg dynamic strength (1.96–11.87), no effect on hypertrophy, VO2max or body fat | Moderate | Eddens et al. 2018, Sports Med, https://doi.org/10.1007/s40279-017-0784-1 |
| Lifting first: +3.96 kg leg 1RM (0.81–7.10), VO2max unchanged | Moderate | Murlasits et al. 2018, J Sports Sci, https://doi.org/10.1080/02640414.2017.1364405 |
| 58 amateur rugby players: 0 h between strength and aerobic sessions gave less strength gain than 6 or 24 h; authors advise against less than 6 h | Limited | Robineau et al. 2016, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000000798 |
| Lifting with high velocity loss (40 %) gave the most muscle but may dampen following endurance adaptations | Limited | Tundidor-Duque et al. 2026, Scand J Med Sci Sports, https://doi.org/10.1111/sms.70265 |

### Running or cycling: let the user choose

The sources conflict. Wilson 2012 and Lundberg 2022 find running more disruptive, Sabag 2018 trends towards cycling HIIT being worse for leg strength, and Schumann 2022, the largest analysis, finds no effect of the mode. Present this honestly and let the user pick the cardio they enjoy and will keep doing. If leg hypertrophy is their priority and they have no preference, low-impact cardio is a reasonable option, but not a rule.

### Scheduling rules (Derivation)

1. Do not talk users out of moderate cardio; it matters for health and fat loss.
2. Ideally lift and do cardio on different days, or at least ≥3 h apart (≥6 h is better).
3. If they share a session and strength matters more, lift first.
4. When muscle gain is the main goal, keep long or frequent endurance sessions moderate; interference grows with endurance frequency and duration.
5. Keep hard leg intervals and long runs out of the ~24 h before a heavy leg session (from recovery data, not directly tested).
6. Trained men chasing leg strength gain most from separating the two; beginners hardly need to worry about interference.

### Team sports (Derivation)

Football, handball and similar sports are running-based concurrent training with sprints and jumps. Keep heavy lower-body sessions out of the 24 h before matches and hard practices. No study here examines team-sport weekly plans; say that this is a reasoned default. Offer to save the sport and its fixed weekly days with `save_user_memory` so later plans respect them.

In Gainer: `list_cardio_sessions` shows logged cardio (duration, heart rate, distance) in a period; `get_cardio_session` gives the details. Team-sport practice is only there if the user logged it.

## 6. Body recomposition

| Finding | Evidence | Source |
|---|---|---|
| Gaining muscle while losing fat is documented in beginners, returners and people with more body fat, and according to a practice review also in trained people when progressive training meets evidence-based nutrition (abstract-level only) | Limited | Barakat et al. 2020, Strength Cond J, https://doi.org/10.1519/SSC.0000000000000584 |
| Training in an energy deficit reduced lean-mass gains vs no deficit (ES −0.57) but not strength gains (ES −0.31, not significant); meta-regression: a deficit of about 500 kcal/day prevented lean-mass gains | Moderate | Murphy & Koehler 2022, Scand J Med Sci Sports, https://doi.org/10.1111/sms.14075 |
| 40 young men, about 40 % deficit for 4 weeks with lifting plus HIIT 6 days a week: lean mass +1.2 kg with 2.4 g/kg protein vs +0.1 kg with 1.2 g/kg; fat −4.8 vs −3.5 kg | Limited to moderate | Longland et al. 2016, Am J Clin Nutr, https://doi.org/10.3945/ajcn.115.119339 |
| Trained people dieting: ≥10 weekly sets per muscle showed little to no lean-mass loss; evidence not enough for "more is better"; women tended to keep more lean mass | Limited | Roth, Schoenfeld & Behringer 2022, Eur J Appl Physiol, https://doi.org/10.1007/s00421-022-04896-5 |
| 38 trained men in a deficit: 5 vs 3 sets gave the same lean-mass change | Limited | Roth et al. 2023, Scand J Med Sci Sports, https://doi.org/10.1111/sms.14237 |
| The more body fat at the start, the smaller the lean share of weight lost; larger deficits raise it (pre-2015 background) | Moderate as background | Forbes 2000, Ann N Y Acad Sci, https://doi.org/10.1111/j.1749-6632.2000.tb06482.x |
| In people with overweight, exercise on top of calorie reduction kept 0.87 kg more fat-free mass (0.59–1.16) | Moderate | Deller et al. 2026, Diabetes Obes Metab, https://doi.org/10.1111/dom.70873 |
| A structured review suggests 10–20 % below maintenance and at most 0.5–0.7 % body mass per week for trained people | Limited | Naddafha et al. 2026, J Int Soc Sports Nutr, https://doi.org/10.1080/15502783.2026.2743880 |

The 500 kcal/day figure is an average tendency from a cross-study meta-regression, not a hard limit: Longland's trial gained lean mass in a larger deficit with very high protein and training load.

### Who it works for (Derivation, in order of likelihood)

1. Beginners and people with more body fat.
2. Returners after a break (regaining is usually faster than building new muscle; plausible, not proven in humans).
3. Lean, well-trained lifters: possible but slow. A separate fat-loss or muscle-gain phase is faster when one goal clearly dominates.

### Training side of a recomposition (Derivation)

- Keep training progressive with the same volume and effort; do not cut volume because of the diet. About ≥10 weekly sets per muscle is a reasonable floor.
- Strength should rise or at least hold. If it falls over several weeks, the deficit is likely too big, sleep too short or fatigue too high: reduce the deficit or take a lighter week.
- Weight may barely move. Judge progress by the weight trend over weeks (`list_check_ins`), strength on key lifts (`get_exercise_progress`), and, if the user tracks them, the waist and other circumferences (`list_body_measurements`) and their own photos. Progress photos stay on the iPhone; no tool can read them, so the user compares them in the Gainer app. Home body-fat scales (BIA) are imprecise; trends matter more than single readings.
- A plausible expectation for typical lifters is on the order of 1 kg lean mass plus a few kilograms of fat loss over a few months. This is an extrapolation; no study measures it directly.
- Calorie and protein targets belong to the nutrition side and to Gainer's own targets (`get_nutrition_targets`). Do not set them here. The research range of 1.6–2.2 g/kg protein (up to about 2.4 g/kg when lean or in a larger deficit) is context, not a target to save.

## Gaps

- No validated rule for how much load to drop after a given break.
- Human muscle-memory studies are small (n = 12–19) and mixed.
- No direct HIIT vs steady-state comparison with equal work in gym-goers; little data on women and older adults in concurrent training; no team-sport schedule studies.
- Few recomposition trials in lean, trained people; body-composition measurement error limits all of them.
