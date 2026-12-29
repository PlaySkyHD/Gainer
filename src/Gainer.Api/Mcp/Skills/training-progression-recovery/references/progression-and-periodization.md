# Progression, autoregulation, periodization and plateaus

Use this file when the user asks how and when to add weight or reps, how hard sets should be, whether they need a periodized program, what progress is realistic, or why a lift stalls.

Main reference for program design: the ACSM position stand 2026, an overview of 137 systematic reviews with more than 30,000 participants (Currier et al. 2026, Med Sci Sports Exerc 58(4), https://doi.org/10.1249/MSS.0000000000003897). Parts of its full text were only read by machine; its direction is strong, but check exact wording before quoting details.

## 1. Any steady increase in demand works

- Adding load at the same reps and adding reps at the same load gave similar results over 8 weeks in 43 trained adults. Rep progression grew the rectus femoris slightly more (2.8 mm summed over sites; 90 % CI −0.5 to 5.8), load progression raised the Smith squat 1RM slightly more (2.0 kg; −2.4 to 7.8); all other differences were trivial. "Both progressions of repetitions and load appear to be viable strategies." Limited to moderate. (Plotkin et al. 2022, PeerJ, https://doi.org/10.7717/peerj.14142)
- ACSM 2026 says healthy adults "should perform progressive RT" but gives no increment rule in its abstract. Strength improved with heavier loads (≥80 % 1RM), full range of motion, 2–3 sets, placing the exercise early and ≥2 sessions per week; hypertrophy with ≥10 sets per week. Strong. (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897)
- The older ACSM stand suggested adding 2–10 % load once the user can do 1–2 reps more than the target. This is pre-2015 expert opinion, partly superseded; use only the step size, not its other percentage tables. Very limited. (ACSM 2009, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0b013e3181915670)

## 2. Double progression with an RIR target (default)

Derivation from ACSM 2009 and Plotkin 2022; no trial tests double progression as a named model.

1. Give each exercise a rep range, for example 6–10 or 8–12.
2. Keep the load until all working sets reach the top of the range at the target RIR.
3. Then add the smallest step that keeps the reps in range (2–10 % as a rough guide) and restart near the bottom of the range.
4. When the smallest available jump is too large a share of the load (typical for dumbbells and isolation exercises), add reps first, or stay longer at the top of the range.

| Situation | Next step |
|---|---|
| All working sets at the top of the range, RIR at target | Add the smallest load step |
| Reps inside the range | Same load, aim for one more rep on at least one set |
| Top set below the range after a load increase | Keep the load until the reps are back in range |
| Smallest jump too big (e.g. 2 kg → 10 % on a light dumbbell) | Add reps, a set, or slower increases in range |
| RIR much lower than planned on every set (grinding, form breaks) | Keep or reduce load; check sleep and fatigue first |

Gainer's own recommendation follows the same pattern: `IncreaseWeight` when all top sets reach the top of the range, `IncreaseReps` inside the range, `KeepWeight` below it. The range is the repetition target of the user's plan; without one Gainer picks it from the best top set (3–5, 6–12 or 13–20) and the step from the weights the user logs (at most 2.5 kg). With 6 h of sleep or less today (check-in, else Apple Health) Gainer turns `IncreaseWeight` into `KeepWeight` (field `SleepMinutes`), likewise when resting heart rate and HRV are both clearly worse than the own average on the same day (field `Recovery`), and a deload is rounded down to the step. With the body goal maintain or cut a plateau is `Holding`, a decline of less than 10 % e1RM without fatigue gives `Hold` instead of a deload, and in a cut `Hold` replaces `IncreaseReps`: in an energy deficit lean-mass gains shrink markedly while strength gains differ little (Murphy & Koehler 2022, see `comeback-concurrent-recomp.md`), so keeping strength and muscle is the realistic aim of a diet phase. The -10 % limit is a conservative Gainer heuristic. The rules carry the version `training-analysis-v5`. These are app rules, not research thresholds. Present Gainer's recommendation first.

## 3. Effort: how close to failure

| Finding | Evidence | Source |
|---|---|---|
| Sets to failure gave only a trivial hypertrophy advantage over non-failure sets (ES 0.19; 0.00–0.37); momentary failure vs non-failure ES 0.12, not significant | Moderate | Refalo et al. 2023, Sports Med, https://doi.org/10.1007/s40279-022-01784-y |
| Strength gains were similar across a wide range of RIR; hypertrophy rose as sets ended closer to failure (exploratory meta-regression) | Limited to moderate | Robinson et al. 2024, Sports Med, https://doi.org/10.1007/s40279-024-02069-2 |
| People underestimated their reps to failure by 0.95 reps (0.17–1.73), with very high heterogeneity; accuracy was better close to failure, in sets of ≤12 reps and in later sets; training status did not change accuracy | Moderate | Halperin et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01559-x |
| ACSM 2026 lists training to momentary muscle fatigue among the variables that "did not consistently impact training outcomes" | Strong | Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897 |

Defaults (Derivation):

- End most sets 1–3 RIR. Keep failure for the last set of safe machine or isolation exercises, not heavy compound lifts.
- Expect RIR estimates to be off by about 1 rep for everyone. The assumption that beginners estimate much worse is not supported (Halperin 2022). Occasional sets taken to failure on safe exercises help calibrate.
- RIR estimates in sets above 12 reps are the least reliable.

## 4. Percentages vs autoregulation (RIR, RPE, velocity)

| Finding | Evidence | Source |
|---|---|---|
| 21 trained men, 8 weeks: RPE-guided loads vs fixed %1RM gave bench +10.70 vs +9.64 kg and squat +17.05 vs +13.91 kg; not significant, 72 % chance of a small advantage for RPE overall | Limited | Helms et al. 2018, Front Physiol, https://doi.org/10.3389/fphys.2018.00247 |
| 31 trained men, 12 weeks: RIR-guided loads beat fixed percentages for front squat (+11.7 vs +8.3 %) and back squat (+10.8 vs +7.1 %), because loads rose with strength | Limited | Graham & Cleather 2021, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000003164 |
| Every autoregulation protocol raised 1RM (14 studies, 356 participants); a systematic review without pooled effects | Limited to moderate | Larsen et al. 2021, PeerJ, https://doi.org/10.7717/peerj.10663 |
| 15 studies in trained people: autoregulated vs standardized load, 1RM difference 2.07 kg (−0.32 to 4.46), not significant | Moderate | Hickmott et al. 2022, Sports Med Open, https://doi.org/10.1186/s40798-021-00404-9 |
| Velocity-based vs percentage-based training: no significant 1RM difference (3.03 kg; −3.55 to 9.61) | Limited | Liao et al. 2021, PLoS One, https://doi.org/10.1371/journal.pone.0259790 |
| Velocity-based slightly better (SMD 0.26; 0.03–0.49), mostly athletes; authors find percentages "more suitable for the general sports population" | Limited | Zhang et al. 2022, Int J Sports Med, https://doi.org/10.1055/a-1790-8546 |

What follows for Gainer users (Derivation): RIR-based double progression is the evidence-compatible default. It needs no 1RM test and follows rising strength on its own. Percentage tables need a known, current 1RM and fall behind as strength grows. Velocity-based training needs a device, and its data come mostly from athletes. The autoregulation trials are small, short (8–12 weeks) and mostly in young trained men.

## 5. Periodization

| Finding | Evidence | Source |
|---|---|---|
| 18 studies: periodized beat non-periodized for 1RM (ES 0.43; 0.27–0.58), undulating models more favorable. A published critique and the authors' reply exist | Moderate | Williams et al. 2017, Sports Med, https://doi.org/10.1007/s40279-017-0734-y; reply: Williams et al. 2018, Sports Med, https://doi.org/10.1007/s40279-017-0822-z |
| 35 volume-equated studies: 1RM benefit ES 0.31 (0.04–0.57), no hypertrophy difference (ES 0.13; −0.10 to 0.36). Undulating beat linear only in trained participants (ES 0.61; 0.00–1.22), not untrained (0.06) | Moderate | Moesgaard et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01636-1 |
| Linear vs daily undulating for hypertrophy: d = −0.02 (−0.25 to 0.21) | Moderate | Grgic et al. 2017, PeerJ, https://doi.org/10.7717/peerj.3695 |
| ACSM 2026: periodization "did not consistently impact training outcomes" | Strong | Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000003897 |

Say it this way: periodization gives at most a small strength benefit for trained lifters and none for muscle size. Beginners do not need a periodized program. Trained users with 1RM goals may use heavy and light days in the same week. For muscle size, weekly hard sets and effort matter, not the model (Derivation).

## 6. What progress to expect

| Finding | Evidence | Source |
|---|---|---|
| 14,690 clients (60 % women, 48 ± 11 years) training once a week: strength about +30–50 % in year 1, about +50–60 % after 6 years; practically a plateau after about 1–2 years (retrospective, one provider, limited transfer) | Limited (observational) | Steele et al. 2023, Res Q Exerc Sport, https://doi.org/10.1080/02701367.2022.2070592 |
| Professional rugby and football players: strength +7.1 % in 12 months, +8.5 % in 24, +12.5 % in 48 (pre-2015) | Limited | McMaster et al. 2013, Sports Med, https://doi.org/10.1007/s40279-013-0031-3 |
| 111 studies, 1,927 healthy men: on average +1.53 kg muscle mass (1.30–1.76) from resistance training; more sets per session had a small negative association | Moderate | Benito et al. 2020, Int J Environ Res Public Health, https://doi.org/10.3390/ijerph17041285 |

Tell the user: big early gains are normal, progress slows clearly after 1–2 years, and trained lifters may gain only single-digit percent strength per year. Slower progress is not a failure signal. Individual responses vary widely, so the user's own logged rate is the best guide after a few months.

## 7. Plateaus: check before changing

No study defines a stall, that is how many sessions without progress should trigger a change. Gainer's own rule (Stagnating within ±2.5 % e1RM; ChangeStimulus after 4 sessions without a new best e1RM; `Holding` without ChangeStimulus under the body goals maintain and cut) is a sensible app rule, not a research threshold.

Checklist, in this order (Derivation; technique is not covered by the report and is a practical default):

| Check | How in Gainer | What to look for |
|---|---|---|
| Is it really a stall? | `get_exercise_context`, `get_exercise_progress` | At least 3 sessions; reps rising at the same weight count as progress |
| Gainer's causes | `Causes` in `get_training_analysis` | `MuscleVolumeDecreased` (fewer weekly sets), `SharedMuscleFatigue`, `OverallFatigue` |
| Weekly volume | `get_muscle_volume`, `get_training_trends` | Weekly sets for the muscle well below about 10, or a recent drop |
| Sleep | `get_recovery` (check-in or Apple Health) | Repeated short nights; see `recovery-and-deload.md` |
| Intake | `get_nutrition_averages`, `list_check_ins` | A deficit, falling weight trend, low protein; strength usually holds in a moderate deficit |
| Stress, illness, pain | Ask the user | High-stress weeks slow recovery; pain goes to a professional |
| Effort and technique | Ask the user | RIR drifting (sets far from or always at failure), range of motion shrinking, form changes as load rises |
| Expectations | Training age | Slower progress after 1–2 years is normal |

Only after these checks suggest a program change, starting from Gainer's recommendation: a lighter week when fatigue signs pile up, a different rep range or exercise when Gainer says ChangeStimulus (it lists alternatives), or more weekly sets for the muscle if volume is low. For changes to the plan's structure, use the skill `training-program-design`.

## Gaps

- No RCT tests double progression as a named model, and no study validates "add load after X sessions at the top of the range".
- No study defines a stall.
- The autoregulation and velocity trials are small, short and mostly in young trained men.
