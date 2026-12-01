# Weekly volume, load and reps, proximity to failure (RIR), rest periods

Read this when the user asks how many sets per muscle they need, whether their volume is too low or too high, which rep range or load to use, how close to failure to train, or how long to rest.

Evidence grades: **Strong**, **Moderate**, **Limited**, **Very limited** as defined in `splits-and-frequency.md`. **Derivation** marks a reasoned default, not a tested rule. Volume progression over a block, deloads and plateaus belong to the skill training-progression-recovery.

## Contents

1. Counting sets
2. Weekly volume: how much, and how much is too much
3. Minimum and maintenance dose
4. Load and repetition ranges
5. Proximity to failure and RIR
6. Rest between sets
7. Default table

## 1. Counting sets

- Count **hard working sets** (warm-ups do not count). The best-fitting model counts a set fully for the muscle that is the prime mover and as **0.5 for a meaningfully involved synergist** ("fractional" counting) (Strong to Moderate) (Pelland et al. 2026, Sports Med, https://doi.org/10.1007/s40279-025-02344-w).
- Examples (Derivation): bench press = 1 set chest + 0.5 triceps + 0.5 front delts; pull-up or row = 1 set lats/upper back + 0.5 biceps; squat or leg press = 1 set quadriceps + 0.5 glutes. The exact mapping per exercise is a programming choice, and 0.5 is an average the Pelland authors themselves call a simplification.
- Gainer's muscle map uses the same rule: a primary muscle counts each working set fully, a secondary muscle half. Use the numbers from `get_muscle_volume` instead of recounting.

## 2. Weekly volume

**Direction (Strong to Moderate):** more weekly sets give more hypertrophy, with clearly diminishing returns and no confirmed ceiling up to roughly 30 to 40 fractional sets. For strength the returns diminish "considerably more" (Pelland et al. 2026, Sports Med, https://doi.org/10.1007/s40279-025-02344-w).
- 15 studies: graded dose-response (p = 0.002); each extra weekly set about +0.37 % growth; a trend favouring 10+ sets over 5–9 and under 5 (p = 0.074) (Moderate) (Schoenfeld, Ogborn & Krieger 2017, J Sports Sci, https://doi.org/10.1080/02640414.2016.1210197).
- ACSM 2026: hypertrophy is enhanced by "higher volumes (≥10 sets/wk)" (Strong) (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897). Its machine-read full text, not checked line by line, discusses diminishing returns at about 18 to 20 weekly sets (Currier et al. 2026, PMC full text, https://pmc.ncbi.nlm.nih.gov/articles/PMC12965823/).
- Trained young men: no difference between 12–20 and >20 weekly sets for quadriceps and biceps, an advantage for >20 in triceps; authors suggest 12–20 as a standard (Moderate to Limited) (Baz-Valle et al. 2022, J Hum Kinet, https://doi.org/10.2478/hukin-2022-0017).
- Strength: high vs low weekly sets ES difference 0.18 (Moderate) (Ralston et al. 2017, Sports Med, https://doi.org/10.1007/s40279-017-0762-7).

**The low end and the default.** Two numbers are often quoted and do not contradict each other. About **10 hard sets per muscle per week** is the floor the ACSM 2026 names for *enhanced* hypertrophy (Strong). About **4** is a *minimum effective dose* for any detectable growth, from a preprint and a narrative review (Limited). The default is **10 to 20 fractional sets per muscle per week**.

| Weekly fractional sets per muscle | How to read it | Source and status |
|---|---|---|
| under 4 | below a detectable hypertrophy dose | Pelland preprint estimate (Pelland et al. 2024, SportRxiv preprint, https://doi.org/10.51224/SRXIV.460); narrative minimum of 4 sets (Iversen et al. 2021, Sports Med, https://doi.org/10.1007/s40279-021-01490-1) |
| 4–9 | minimum, maintenance, little time; 1 set per exercise works | Derivation; preprint: high return per set |
| **10–20** | **default** | ACSM 2026 ≥10 (Strong); Baz-Valle 2022 12–20 (Moderate to Limited) |
| 20–30 | high; for trained people with time or a specialisation phase; much less gain per set | Derivation; preprint: lower return per set |
| over 30–40 | barely studied; not a default | preprint: "insufficient data… or potentially less hypertrophy" from 43 sets |

The preprint gives finer steps (for example how many extra sets buy one more detectable gain). They are preprint estimates, were not checked against the journal version, and a companion preprint quotes the same data differently (about 31 weekly sets for hypertrophy, about 3 for strength) (Remmert et al. 2025, SportRxiv preprint, https://doi.org/10.51224/SRXIV.537). Quote the direction, never the exact steps as thresholds.

**High-volume caveats.** All high-volume RCTs are small and Limited:
- 1, 3 or 5 sets per exercise, 3 sessions a week: muscles grew with volume, strength did not differ; the 1-set group trained three times about 13 minutes a week (Schoenfeld et al. 2019, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000001764).
- 16 vs 24 vs 32 weekly sets: 32 beat 16 for leg strength, leg thickness and triceps (Brigatto et al. 2022, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003413).
- Very strong lifters, 12 vs 18 vs 24 leg sets: no thickness differences (+7.7 / +6.7 / +6.1 %), 1RM trend favouring 18 (Aube et al. 2022, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003524).
- 9 vs 18 vs 27 biceps sets: no significant differences; 9 sets in one session were enough to grow (Heaselgrave et al. 2019, Int J Sports Physiol Perform, https://doi.org/10.1123/ijspp.2018-0427).
- The two studies that claimed an upper volume threshold (Barbalho et al. 2019 and 2020) are retracted; never cite them as evidence (retraction notices https://doi.org/10.1249/MSS.0000000000002672 and https://doi.org/10.1123/ijspp.2020-0372).
- Practical reading (Derivation): above 20 sets the return per set drops a lot while time and fatigue rise. Treat very high volume as a choice for a phase, not a target for everyone. Gainer's "VeryHigh" level only means more than 20 weekly sets; it is not a warning.

## 3. Minimum and maintenance dose (short)

- One set of 6 to 12 reps at about 70 to 85 % 1RM to failure raised 1RM in trained men, "suboptimal, yet significant" (Moderate to Limited) (Androulakis-Korakakis et al. 2020, Sports Med, https://doi.org/10.1007/s40279-019-01236-0).
- One set of 9 exercises, twice a week, gave "appreciable gains" in trained women and men (Limited) (Hermann et al. 2025, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003728).
- Maintenance: one third of the previous dose kept hypertrophy in young adults over 32 weeks, not in 60- to 75-year-olds (Bickel et al. 2011, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0b013e318207c15d). Keep the load ("exercise intensity seems to be the key variable") (Spiering et al. 2021, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003964). Details on breaks and returning belong to training-progression-recovery.

## 4. Load and repetition ranges

**Hypertrophy:** similar across a wide load range when sets end near failure. **Strength:** best with heavy loads.
- 21 studies, all sets to failure: >60 % 1RM gave more 1RM gain than ≤60 %, with equal hypertrophy (Moderate to Strong) (Schoenfeld et al. 2017, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000002200).
- 28 studies, 747 adults: no hypertrophy difference between ≤8 RM, 9–15 RM and >15 RM; strength SMD 0.60–0.63 for heavy vs light (Moderate to Strong) (Lopez et al. 2021, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000002585).
- ACSM 2026: strength is enhanced by **≥80 % 1RM**; power by 30 to 70 % 1RM at low to moderate volume (Strong) (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897).
- Very light loads fall off: at equal volume load, 20 % 1RM gave roughly half the growth of 40, 60 or 80 %, which did not differ (Limited, 30 men) (Lasevicius et al. 2018, Eur J Sport Sci, https://doi.org/10.1080/17461391.2018.1450898). The lowest effective load is not established; do not state a fixed lower limit such as "30 % 1RM".
- The rigid "8 to 12 reps for hypertrophy" rule is outdated (Very limited, narrative) (Schoenfeld et al. 2021, Sports (Basel), https://doi.org/10.3390/sports9020032).

Defaults (Derivation):
- **Hypertrophy:** mostly **6 to 15 reps**, because RIR is easier to judge there. **15 to 30** is fine for isolation, joint-friendly or home exercises. Avoid loads that need more than 30 to 40 reps.
- **Strength:** **1 to 6 reps at ≥80 to 85 % 1RM** in the main lifts, plus moderate-load work for volume.
- Mixing ranges (heavy compounds, moderate or light isolation) fits the evidence and lets the user trade joint stress, fatigue and time.

## 5. Proximity to failure and RIR

**Failure is not needed for strength and gives at most a small hypertrophy advantage; growth improves as sets end closer to failure.**
- 15 studies: failure (any definition) gave a trivial hypertrophy advantage (ES 0.19; 95 % CI 0.00–0.37); momentary muscular failure vs non-failure not significant (ES 0.12) (Moderate) (Refalo et al. 2023, Sports Med, https://doi.org/10.1007/s40279-022-01784-y).
- Exploratory meta-regression with estimated RIR: hypertrophy increases as sets end closer to failure; strength stays similar across a wide RIR range (Limited to Moderate) (Robinson et al. 2024, Sports Med, https://doi.org/10.1007/s40279-024-02069-2).
- Strength ES −0.09, hypertrophy ES 0.22 (CI includes 0); only in trained people failure favoured hypertrophy (ES 0.15) (Moderate) (Grgic et al. 2022, J Sport Health Sci, https://doi.org/10.1016/j.jshs.2021.01.007).
- RCT, 18 trained people: quadriceps grew equally to failure and at 1 to 2 RIR, but failure caused consistently more fatigue (Limited) (Refalo et al. 2024, J Sports Sci, https://doi.org/10.1080/02640414.2024.2321021).
- With single-set programs, some hypertrophy measures "tended to favor FAIL" (Limited) (Hermann et al. 2025, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003728).
- Lengthened partial reps after failure grew calves more (+9.6 % vs +6.7 %); early result, untrained men, calves only (Limited) (Larsen et al. 2025, Front Psychol, https://doi.org/10.3389/fpsyg.2025.1494323).
- ACSM 2026: training to failure "did not consistently impact training outcomes" (Strong) (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897).

**RIR scale and estimation error.** RPE 10 = 0 RIR, RPE 9 = 1 RIR, and so on (Zourdos et al. 2016, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000001049; Helms et al. 2016, Strength Cond J, https://doi.org/10.1519/SSC.0000000000000218).
- 12 studies, 414 people: people **underestimated the reps they could still do by 0.95** on average (95 % CI 0.17–1.73), with very high heterogeneity and a spread of 1.45 reps between people. Estimates were more accurate close to failure, in sets of ≤12 reps and in later sets. **Training status did not change accuracy** (Moderate to Limited) (Halperin et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01559-x).
- Estimation is trainable and was more accurate on bench press than on squat (Hermann et al. 2025, above). Zourdos 2016 only shows that novices rate a true 1RM lower, which is not about predicting reps. Do not tell beginners they estimate worse.

Defaults (Derivation):
- **1 to 3 RIR (RPE 7 to 9) for most sets.**
- 0 to 1 RIR for the last set of safe machine and isolation exercises; 1 to 3 RIR for heavy free-weight compounds (squat, deadlift, bench without a spotter).
- 2 to 3 RIR as a cautious start for beginners while they learn the movement and the scale.
- Sets with 4 to 5 or more RIR probably give noticeably less hypertrophy.
- For everyone: a reported "2 RIR" is more likely about 3, especially in sets over 12 reps. Prefer ≤12-rep sets where accurate RIR matters, and occasionally calibrate with one set to technical failure on a safe machine.
- Gainer stores RIR per set when the user logs it. `get_training_analysis` flags FailureOnMostSets when, in each of the last two sessions of an exercise, more than half of the working sets with a logged RIR were at RIR 0.

## 6. Rest between sets

- 9 RCTs: "a small hypertrophic benefit" for rests over 60 s, but "no appreciable differences" over 90 s; wide intervals (Moderate) (Singer et al. 2024, Front Sports Act Living, https://doi.org/10.3389/fspor.2024.1429789).
- 3 instead of 1 minute gave trained men more strength and thigh thickness, but with different volume load (Limited) (Schoenfeld et al. 2016, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000001272).
- ≤60 s and >60 s both build muscle, possibly an advantage for longer rest in trained people (Grgic et al. 2017, Eur J Sport Sci, https://doi.org/10.1080/17461391.2017.1340524).
- 23 studies: maximal strength in trained people seems to need more than 2 minutes; 60 to 120 s suffice for untrained people (Moderate) (Grgic et al. 2018, Sports Med (rest intervals), https://doi.org/10.1007/s40279-017-0788-x).

Defaults (Derivation):
- **2 to 3 minutes for heavy multi-joint lifts, 1 to 2 minutes for isolation.**
- Under 60 s between sets of the same muscle only as a deliberate time-saving method. Saving time with supersets of non-competing muscles is better (see `exercise-selection.md`).
- If short rest lowers the reps, an extra set makes up for it.
- Practical rule: rest until the target reps at the target RIR are possible again.

## 7. Default table

| Variable | Default (Derivation) | Evidence base |
|---|---|---|
| Weekly volume | 10–20 fractional sets per muscle; ≥4 minimum; >20 only as a phase | ACSM 2026 (Strong); Pelland 2026 (Strong to Moderate); tiers from preprint |
| Reps, hypertrophy | 6–15; 15–30 for isolation near failure; avoid >30–40 | Schoenfeld 2017, Lopez 2021 (Strong to Moderate); Lasevicius 2018 |
| Reps, strength | 1–6 at ≥80–85 % 1RM in main lifts | ACSM 2026, Currier 2023 (Strong) |
| Set end | 1–3 RIR; 0–1 RIR last isolation set; beginners 2–3 RIR | Refalo 2023, Robinson 2024, Halperin 2022 (Moderate to Limited) |
| RIR estimate | assume about 1 rep more in reserve than reported, for everyone | Halperin 2022 |
| Rest | 2–3 min heavy compounds, 1–2 min isolation | Singer 2024, Grgic 2018 (Moderate) |

Gaps: most data come from young men; long-term data (over 12 weeks) are rare; RIR accuracy in women, older adults and on machines vs free weights is little studied.
