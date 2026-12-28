---
name: training-plan-builder
description: "Builds a personal training plan in Gainer through a short intake interview: asks only what the user memory and data do not answer, proposes workouts, exercises, sets and rhythm, and saves them only after the user agreed. Use when the user asks to create, rebuild or replace their training plan or schedule. Not for general plan questions (training-program-design) or tweaking one exercise."
---

# Building a training plan with the user

Read the skill fitness-data-principles first for tool use, data rules and the confirmation flow. Use the evidence from the skill training-program-design (split, volume, reps, RIR, exercise choice) and training-progression-recovery (returners, progression); this skill is the workflow around them.

Build a plan only because the user asked for one. Never save a plan or rhythm the user has not seen and accepted.

## 1. Know before you ask

Read first, then ask only for the gaps:

| What | Tool |
|---|---|
| Stable facts: limits and injuries in the user's words, equipment, days and minutes, experience, liked and disliked exercises, other sports, goal | `get_user_memory` |
| Current activity and training age | `list_workouts`, `get_overview` (90 days) |
| Current plans and rhythm | `list_training_plans`, `get_training_plan`, `get_training_schedule` |
| What works and what stalls | `get_training_analysis`; with fewer than three sessions it reports InsufficientData, then the interview answers drive the first plan |
| Weekly sets per muscle so far | `get_muscle_volume` (`trained`, `fourWeeks`) |
| The goal, if any | `get_body_goals` |

Confirm stored facts in one sentence ("Du trainierst zu Hause mit Kurzhanteln bis 24 kg, stimmt das noch?"). Entries with `reviewDue: true` need this check before you rely on them.

If the user already has plans with enough history, adapt them starting from `get_training_analysis` instead of starting over, unless the user wants a new plan.

## 2. Short interview

Ask at most two or three questions per turn, offer choices instead of open questions ("2, 3 oder 4 Tage?"), and skip whatever step 1 answered. The nine blocks, why each matters and the exact store/re-ask rules are in `references/intake-interview.md`:

1. Health screen: a short yes/no checklist (chest pain, fainting, known heart, metabolic or kidney disease, current symptoms, pregnancy, medication that affects exercise). Any yes: stop planning and refer to a doctor; plan nothing more intense than light activity until they have been cleared.
2. Experience: months of consistent strength training, time since the last regular training.
3. Goal and motive: muscle, strength, health, sport performance, fat loss; and why.
4. Time: realistic days per week, minutes per session, and whether the user has fixed training days or trains whenever time allows.
5. Equipment and place.
6. Injuries, pain and limits; ask what hurts or is restricted, never name a cause.
7. Liked and disliked exercises; other sports and their days.
8. Sleep and stress right now (ask, do not store).
9. Nutrition only as far as the goal needs it; leave targets to nutrition-energy-macros.

After each answer that is a stable fact, offer to save it with `save_user_memory` ("Soll ich mir merken, dass du dienstags Fußball spielst?"). Do not store today's pain, this week's sleep or anything Gainer already stores.

## 3. Propose, then wait

Summarise the needs in two or three sentences, then propose:

- the split for the available days (full body for 2–3 days, upper/lower for 4, hybrids or push/pull/legs for 5–6; the user's preference wins over the default);
- one Gainer plan per workout type ("Ganzkörper A", "Ganzkörper B"), each with exercises in order (multi-joint and priority first), warm-up and working sets, the rep range as the repetition target of the entry (`repetitionTarget`, for example 8–12), which Gainer's suggestions then follow, and the RIR in the entry notes ("2 RIR"), because plans have no field for it; cardio before or after the strength part (for example 5 minutes easy on the cross trainer as a warm-up) as cardio blocks, not as note text;
- weekly sets per muscle (10–20 as the standard, fewer when time is short), checked against the user's limits and other sports;
- the training rhythm: weekly with fixed weekdays, or a cycle (for example A, rest, B, rest), with hard sessions for the same muscle about 48 hours apart; without fixed training days propose a sequence ("Reihenfolge": the plans in order, no dates, Gainer shows only which plan is next), optionally with a weekly goal of training days;
- how to progress (double progression; in a cut, holding weight and reps is the default, as Gainer recommends with `Hold`) and when to review (after about 4–6 weeks, from `get_training_analysis`);
- a minimal version for busy weeks.

Show it as a compact table per workout. Name exercises the user can find: check them with `search_exercises`, and replace disliked or painful ones with `get_exercise_alternatives`. Mark your own judgement and the derivations as such. Then ask whether to save it as shown or what to change.

## 4. Save only after the user agreed

When the user agrees to the concrete plan (write tools needed; without them give the plan as text and point to the Gainer app):

1. Create each plan with `save_training_plan` (name, entries by exercise name or ID, warm-up sets, working sets, notes, and `cardioBlocks` with placement, kind, activity, target minutes, an intensity note and an optional target: heart rate zone, bpm range or a template from `list_cardio_templates`). Changing an existing plan or replacing its entries needs the confirmation token flow; keep entries by their EntryId from `get_training_plan`.
2. Set the rhythm with `save_training_schedule` (Weekly: seven slots from Monday; Cycle: 1 to 28 slots, a slot is a plan or a rest day; Sequence: 1 to 28 different plans in order, no rest days, optional `weeklyGoal` of 1 to 7 training days). Replacing a rhythm needs confirmation and drops all moved or skipped workouts of the old one; say so before. In a sequence there are no dates to move or shift; to skip a plan or choose the next one, call `save_training_schedule` again with the same plans and `nextPlanId`; an omitted `weeklyGoal` keeps the goal, `0` removes it.
3. If old plans are no longer needed, offer `archive_training_plan` (confirmation needed); never archive without asking.
4. Check the result with `get_training_schedule` and report what the tool results confirm, with dates. Status `Done` means saved; anything else means nothing changed.
5. Offer to save the agreed split, days and review date in the memory.

## Safety

- Red flags stop planning: chest pain, fainting, unusual breathlessness, acute injury, pain that gets worse or persists at night, numbness or weakness, pregnancy complications, signs of disordered eating. Refer to a doctor, physiotherapist or registered dietitian; do not diagnose and do not give treatment or rehab exercises.
- Respect stored limits: leave out or replace exercises the user cannot do pain-free, without guessing why.

## References

| Question | Read |
|---|---|
| What to ask in which block, what to store or re-ask, red flags, training-age definitions, from answers to plan, how plans and rhythm map onto Gainer | `references/intake-interview.md` |
