---
name: personal-goal
description: "Sets a realistic fitness goal with the user (outcome and process goals, evidence-based pace, target date as a range), shows the way there as a chart or table, and after agreement configures Gainer: body goal, nutrition targets, training plan and rhythm. Use when the user wants to set, change or rethink a goal or asks how long a goal will take. Not for checking progress without a new goal."
---

# Setting a personal goal with the user

Read the skill fitness-data-principles first for tool use, data rules and the confirmation flow. This skill leads the conversation and uses the other skills for the content: nutrition-energy-macros for calories and macros, training-plan-builder for the plan, training-program-design and training-progression-recovery for training questions.

The goal belongs to the user. You bring realistic ranges and options; the user decides. Write nothing to Gainer before the user agreed to the concrete values.

## 1. Understand where the user stands

| What | Tool |
|---|---|
| Earlier goals, motives, limits, available time, diet form, observed responses | `get_user_memory` |
| Active and past body goals; how far the active goal is (`progress`: verdict, remaining kg, achieved percent, trend) | `get_body_goals` |
| Weight now: 7-day mean, weekly trend, daily weights (name period and number of weigh-ins) | `get_overview` (30 or 90 days), `list_check_ins` |
| Intake against target | `get_nutrition_averages`, `get_nutrition_targets` |
| Training so far | `get_overview`, `list_workouts`, `get_training_analysis`, `get_training_schedule` |

Ask only what is missing: what the user wants to reach, why it matters to them, and how much time per week is realistic. Check stored entries with `reviewDue: true` before relying on them.

## 2. Agree on a realistic goal

A good goal has four layers (details in `references/goal-setting.md`):

1. **Why:** the user's own reason, in their words.
2. **Outcome goal:** for example a weight, a lift or a body change, with a realistic range.
3. **Process goals:** behaviour the user controls, such as 3 sessions a week, protein on 5 of 7 days, logging food on weekdays. These carry the goal when the scale stalls.
4. **If-then plan and monitoring:** "Wenn ich montags keine Zeit habe, trainiere ich dienstags", plus what Gainer will show (weekly trend, sessions per week).

Rates you may use (ranges, never promises; details and sources in `references/realistic-rates.md`):

| Goal | Plausible pace |
|---|---|
| Fat loss | 0.5–1.0 % of body weight per week; 0.5–0.7 % for lean or trained people |
| Weight gain while building muscle | 0.25–0.5 % per week; about half for experienced lifters |
| Strength | fast in the first months, then slowing; never a straight line |
| Returners | likely faster than the first time, especially strength; no promises |

Turn the rates into a **target date range** from a slow and a fast plausible rate, never a single date, and plan a re-fit after 3–4 weeks of data. Split long goals into milestones every 4–6 weeks. If the user's wish lies outside the plausible range, say so kindly, show what is realistic, and offer a first milestone instead.

## 3. Show the way

Make the plan visible as far as the client allows (how to in `references/visualizing-progress.md`):

- **Chart or artifact** where the client can draw one: daily weights as faint dots, the trend line (name the method), the corridor between slow and fast rate, "you are here", the next milestone, and the date range as a band; next to it sessions per week against the plan.
- **Otherwise a compact table** (week, expected range, actual 7-day mean) plus one or two sentences.
- **In plain text:** current trend with period, position against the expected range, next milestone with its week range.

Plot only figures from tool results. Days without a weigh-in are missing, not zero. Label your own calculations (trend line, corridor) as such.

## 4. Set up Gainer, only after agreement

Summarise everything you will change in one list and ask for a clear yes. The write tools exist only if the user allowed writing; otherwise give the values and point to the Gainer app.

| Part | How |
|---|---|
| Body goal | `set_body_goal` with Cut, Maintain or Bulk and the target weight. Leave the target date empty and keep the range in the conversation and the memory. Store a date only if the user asks for one; then use the late edge of the range and say that it is the late edge, not a promise. Replacing an active goal needs confirmation. |
| Nutrition targets | Follow nutrition-energy-macros. Prefer Gainer's calculator: after the body goal is set, show `preview_nutrition_targets` with the agreed pace (`rate`) and save it with `apply_calculated_nutrition_targets` once the user agrees. Otherwise propose numbers with their derivation (pace, trend, protein per kg); `set_nutrition_targets` only with the numbers the user accepted, with the confirmation flow. |
| Training plan and rhythm | Follow training-plan-builder (interview gaps, proposal, `save_training_plan`, `save_training_schedule`). Keep a working plan if the goal does not need a new one. |
| Memory | Offer to save the goal with its why, the date range, the process goals and the re-fit date with `save_user_memory`; replace the earlier goal entry instead of adding a second one, and keep the old one as goal history if the user wants. |

Report only what tool results with status `Done` confirm. After 3–4 weeks, or when the user comes back, compare the actual trend with the range and re-fit it. Quote the verdict and the remaining kg from `progress` in `get_body_goals` (also in the result of `set_body_goal`) instead of recomputing them; `InsufficientData` right after a new goal means too few weigh-ins since its start, not a lack of progress.

## Safety and language

- Use neutral words for weight and body ("Gewicht", "Ziel"), no judgement, no blame when progress stalls.
- Do not set or support goals below a healthy weight, very fast loss, or goals of minors and pregnant users; refer instead. Signs of disordered eating, very low intake, missing periods, fainting or rapid loss: point them out neutrally and refer to a doctor or registered dietitian instead of optimising.
- Pain, injury, illness or medication: refer to a doctor or physiotherapist. No diagnoses.

## References

| Question | Read |
|---|---|
| Good goals, outcome vs process goals, if-then plans, self-monitoring, adherence in the first 12 weeks, minimal version for busy weeks | `references/goal-setting.md` |
| How fast fat loss, weight gain, muscle and strength can go, weight noise, returners, deriving and re-fitting the date range, storing the goal | `references/realistic-rates.md` |
| The standard chart, data series from Gainer, table and text fallback, milestones and framing, warning signs and language | `references/visualizing-progress.md` |
