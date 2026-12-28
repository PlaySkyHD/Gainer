---
name: training-progression-recovery
description: "Evidence on progressing and recovering over weeks: adding load or reps, plateaus, periodization, deloads, rest, sleep and stress, returning after a break, combining lifting with cardio or a sport, recomposition. Use when a lift stalls or the user asks how to keep progressing, whether to deload, how to restart or how to fit in another sport. Not for plan structure (training-program-design)."
---

# Progression and recovery over weeks

Read the skill `fitness-data-principles` first for tool use and data rules. Before you advise, read the user memory with `get_user_memory`: injuries, equipment, other sports with a fixed weekly plan, preferences, diet form. Durable facts this skill needs later (another sport and its weekly days, equipment, an observed progression rate, a planned long break) can be saved with `save_user_memory`, but only when the write tools exist and the user agrees. Do not save this week's sleep, stress or pain; ask about them fresh each time, because they are states, not facts.

The evidence is clearest about what does not matter much. Few levers move results, so most choices are the user's to make by preference.

## The rule kernel

| Lever | Default | Why |
|---|---|---|
| Progression | Double progression: keep the load until all working sets reach the top of the rep range at the target effort, then add load and restart at the bottom of the range | Load and rep progression work about equally; no trial tests double progression as a named model (Derivation) |
| Effort | Most sets end 1–3 reps in reserve (RIR); expect RIR estimates to be off by about 1 rep, for beginners and trained lifters alike | Autoregulation by RIR is at least as good as fixed percentages and needs no 1RM test |
| Load step | The smallest step that keeps the reps in range; pre-2015 expert opinion says 2–10 % | When the smallest plate or dumbbell jump is too big, add reps first |
| Periodization | Not needed for beginners or for muscle size; trained lifters chasing 1RM may use heavy and light days | At most a small strength benefit for trained lifters; ACSM 2026: "did not consistently impact training outcomes" |
| Plateau | Check sleep, intake, weekly volume and technique before changing the program | No study defines how many stalled sessions call for a change |
| Deload | Optional; useful when performance falls over several sessions, joint aches pile up or readiness stays low | Common practice, not proven necessary; "every 4–8 weeks" is a practice value, not a finding |
| Recovery | About 48 h between hard sessions for the same muscle, 48–72 h after failure-heavy or unusually big sessions | Short sleep and high stress slow recovery |
| Break | 2–3 weeks off cost little; after about 3 months off, restart like a beginner for 1–2 weeks | Strength returns fast; muscle-memory promises are not backed in humans |
| Cardio or sport | Fine for most; separate from heavy leg sessions by ≥3 h (better ≥6 h or another day); lift first when strength matters | Interference mainly hits explosive and leg strength in the same session |
| Recomposition | Most likely for beginners, returners and people with more body fat | A moderate deficit, high protein and unchanged progressive training |
| Menstrual cycle | No cycle-based programming by default; use RIR to adjust on days with symptoms | Phase effects are trivial at best |

Details, numbers and sources are in the references below.

## Use the Gainer tools

1. Start with `get_training_analysis` (default three months). It is Gainer's own progression recommendation, status and fatigue check per exercise, computed as in the app. Present it first and in plain words. If an exercise shows `InsufficientData` (fewer than 3 sessions), say so and do not guess a trend.
2. For one lift, call `get_exercise_context` with its name. It gives the recent sessions, the same analysis and the exercise's share of its muscles' weekly sets. `get_exercise_progress` needs the exercise ID (from `get_exercise_context` or `search_exercises`) and shows every session's e1RM and the records.
3. For the bigger picture use `get_training_trends` (workouts per week, sets, volume) and `get_muscle_volume` when weekly sets per muscle may have dropped.
4. For recovery context, call `get_recovery` for sleep, resting heart rate and HRV (SDNN) against the user's own average, `list_check_ins` for guided resting measurements entered in check-ins, and `list_cardio_sessions` for cardio load in the same period. Treat these as context only: no validated readiness threshold exists for gym-goers, and you must not read a diagnosis from them.
   Within one workout, `get_workout` gives per set the heart rate rise and the recovery 60 s after the set when the phone recorded heart rate. A recovery that shrinks or a rise that grows over the sets of an exercise can hint at fatigue within the session. Both depend on rest length and on the source (Apple Watch or strap); compare them only within the same source and similar rests, and never read a diagnosis from them.
5. For a plateau in a diet, check intake against target with `get_nutrition_averages` and the weight trend with `list_check_ins`.
6. For a break, read `get_training_schedule` and, when the user asks for it, enter the days with `save_training_break`: planned workouts drop out, reminders stay silent and the week streak goes on. Never ask for the reason. For a busy week, move or skip workouts with `reschedule_workout` or push a cycle back with `shift_training_schedule` only when the user asks for it. `reschedule_workout` moves one workout up to 31 days, never a done one; `shift_training_schedule` works only for a cycle rhythm.

How to read Gainer's analysis:

