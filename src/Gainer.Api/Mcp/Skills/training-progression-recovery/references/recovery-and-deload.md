# Recovery, sleep, stress, overreaching and deloads

Use this file when the user asks how long to rest between sessions, whether a bad night or a stressful week should change training, whether they are overtrained, or whether and how to deload. It also covers women (menstrual cycle) and older adults.

## 1. Recovery time between sessions

| Finding | Evidence | Source |
|---|---|---|
| 10 trained men: after bench press and squat, protocols without failure recovered "significantly faster between 24 and 48 h"; ammonia, growth hormone and CK suggest failure "slows down recovery up to 24–48 h" | Limited | Morán-Navarro et al. 2017, Eur J Appl Physiol, https://doi.org/10.1007/s00421-017-3725-7 |
| 3×12 to failure vs 3×6 at 70 % 1RM: much higher velocity loss (bench 65 vs 26 %, squat 44 vs 20 %) and jump height reduced for up to 48 h; "halving the number of repetitions" relative to the maximum minimizes fatigue | Limited | Pareja-Blanco et al. 2017, Clin Physiol Funct Imaging, https://doi.org/10.1111/cpf.12348 |
| Higher velocity loss (40 %) and lighter loads (60 % 1RM) caused "greater fatigue and slower rate of recovery" | Limited | Pareja-Blanco et al. 2019, Sports (Basel), https://doi.org/10.3390/sports7030059 |
| Muscle protein synthesis after heavy biceps training: about +50 % at 4 h, +109 % at 24 h, back within 14 % of baseline at about 36 h (n = 6, pre-2015) | Limited (mechanistic) | MacDougall et al. 1995, Can J Appl Physiol, https://doi.org/10.1139/h95-038 |
| Volume-equated studies show more frequency helps strength but has a negligible effect on hypertrophy, and the authors doubt that acute protein-synthesis curves translate into growth (the latter point from the preprint version, qualitative only) | Moderate | Pelland et al. 2026, Sports Med, https://doi.org/10.1007/s40279-025-02344-w |

Defaults (Derivation):

| Situation | Gap before the next hard session for the same muscle |
|---|---|
| Normal session, sets 1–3 RIR | About 48 h, which fits training each muscle 2× per week |
| Failure-heavy, high-rep to failure, or unusually high volume | 48–72 h, or make the next session for that muscle lighter |
| Light session far from failure | About 6–24 h is enough for performance to return |

The 72 h figure is a derivation; the studies measured small groups of young trained men doing squat and bench press. Recovery in women, older adults, untrained people and after bodybuilding-style high-volume sessions is not well quantified.

## 2. Sleep

| Finding | Evidence | Source |
|---|---|---|
| 69 publications, 227 outcomes: sleep loss (≤6 h in 24 h) reduced performance by 7.56 % on average (−11.9 to −3.13), strength included; about −0.4 % per hour awake before training; morning tasks "largely unaffected"; 89 % men | Moderate | Craven et al. 2022, Sports Med, https://doi.org/10.1007/s40279-022-01706-y |
| One night without sleep had little effect on strength; several short nights in a row reduced force in multi-joint lifts | Limited | Knowles et al. 2018, J Sci Med Sport, https://doi.org/10.1016/j.jsams.2018.01.012 |
| One night without sleep cut muscle protein synthesis after a meal by 18 %, raised cortisol 21 %, lowered testosterone 24 % (13 adults) | Limited | Lamon et al. 2021, Physiol Rep, https://doi.org/10.14814/phy2.14660 |
| Five nights of 4 h in bed lowered myofibrillar protein synthesis to 1.24 %/day vs 1.53 %/day with 8 h; three HIIT sessions kept it at 1.61 %/day | Limited | Saner et al. 2020, J Physiol, https://doi.org/10.1113/JP278828 |

Gainer's sleep brake uses the ≤6 h definition of Craven et al. 2022 as a conservative heuristic: one night of 6 h or less today (check-in, else Apple Health) holds an increase of the weight (`KeepWeight`, `SleepMinutes`). It is an app rule, not a validated threshold; Knowles et al. 2018 found little strength loss after a single night.

Rules (Derivation):

- After one short night: train, but expect no records. Keep the session, ideally in the morning, and cut top sets or volume rather than skipping.
- After several short nights: reduce volume on compound lifts or take a rest day.
- Habitually short sleep is a plausible reason for a stall and for losing muscle in a diet. Point it out before changing the program.

## 3. Psychological stress

Higher life-event stress and perceived stress predicted slower recovery of maximal force, energy, fatigue and soreness over 96 h in 31 students. Limited, pre-2015. (Stults-Kolehmainen et al. 2014, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000000335)

Rule (Derivation): in high-stress weeks (exams, deadlines, family), expect slower recovery. Fewer sets or an extra rest day beats pushing through. Ask about stress each time; it is a state, not a fact to store.

