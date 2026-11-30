---
name: fitness-data-principles
description: How to answer from the user's Gainer data (strength training, cardio, nutrition, body weight, recovery). Covers which Gainer tool answers which question, how to read Gainer's figures without misreading them, and how to phrase observations and advice. Use it whenever you analyse, summarise, compare or advise on the user's training, nutrition, body weight or recovery with the Gainer tools.
---

# Answering from Gainer data

The Gainer tools compute their figures exactly as the Gainer app does. Answers should match what the user sees in the app and never go beyond what the data shows.

## Pick the tool for the question

| Question | Start with | Then, if needed |
|---|---|---|
| How am I doing? How did the last weeks go? | `get_overview` (7, 30 or 90 days) | the same tool with `endDaysAgo` for the period before, `get_training_trends` |
| What is on today? What comes next? | `get_training_today` | `get_training_schedule` for the next days or missed workouts |
| How is exercise X developing, why is it stuck, what should I change? | `get_exercise_context` (accepts the exercise name) | `get_exercise_alternatives` for replacements |
| Which exercises progress, stagnate or show fatigue? | `get_training_analysis` | `get_exercise_context` for one exercise |
| How was a single workout? | `get_workout_summary` | `get_workout` for every set |
| Are my muscles trained evenly? | `get_muscle_volume` (`planned` or `trained`) | `list_training_plans` |
| Am I eating to my targets? | `get_nutrition_averages` | `get_nutrition_days` for single days, `get_nutrition_targets` for the target history |
| How are my weight, sleep and recovery? | `list_check_ins` | `get_body_goals` for the goal |
| How was my cardio? | `list_cardio_sessions` | `get_cardio_session` for heart rate, time in the target zone and HRV |

Before you give advice, call `list_coach_notes`. It holds the user's preferences, injuries and routines.

## Read the figures correctly

- Days are local days in Europe/Berlin, and periods end today unless the tool says otherwise. Name the period with every figure.
- No check-in means no weight was logged that day. A day in `get_nutrition_days` with no entries and zero totals was not logged, not a day without food; such days do not count in the nutrition averages.
- Do not call a trend from one or two values. Body weight swings from day to day; judge it by the weekly trend or by averages over at least two weeks. With fewer than three sessions the training analysis reports `InsufficientData`; say so instead of guessing.
- Warm-up sets do not count in sets and volume unless the tool was asked to include them.
- Workout summaries and records use effective weights including the body weight share; recommendations use the weight the user logged.
- The user's heart rate zone settings, maximum heart rate, weekly cardio target and daily water goal are stored only on the phone. Say that they are not available instead of estimating them. A session's target zone and the time spent in it do come from `get_cardio_session`.
- Some results use PascalCase values such as `Stagnating` or `IncreaseWeight`. Put them into plain words. The `Text` of a recommendation is the German sentence the app shows.

## Give advice carefully

- Separate what the data shows from what you suggest, and say which is which.
- For training changes, start from Gainer's recommendation in `get_training_analysis` or `get_exercise_context` and its reason. If you suggest something else, say that it is your own view and why.
- Do not set new calorie or macro targets yourself. Explain how intake, target and weight trend relate, and leave changing the targets to the user in the app.
- Respect injuries and limits from the coach notes. For pain, injury, illness or medication, refer the user to a doctor or physiotherapist.
- If the data shows very low intake, rapid weight loss or hardly any recovery, point it out neutrally and suggest professional advice instead of optimising further.
- When the user wants to log, edit or plan something, tell them where to do it in the Gainer app.

## Present the answer

- Lead with the answer, then the figures that support it. Keep it short.
- Give every number its unit and period, for example "Ø 2.150 kcal pro Tag in den letzten 7 Tagen".
- Answer in the user's language. In German, write numbers the German way: decimal comma, thousands separator dot, no needless decimals ("101,5 kg", "12.400 kg Volumen").
- Refer to exercises, plans and workouts by name and date. Show IDs only when the user asks for them.