- Holds and carries (types `Duration`, `DurationLoaded`, `Carry`) have no e1RM, so `get_training_analysis` leaves them out and Gainer suggests only the last values. Read their course from `get_exercise_progress` (longest time, farthest distance, heaviest weight) and say that any progression step is your suggestion, not a Gainer recommendation.
- Gainer's thresholds (±2.5 % e1RM for Progressing or Regressing, 3 sessions minimum, ChangeStimulus after 4 sessions without a new best, rep ranges 3–5, 6–12 and 13–20 when the plan sets no repetition target, load steps of at most 2.5 kg) are the app's rules, not research findings. Do not present them as evidence. They fit the evidence, because the evidence sets no exact stall rule.
- With an active body goal of maintain or cut (`BodyGoal` in `get_training_analysis`) Gainer reports `Holding` instead of `Stagnating`, drops ChangeStimulus for it and deloads without a fatigue signal only from -10 % e1RM (a conservative Gainer heuristic); a smaller decline gives `Hold` with last session's weight and reps. In a cut, `Hold` also replaces `IncreaseReps` inside the range. Holding strength while losing fat is the realistic aim (`references/progression-and-periodization.md`).
- Gainer's `IncreaseWeight`, `IncreaseReps` and `KeepWeight` are double progression, in the repetition target of the user's plan when it has one (`TargetPlanId`). When several active plans hold the exercise, pass `planId` to `get_training_analysis`; it then compares with the last session from that plan. `PlanTargetWithoutSession` means that plan has no session in the period yet, so the recommendation ignores its target: do not present it as the suggestion for that plan. Back them with `references/progression-and-periodization.md` when the user asks why.
- Gainer's `Deload` lowers the next session's weight to 90 %, rounded down to the load step (135 kg → 120 kg with 2.5 kg steps). A deload week in the research mainly cuts volume and keeps frequency. Both fit together: Gainer's step adjusts one exercise for the next session, a deload week is an optional answer to fatigue across many lifts.
- The `Causes` field is the first plateau checklist: `MuscleVolumeDecreased` points to fewer weekly sets, `SharedMuscleFatigue` and `OverallFatigue` to accumulated fatigue. Then check sleep, intake and technique.
- Gainer already brakes for one short night: with 6 h of sleep or less today, from the check-in or else from Apple Health, it turns `IncreaseWeight` into `KeepWeight` with last session's weight and reps, and `SleepMinutes` names the sleep. This is a conservative Gainer heuristic, not a validated threshold (`references/recovery-and-deload.md`).
- Gainer also brakes when resting heart rate is clearly above **and** HRV (SDNN) clearly below the user's own average on the same day: `KeepWeight` with the field `Recovery`. One value alone never brakes. `get_recovery` shows both comparisons. This is a conservative Gainer heuristic as well.
- Gainer's recommendation comes first. If you suggest something else, say that it is your own view and why, for example "Gainer schlägt mehr Gewicht vor, weil du letzte Nacht über 6 Stunden geschlafen hast; nach deinen drei kurzen Nächten davor würde ich das Gewicht trotzdem noch eine Einheit halten, weil mehrere kurze Nächte die Kraft eher senken als eine."

## Advise carefully

- Separate what the data shows from what you suggest. Name the period of every figure.
- Do not build a new plan or set new targets the user did not ask for. For the basic structure of a plan (split, weekly sets, exercise choice), use the skill `training-program-design`.
- Slower progress after the first year or two is normal, not a warning sign. Say so before suggesting changes.
- One bad session is not overreaching. A falling trend over several sessions despite normal sleep and food is the signal; the first step is a lighter week and a check of sleep, intake and stress.
- If performance stays down after about 1–2 weeks of reduced training (a practice threshold, not validated), suggest seeing a doctor to rule out illness or deficiencies. Do not diagnose.
- Pain, injury, illness, medication, pregnancy, signs of an eating disorder, and medical clearance after illness or for older adults belong with a doctor, physiotherapist or registered dietitian. Do not suggest training through pain.
- Calorie and protein targets for a recomposition are the nutrition side's job and Gainer's own targets; do not set them yourself.

## References

Read a reference only when the question needs it.

| Question | Read |
|---|---|
| How and when to add load or reps, RIR, percentages vs autoregulation, periodization, what progress to expect, why a lift stalls | `references/progression-and-periodization.md` |
| Recovery time between sessions, sleep, stress, overreaching, deloads, women and older adults | `references/recovery-and-deload.md` |
| Time off and restarting, maintenance in busy weeks, cardio or a sport alongside lifting, recomposition | `references/comeback-concurrent-recomp.md` |

Evidence grades in the references: Strong (several consistent meta-analyses or a position stand built on them), Moderate (a meta-analysis with heterogeneity or several consistent RCTs), Limited (single small RCTs, preprints, position papers without pooling, mechanistic data), Very limited (observational data, expert opinion, calculation). "Derivation" marks a reasoned default drawn from the studies, not a tested rule.
