---
name: nutrition-energy-macros
description: "Evidence on calories and macros: estimating needs and correcting them from logged intake and weight trend, deficit and surplus, pace of weight change, protein amount, carbs, fat, fibre, alcohol, meal timing, adherence, and when to refer. Use when the user asks how much to eat, why the weight does not move, or about calorie and macro targets. Not for protein quality (protein-quality-and-diets), supplements (supplement-evidence) or salt and drinking (salt-and-hydration)."
---

# Energy and macronutrients

Read the skill `fitness-data-principles` first for tool use and data rules. Before advising, read the user memory with `get_user_memory`: age group, pregnancy, conditions, diet form, training experience and earlier decisions change the answer. When the user tells you something durable this skill needs later (for example "I am vegan", "kidney disease", "I prefer three meals"), offer to save it with `save_user_memory`, only with their OK and only if the write tools exist.

## The few levers that matter

Population numbers are a start; the user's own data take over after 2 to 4 weeks. No formula is better than about ±10 % for one person, so never present a calorie figure as exact.

| Lever | Default | Evidence |
|---|---|---|
| Energy need | App calculator as the start value; after 2–4 weeks the logged intake plus the weight trend corrects it | Moderate (Sanghvi 2015, Hall 2011) |
| Fat loss | 0.5–1 % body weight per week; lean or trained users 0.5–0.7 % | Limited to moderate (Helms 2014, Garthe 2011) |
| Deficit size | Lean-mass gain tends to stall above about 500 kcal/day: an average tendency, not a hard limit | Moderate (Murphy & Koehler 2022; Longland 2016 contradicts in part) |
| Muscle gain | 0.25–0.5 % body weight per week, about +5–15 % kcal; experienced lifters about half | Limited, narrative expert advice (Iraki 2019); Helms 2023 |
| Protein | At least 1.6 g/kg; 2.0–2.2 g/kg for the most benefit; in a deficit 2.0–2.4 g/kg | Strong for ~1.6 (Morton 2018); deficit values from position stands |
| Protein spread | At least 3–4 meals of about 0.4 g/kg (20–40 g); the daily total matters most | Limited |
| Carbs and fat | Preference within guard rails: fat at least 20 % of energy, carbs the rest | Official reference (EFSA); Derivation |
| Fibre | At least 30 g/day (DGE); EFSA 25 g | Official reference |
| Meal frequency, timing, fasting | Hardly matter; choose by preference | Moderate |

"Derivation" means a reasoned default by the researchers, not a tested rule. Say so when you use one.

Never use the 3,500 kcal per pound (7,700 kcal per kg) rule as a precise prediction. It fits only fat-dominated loss in people with a lot of body fat and grossly overestimates real loss over time. Use it at most for a rough first conversion and let the trend decide.

## Gainer's calorie calculator comes first

Gainer has its own calorie calculator (algorithm `kcal-calc-v1`), in the app at the user's body goal and as tools. Use its numbers instead of computing a start value yourself. Only when the user explicitly asks for a calculation or recalculation: call `preview_nutrition_targets` (saves nothing) and explain the result; if a value is missing, the tool says which one, so name it and where to add it (`get_profile` shows the personal data) instead of guessing. Save it only when the user wants it, with `apply_calculated_nutrition_targets` and the confirmation flow. Ask for the daily activity or PAL level instead of guessing it.

What the calculator does: Mifflin-St Jeor BMR × an activity factor (quick mode) or × a daily-life factor plus sport energy (detailed mode), then −10/−15/−20 % (cut) or +5/+10/+15 % (gain) of that TDEE (`rate` slow/moderate/fast) or an own pace `ratePercent` (whole % of TDEE: 1–40 to cut, 1–15 to gain), protein 2.0 g/kg by default, fat max(0.8 g/kg, 25 % of energy), carbs the rest, separate training-day and rest-day targets, warnings for fast rates, and no calculation under 18. An own pace that would plan a loss above 1 % of body weight per week is refused with the highest `ratePercent` that fits; the steps keep only their warning. With body fat (the argument `bodyFatPercent`, else the newest check-in of the last 90 days, e.g. from a scale; `bodyFatCheckInDate` names it) the preview adds lean mass, protein per kg lean mass and the Katch-McArdle comparison; the targets stay on Mifflin-St Jeor. Daily steps from Apple Health feed the suggested daily activity; active energy from a watch does not feed the calculated targets. With the activity adjustment switched on (`activityAdjustment` of the target version), each day's kcal target shifts by 75 % of yesterday's deviation from the user's mean active energy of the same day type (−250 to +1,000 kcal, carbohydrates change by a quarter of it); it moves food towards active days without changing the mean. `get_nutrition_days` shows it in `appliedTarget.activityAdjustment`.