## 4. Readiness data in Gainer

`list_check_ins` holds sleep minutes, resting heart rate and resting HRV. HRV is RMSSD from a chest strap or SDNN when the user measured with the Apple Watch; the two are not directly comparable, and the check-in does not say which method a value came from. Read an HRV trend of the check-ins only roughly, especially if the user may have switched between strap and watch.

`get_recovery` holds the values Gainer takes from Apple Health on its own: sleep, resting heart rate and HRV as SDNN during the sleep, each with the user's average of the 28 days before (from 14 values on). A value stands out from one standard deviation on, the rule of the HRV-guided endurance studies by Kiviniemi et al. (2007, Eur J Appl Physiol, https://doi.org/10.1007/s00421-007-0552-2; 2010, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0b013e3181cd5f39), and from a minimum distance on; 3 bpm matches the usual spread of a person's daily resting heart rate (Quer et al. 2020, PLoS One, https://doi.org/10.1371/journal.pone.0227709). Window, minimum number of days, 10 % HRV and 30 min sleep are Gainer heuristics.

Gainer's recovery brake holds an increase of the weight (`KeepWeight`, `Recovery`) only when resting heart rate is clearly above and HRV clearly below the own average on the same day. It is an app rule: the studies used morning measurements in endurance training, and HRV-guided strength training has shown no strength advantage so far (Addleman et al. 2024, J Funct Morphol Kinesiol, PMC11204851).

No validated readiness marker (HRV, questionnaires, CK) was found for routine use in gym-goers, and no study gives thresholds for them. Use them as context only:

- Mention a clear pattern the data shows, averaged only over nights with a value and with their count ("im Schnitt 5 h 40 min Schlaf an 5 von 7 Tagen mit Eintrag"), and connect it to the user's own report of how they feel. A day without a value is missing, not zero sleep.
- Beyond Gainer's own brakes, do not derive a training decision from one HRV or resting-pulse value, and do not read illness from them. If the user is worried about unusual values or feels ill, refer them to a doctor.

## 5. Overreaching and overtraining

| Finding | Evidence | Source |
|---|---|---|
| Of 22 studies trying to induce overreaching with resistance training, only 8 showed performance loss with follow-up; "no marker other than a sustained decrease in performance" is reliable | Moderate | Grandou et al. 2020, Sports Med, https://doi.org/10.1007/s40279-019-01242-2 |
| ECSS/ACSM consensus: no hormonal, biochemical, psychological or immune marker meets all criteria; before calling it overtraining, rule out illness, energy deficit, too little carbohydrate or protein, and iron or magnesium deficiency (pre-2015) | Limited | Meeusen et al. 2013, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0b013e318279a10a |

Rules (Derivation):

1. One bad session is not overreaching. The signal is a falling trend over several sessions despite normal sleep and food. Gainer's fatigue signals (`DecliningRepetitions`, `FailureOnMostSets`, `VolumeAndStrengthDrop`) and `OverallFatigue` are the app's way to spot such a trend in logged data.
2. First step: a lighter week (section 6) plus a check of sleep, intake and stress.
3. If performance is still down after about 1–2 weeks of reduced training (a practice threshold, not validated), suggest seeing a doctor to rule out illness or deficiencies. Do not diagnose.

## 6. Deloads

### What the evidence says

| Finding | Evidence | Source |
|---|---|---|
| Delphi of strength and physique practitioners (34, 29, 21 in rounds 1–3): a deload is a planned phase of reduced training stress against physical and mental fatigue. Agreed: volume goes down; intensity may change "only when training volume is reduced"; planned or autoregulated; anywhere in a training block | Limited | Bell et al. 2023, Sports Med Open, https://doi.org/10.1186/s40798-023-00633-0 |
| The often quoted "every 4–6 weeks for about 7 days" (introduction, older literature) and "every 4–8 weeks" (discussion) in the same paper are not consensus results | Practice value | Bell et al. 2023, Sports Med Open, https://doi.org/10.1186/s40798-023-00633-0 |
| Survey, 246 competitive strength and physique athletes: all deloaded, typically 6.4 ± 1.7 days every 5.6 ± 2.3 weeks, planned or when performance stalled, soreness or joint aches piled up; volume, load and effort went down, frequency and exercises stayed | Practice, not efficacy | Rogerson et al. 2024, Sports Med Open, https://doi.org/10.1186/s40798-024-00691-y |
| Survey, 204 strength staff of mostly elite athletes: most cut volume, most often by 0–25 %; about half also cut intensity | Practice, not efficacy | De Marco et al. 2024, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000004932 |
| 39 trained adults, 9-week high-volume program to failure: one week of complete rest mid-way did not change hypertrophy, but continuous training tended to give more strength (probability 0.85 for squat 1RM; intervals include zero). Authors: complete breaks "likely should be used more sparingly" when maximizing strength | Limited | Coleman et al. 2024, PeerJ, https://doi.org/10.7717/peerj.16777 |
| 19 untrained men, limbs randomized: deload weeks with only 2 sets in weeks 4 and 8 did not change gains | Limited | Pancar et al. 2026, Sci Rep, https://doi.org/10.1038/s41598-026-40612-5 |
| Cycles of 6 weeks training and 3 weeks off gave the same 24-week result as continuous training in untrained men (pre-2015) | Limited | Ogasawara et al. 2013, Eur J Appl Physiol, https://doi.org/10.1007/s00421-012-2511-9 |

Deloads are common practice, not a proven necessity. No study defines an optimal deload frequency; the numbers come from surveys and from a paper's discussion. No trial in trained lifters compares a reduced-volume deload week with continuous training.

### Who needs one (Derivation)

| User | Advice |
|---|---|
| Recreational lifter, moderate volume, sets 1–3 RIR | No scheduled deload needed; take one when the triggers below appear |
| High volume, many sets to failure | A planned deload every 4–8 weeks is common practice and cheap; call it a practice value, not a finding |
| Any user with triggers: performance stalling or falling over several sessions, joint aches piling up, readiness or motivation low for a while | An event-triggered deload week |
| Strength is the main goal | Deload rather than stop completely |

### How to deload (Derivation; best-supported elements first)

1. Reduce volume (fewer sets, fewer reps per set). This is the only point the Delphi panel agreed on universally.
2. Keep frequency and exercises.
3. Keep load the same or lower it moderately, and end sets further from failure. A concrete target such as RIR 3–5 has no source.
4. Duration about 5–7 days.

Gainer's own `Deload` recommendation for one exercise lowers the next session's weight to about 90 % of the logged weight; under the body goals maintain and cut it comes without a fatigue signal only from -10 % e1RM. That is a next-session adjustment, not a deload week. Present it first; if the user asks for a whole lighter week, add the volume-based version above and say it is your suggestion.

## 7. Women and the menstrual cycle

| Finding | Evidence | Source |
|---|---|---|
| Same program, men vs women: no difference in hypertrophy (ES 0.07; 10 studies); women gained relatively more upper-body strength (ES −0.60; 17 studies); leg strength did not differ (ES −0.21; 23 studies) | Moderate | Roberts, Nuckols & Krieger 2020, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003521 |
| 78 studies: performance "trivially reduced" in the early follicular phase (ES −0.06; −0.16 to 0.04), low-quality evidence; authors advise an individual approach over general rules | Limited | McNulty et al. 2020, Sports Med, https://doi.org/10.1007/s40279-020-01319-3 |
| Umbrella review: "premature" to conclude that hormone fluctuations appreciably influence performance or long-term strength and hypertrophy | Moderate | Colenso-Semple et al. 2023, Front Sports Act Living, https://doi.org/10.3389/fspor.2023.1054542 |
| A weaker narrative review argues that follicular-phase-based training "possibly is superior" (conflicts with the two above) | Very limited | Kissow et al. 2022, Sports Med, https://doi.org/10.1007/s40279-022-01679-y |
| Oral contraceptive users: probability of even a small performance advantage "effectually zero" | Limited | Elliott-Sale et al. 2020, Sports Med, https://doi.org/10.1007/s40279-020-01317-5 |

Rule (Derivation): program women like men. Do not suggest cycle-based periodization by default. If the user notices symptom-related dips, adjust load and volume on those days by RIR. Peri- and menopause are not covered by these sources; pregnancy goes to a doctor.

## 8. Older adults

| Finding | Evidence | Source |
|---|---|---|
| Adults ≥65: strength rose strongly (SMD 1.57), muscle size slightly (SMD 0.42; 9 studies); largest strength effects with 2 sessions per week, 2–3 sets, 7–9 reps, 70–79 % 1RM over about a year; low study quality, high heterogeneity | Limited to moderate | Borde et al. 2015, Sports Med, https://doi.org/10.1007/s40279-015-0385-9 |
| Resistance training counters age-related loss of strength and mass (NSCA position stand; its numbers were not extracted) | Limited (position stand without pooling) | Fragala et al. 2019, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003230 |
| People over 65 lose more when they stop training (pre-2015) | Moderate | Bosquet et al. 2013, Scand J Med Sci Sports, https://doi.org/10.1111/sms.12047 |

Rule (Derivation): same progression principles, about 2 sessions per week with 2–3 sets of about 7–9 reps at moderate to heavy load, conservative load steps, and no long breaks. Medical clearance and any pain or illness belong with a professional.

## Gaps

- Recovery data come from small groups of young, mostly trained men.
- No validated readiness marker for gym-goers.
- No optimal deload frequency; no trial of reduced-volume deloads in trained lifters.
- Menstrual-cycle research is mostly low quality with poor phase verification.