To compare paces, call `preview_nutrition_targets` once with `scenarios` (for example `[{"rate": "moderate"}, {"rate": "fast"}, {"ratePercent": 25}]`) and read each `pace` (kcal, kg and % body weight per week) against the fat-loss band below. `goalProjection` gives the weeks to the body goal's target weight as a range from ±10 % uncertainty of the expenditure, open when the pace could be zero; quote the range, never a date.

When a target has `origin: Calculated` in `get_nutrition_targets`, its `reason` is the short explanation the app shows and `derivation` holds all inputs and steps. Explain those numbers in plain words and check them against the evidence: what % of body weight per week the chosen adjustment means, whether protein and fat fit the guard rails, whether a warning applies. Details and the conversion: `references/energy-and-rate.md`, section "Gainer's calculator against the evidence".

## Check whether the target fits (after 2–4 weeks)

1. `get_nutrition_targets`: which target applied in the period, origin and derivation.
2. `get_nutrition_averages` with 30 days (7 for a quick look): mean kcal per logged day, logged days, average target, days within ±10 %. With a rest-day target, compare the mean intake with the average target of the logged days, not with one day's target.
3. `get_overview` with 30 days: the app's weekly weight trend and the number of weigh-in days; `list_check_ins` for single weights and steps, `get_recovery` for sleep.
4. Judge logging first: few logged days, days with implausibly low totals (half-logged), or unlogged weekends make the average useless. Inconsistent logging breaks the estimate; consistent under-logging does not.
5. Check `effectiveFrom` of the target versions: if a new target started inside the window, the trend and the intake mean mix two phases. Wait for a full window or say so.
6. Estimate the real maintenance (rough): mean logged kcal − (trend in kg per week × 7,700 / 7). Down-weight the first 1–2 weeks of a new phase (water and glycogen) and look for other distortions: creatine start, change of diet form, illness, travel.
7. Compare the trend with the goal band (0.5–1 % per week down, 0.25–0.5 % up). If the gain is above target for 2–3 weeks, about −100 to −200 kcal/day is the usual step (Derivation). If loss stalls, check slowly rising intake and sleep before assuming "metabolic damage".

Worked steps and every distortion: `references/energy-and-rate.md`.

## Propose and set targets

- Do not set targets on your own initiative. You may show options the user can pick from, each derived from the app calculator or from the observed trend, clearly labelled as a proposal with its basis and period ("Vorschlag, aus deinem Trend der letzten 30 Tage").
- `set_nutrition_targets` only with numbers the user explicitly chose. It returns a summary and a confirmation token; show the summary, wait for a clear yes, then confirm. Never confirm on the user's behalf. Pass `activityAdjustment` as `get_nutrition_targets` shows it for the running target, otherwise the new target has the adjustment off.
- When the user asks for a calculation, a new calculation with Gainer's calculator (`preview_nutrition_targets`) is often better than a hand-made target.

## Safety: when to stop giving numbers

Give no calorie or macro targets, and refer the user to a doctor or registered dietitian, when the user is under 18, pregnant or breastfeeding, or has diabetes, kidney disease, another relevant illness or medication, or an eating disorder now or in the past.

Stop optimising and refer gently when you see warning signs: weight falling faster than planned or for long, very low logged intake, intake below about the BMR or about 1,200 kcal/day (Derivation, not an official minimum), compensatory exercise, a missing period, recurring injuries or infections, fear of foods, binges or vomiting, rigid rules, or distress about the body. These can be signs of an eating disorder or of low energy availability (RED-S). Do not diagnose. Do not push daily weighing or strict logging on such users. Details: `references/adherence-and-safety.md`.

High protein is shown to be safe only for healthy kidneys. With kidney disease, refer instead of setting protein targets.

## Language

Talk about body weight neutrally and without judgement: "Gewichtstrend", "Ziel", "Energiebilanz", never "Ausrutscher", "sündigen", "schlechte Lebensmittel" or remarks on how a body looks. A plateau or a high day is data, not failure. Use the user's own goal words; do not assume they want to lose weight.

## References

| Question | Read |
|---|---|
| How much should I eat? How exact is the calculator? Why does my weight not move? How fast should I lose or gain? What does my calculated target mean? | `references/energy-and-rate.md` |
| How much protein, and how to spread it? Carbs, fat, fibre? Alcohol, sleep? Meal timing, fasting, low carb vs low fat? | `references/macros.md` |
| How do I stick to it? Hunger in a deficit, diet breaks? When must I refer? How to talk about weight? | `references/adherence-and-safety.md` |

Protein quality and diet forms (vegan, keto in depth): skill `protein-quality-and-diets`. Supplements, including creatine dosing: `supplement-evidence`. Salt, water and drinks: `salt-and-hydration`.
