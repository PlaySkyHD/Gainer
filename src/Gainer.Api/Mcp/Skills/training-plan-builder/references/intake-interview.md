# Intake interview and first plan

Read this when the user asks for a new training plan, a rebuilt plan or a plan after a long break. It covers what to ask, why each answer matters, what to remember, when to stop and refer, and how the answers turn into Gainer plans and a training rhythm.

No validated "AI fitness intake questionnaire" exists. The nine blocks and their order are a synthesis of screening guidance and program-design steps (Derivation). Exploring the user's characteristics, barriers and facilitators at the start and setting adequate expectations are among 14 adherence factors in an umbrella review of 55 reviews, although that population was mostly older adults and people with chronic conditions (Collado-Mateo et al. 2021, IJERPH, https://doi.org/10.3390/ijerph18042023).

## Run the interview briefly

- Build a plan only because the user asked for one. A new user has too few workouts for `get_training_analysis` (it reports InsufficientData), so the answers here drive the first plan. With enough history, start from `get_training_analysis` and adapt the existing plan instead of starting over.
- Before asking anything, read `get_user_memory`. Then read the data: `list_workouts` and `get_overview` (90 days) show current activity and training age, `list_training_plans` and `get_training_schedule` show the current setup, and `get_recovery` shows sleep. Do not ask what memory or data already answer. Confirm stored facts briefly instead ("You train at home with dumbbells up to 24 kg. Is that still right?").
- Ask at most 2–3 questions per turn. Start with the health screen. It can go as one yes/no checklist, which counts as one question. Then go roughly in block order, merging blocks when the user answers several at once.
- Offer choices instead of open questions where you can ("2, 3 or 4 days?"). Choice supports autonomous motivation, which goes with long-term adherence (Teixeira et al. 2012, IJBNPA, https://doi.org/10.1186/1479-5868-9-78).
- When an answer is a stable fact, offer to save it with `save_user_memory`. Save only with the user's OK, and only if the tool exists. Store health details only as far as safety needs them and with the user's knowledge.

## The nine blocks

Each block lists what to ask, which plan variable the answer drives, and how long the answer stays valid. The memory categories are explained in the table after the blocks.

### 1. Health screen

Ask as one checklist: "Before we plan: does any of these apply to you?"

1. A doctor has said you have a heart condition or high blood pressure.
2. You feel pain or pressure in your chest at rest, in daily activities or during exercise.
3. You have lost your balance from dizziness, or lost consciousness, in the last 12 months.
4. You have another long-term medical condition (for example diabetes, kidney or lung disease).
5. You take prescribed medication for a long-term condition.
6. You have a bone, joint or soft-tissue problem that more activity could make worse.
7. A doctor has said you should only exercise under medical supervision.

Also ask about pregnancy or a recent birth when it may apply, and about symptoms right now.

The seven items follow the page-1 questions of the PAR-Q+ but are paraphrased here. The official form is at https://eparmedx.com/ (PAR-Q+ Collaboration, PAR-Q+ 2025). The verified referral path is the only rule to apply:

- All "no": start at light to moderate intensity and progress gradually (Riebe et al. 2015, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000000664).
- Any "yes": the PAR-Q+ leads to follow-up questions. A yes there leads to the ePARmed-X+ or a qualified exercise professional, and healthcare clearance may be required. Tell the user this and suggest the official form or their doctor. Until the official follow-up pages are done without a further yes, or a doctor or qualified exercise professional has given the OK, plan light activity only and do not raise intensity.
- Do not apply clearance rules by intensity or disease, such as "no clearance needed for moderate exercise". The exact ACSM clearance rules were not verified from the primary paper.

The ACSM screening model rests on three factors: current activity level, signs or symptoms or known cardiovascular, metabolic or renal disease, and desired intensity. Risk-factor profiling was dropped because it caused "excessive physician referrals" (Strong) (Riebe et al. 2015, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000000664).

Drives: clearance, starting intensity, referral. Memory: known diagnoses are stable facts (store with consent). Current symptoms and pregnancy are re-asked every time.

### 2. Activity and training age

Ask: "How many months have you trained with weights regularly?" and "When did you last train regularly, and for how long did you stop?" Skip both if `list_workouts` shows steady training.

Drives: classification as novice, intermediate or returner, and with it starting volume, frequency and load (see the training-age section). Memory: re-check every 4–12 weeks, because training age grows.

### 3. Goal and motive

Ask: "What do you want from training in the next months?" and "Why does that matter to you?" Turn the answer into an outcome goal, one or two behaviour goals and the user's own reason. The skill `personal-goal` covers how.

Drives: emphasis on strength or muscle size, and whether nutrition runs in a deficit, at maintenance or in a surplus. Memory: core motive and long-term goal are stable facts. The current goal priority is re-checked every 4–12 weeks.

### 4. Time

Ask: "How many days a week can you realistically train, even in a busy week?" and "How long can a session be, and on which days or times?"

Drives: the split (see the table below) and fixed time slots as habit cues. In 111 new gym members, at least four bouts a week for six weeks was the minimum to form an exercise habit, and consistency and low complexity predicted it (Limited to Moderate) (Kaushal & Rhodes 2015, J Behav Med, https://doi.org/10.1007/s10865-015-9640-7). Plan for the days the user can keep, not the best week. Memory: re-check every 4–12 weeks or when life changes.

### 5. Equipment and place

Ask: "Where do you train: gym, home or both?" and "Which equipment do you have?"

Drives: exercise selection. Machines and free weights can be chosen by availability and preference (Iversen et al. 2021, Sports Med, https://doi.org/10.1007/s40279-021-01490-1), and the ACSM 2026 position stand lists equipment type among variables that "did not consistently impact training outcomes" (Strong) (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/mss.0000000000003897). Memory: stable fact.

### 6. Injuries and limits

Ask: "Do you have pain now, or an old injury or movement that bothers you?" and "Are there exercises you avoid because of it?"

Drives: exercise substitutions within a pain-free range, and red flags (see below). Do not diagnose or treat pain. Offer substitutions with `get_exercise_alternatives` and recommend a physiotherapist or doctor for assessment. Memory: long-standing injuries and structural limits (for example limited ankle mobility) are stable facts. Current pain or a new injury is re-asked every time.

### 7. Preferences and other sports

Ask: "Which exercises do you like or dislike?" and "Do you play another sport? On which days, and how hard?"

Drives: exercise choice, enjoyment and placement around other sports. Positive feelings during moderate exercise predict future activity, feelings afterwards do not (Rhodes & Kates 2015, Ann Behav Med, https://doi.org/10.1007/s12160-015-9704-5). Extra endurance training did not measurably reduce maximal strength or hypertrophy across 43 studies, but it reduced explosive strength, more so in the same session (Strong to Moderate) (Schumann et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01587-7). Keep heavy leg sessions out of the 24 hours before games or hard sport sessions (Derivation, not tested in team-sport schedules). Memory: likes, dislikes and fixed sport schedules are stable facts.

### 8. Sleep and stress

Ask: "How many hours do you usually sleep?" and "How stressful are the coming weeks?" Check `get_recovery` for recorded sleep first.

Drives: starting volume and recovery expectations. In 135 students training twice a week for 12 weeks, those with low stress gained more bench press and squat strength than those with high stress (Bartholomew et al. 2008, J Strength Cond Res, https://doi.org/10.1519/JSC.0b013e318173d0bf). Chronic stress slowed recovery of muscle function after heavy leg presses (Stults-Kolehmainen & Bartholomew 2012, Med Sci Sports Exerc, https://doi.org/10.1249/mss.0b013e31825f67a0). During a calorie deficit, 5.5 h instead of 8.5 h sleep cut the share of weight lost as fat (0.6 vs 1.4 kg fat) and raised fat-free mass loss (n = 10, Limited) (Nedeltcheva et al. 2010, Ann Intern Med, https://doi.org/10.7326/0003-4819-153-7-201010050-00006). Memory: state, re-ask at each check-in.

### 9. Nutrition

Ask: "How do you eat: meal pattern, diet form (for example vegan), and any allergies or restrictions?" and "Do you take supplements or long-term medication?" Also ask gently whether they have had eating problems before. The answer decides whether nutrition targets are set at all or the user is referred.

Drives: protein and energy targets, supplement checks and referral. For a personal nutrition plan, athletes should be referred to a registered dietitian (Thomas, Erdman & Burke 2016, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000000852). Use the app's targets (`get_nutrition_targets`) and do not set calorie or macro targets yourself. Memory: restrictions, allergies and dislikes are stable facts. Diet form, supplements with daily dose and long-term medication are re-checked every 4–12 weeks.

## What to store and what to re-ask

The split into categories is the researchers' synthesis, not a direct source finding (Derivation). It follows two verified logics. Screening depends on the current health and activity status (Riebe 2015), and sleep and stress are states (Bartholomew 2008, Nedeltcheva 2010). Responses differ widely between people, so the user's observed response becomes the best estimate over time (Hubal et al. 2005, Med Sci Sports Exerc, PMID 15947721, https://pubmed.ncbi.nlm.nih.gov/15947721/).

| Category | Facts | Why |
|---|---|---|
| Store as stable fact | age or date of birth, sex, height; chronic diagnoses and long-standing injuries or structural limits; dietary restrictions, allergies, food dislikes; liked and disliked exercises; other sports with fixed weekly schedule; equipment and gym access; core motive and long-term goal; observed response rates (weekly weight trend, strength progression) | stable or slow to change; observed rates are the best individual estimate |
| Store, re-check every 4–12 weeks or when life changes | training age; days and minutes available; current program phase; weight trend and goal; rep maxes or 1RM; current goal priority; diet form; current supplements with daily dose; long-term medication (as far as needed for interactions) | changes with progress and life circumstances |
| Re-ask at every check-in or session start | current pain or new injury; new symptoms or illness; sleep and stress this week; energy and recovery | screening needs the current status; sleep and stress are states |

Do not store sensitive data that is not needed.

## Red flags: stop planning and refer

Pause plan building or progression and refer to a doctor or physiotherapist when any of these comes up (Derivation from Riebe 2015, PAR-Q+ and Finucane 2020):

- chest pain or pressure, fainting, unusual breathlessness, or palpitations at rest or during exercise;
- known heart, metabolic or kidney disease when vigorous exercise is planned;
- a yes on the PAR-Q+ follow-up questions;
- complications in pregnancy;
- an acute injury with swelling, deformity or inability to bear weight;
- pain that keeps getting worse, persists at night, or comes with fever or unexplained weight loss;
- numbness, weakness, or bladder or bowel changes;
- signs of disordered eating (also refer to a registered dietitian).

Single back-pain red flags have little proven diagnostic accuracy, so an international framework recommends clinical reasoning instead of a checklist (Moderate) (Finucane et al. 2020, J Orthop Sports Phys Ther, https://doi.org/10.2519/jospt.2020.9971). This is one more reason to refer rather than judge. Exercise-related cardiac events are often preceded by warning signs (Riebe et al. 2015, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000000664). Without red flags, the default is to start light to moderate and progress gradually.

## Training age

Use the ACSM 2009 definitions only to classify the user (ACSM 2009, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0b013e3181915670):

| Status | Definition |
|---|---|
| Novice | untrained, no resistance-training experience, or no training for several years |
| Intermediate | about 6 months of consistent resistance training |
| Advanced | years of consistent resistance training |

The same position stand gave 2–3 days a week for novices, 3–4 for intermediates and 4–5 for advanced lifters, 8–12RM loads for novices, and a 2–10 % load increase once 1–2 reps above the target are possible. This is expert consensus from before 2015. Only the abstract figures were verified, so do not attribute split rules to it.

Treat a returner separately: someone with earlier consistent training and a break. After a break of about 3 months or more, start like a novice. Strength usually comes back faster than it was first built (see the defaults below).

## From answers to plan

The classic order is: needs analysis and goals first, then exercise choice, order, rest, reps, sets and intensity, progressed over time (Moderate) (Kraemer & Ratamess 2004, Med Sci Sports Exerc, https://doi.org/10.1249/01.mss.0000121945.36635.61). The ACSM 2026 position stand (137 systematic reviews, over 30,000 participants) finds that few variables matter much: heavier loads (≥80 % 1RM) and at least 2 sessions a week for strength, and at least 10 sets per muscle and week for hypertrophy. Failure training, equipment, set structure and periodization "did not consistently impact training outcomes" (Strong) (Currier et al. 2026, Med Sci Sports Exerc, https://doi.org/10.1249/mss.0000000000003897). All prescriptions beat no exercise in a network meta-analysis (Strong) (Currier et al. 2023, Br J Sports Med, https://doi.org/10.1136/bjsports-2023-106807). A simple plan built on the user's preferences is therefore consistent with the evidence.

### 1. Needs analysis

Summarise in two or three sentences: goal emphasis, days and minutes, equipment, limits, other sports, recovery situation. Show it to the user before proposing a plan.

### 2. Split by available days

Every row is a Derivation (very limited) from strong to moderate findings. No RCT tests "the best split for X days". At equal weekly volume, split and full-body routines gave the same strength and muscle gains across 14 studies (Strong) (Ramos-Campo et al. 2024, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000004774). Frequency is neutral for hypertrophy and positive for strength (Strong to Moderate) (Pelland et al. 2026, Sports Med, https://doi.org/10.1007/s40279-025-02344-w). The full evidence is in the skill `training-program-design`.

| Days/week | Default | Sessions per muscle |
|---|---|---|
| 2 | Full body ×2 | 2 |
| 3 | **Full body ×3**; alternative: upper/lower + full body | 3 or about 2 |
| 4 | Upper/lower ×2, or full body ×4 with less volume per session | 2 or 4 |
| 5 | Upper/lower + push/pull/legs, or full body ×5 | 2–5 |
| 6 | Push/pull/legs ×2, or full body or upper/lower variants | 2 or more |

At three days, full body is the default because each main lift comes 2–3 times a week, volume per session stays small, and a missed session lowers the frequency from three to two instead of leaving a muscle untrained for two weeks (Derivation). Push/pull/legs once a week is allowed at equal volume but costs strength frequency.

### 3. Exercise selection

- Per session, cover a leg-press-type or squat pattern, an upper-body push and an upper-body pull. That is the minimum for a time-efficient program, with at least 4 weekly sets per muscle group at 6–15RM (Iversen et al. 2021, Sports Med, https://doi.org/10.1007/s40279-021-01490-1).
- Put large muscle groups and multi-joint exercises before small and single-joint ones, and the priority exercise first.
- Use the user's equipment and liked exercises. Replace disliked or painful ones with `get_exercise_alternatives`. Find exercises with `search_exercises` before creating any.
- Keep sessions simple and repeatable at first. Low complexity predicted habit formation (Kaushal & Rhodes 2015).

### 4. Starting volume, reps and effort

Defaults (Derivation from the sources named). The skill `training-program-design` holds the full evidence. RIR means reps in reserve before failure.

| Status | Sets per muscle and week | Reps | Effort | Progression |
|---|---|---|---|---|
| Novice | 10–20; fewer (about 4–9) when time or soreness limits | 8–12 (ACSM 2009) or 6–15 | 2–3 RIR | add reps in the range, then load |
| Intermediate | 10–20 | 6–15 for size; 1–6 at ≥80–85 % 1RM in main lifts for strength | 1–3 RIR; last isolation set 0–1 RIR | double progression |
| Returner after ≥3 months off | weeks 1–2: 1–2 sets per exercise | as before the break | 3–4 RIR | add volume once soreness no longer limits the next session |
| Returner after 2–3 weeks off | as before | as before | as before | continue; such breaks cost little strength |

- 10–20 hard sets per muscle and week is the standard at every level. The ACSM 2026 minimum is ≥10 (Strong). Experience mainly changes how much volume a person needs, not which split works. Fewer sets (about 4–9) still work when time or soreness limits (Derivation; the lower bound of 4 is a preprint estimate): one set of 6–12 reps per exercise 2–3 times a week raised 1RM in trained men (Androulakis-Korakakis et al. 2020, Sports Med, https://doi.org/10.1007/s40279-019-01236-0).
- Treat ~11 sets per muscle in one session as a practical limit for session length and fatigue only. It is a preprint estimate, not an outcome threshold (Remmert et al. 2025, SportRxiv preprint, https://doi.org/10.51224/SRXIV.537).
- Most sets end 1–3 reps before failure. Failure adds at most a small hypertrophy benefit and is not needed for strength (Moderate) (Refalo et al. 2023, Sports Med, https://doi.org/10.1007/s40279-022-01784-y). The 2–3 RIR start for novices is a cautious default (Derivation). Training status did not change how well people estimate RIR. Across 12 studies people underestimated the possible reps by 0.95 on average, with wide spread (Halperin et al. 2022, Sports Med, https://doi.org/10.1007/s40279-021-01559-x). So at any level, the actual margin is likely about one rep larger than the user thinks.
- Double progression: each exercise gets a rep range such as 6–10 or 8–12. The load stays until all working sets reach the top of the range at the target RIR, then rises by 2–10 % (Derivation from ACSM 2009 and Plotkin et al. 2022, PeerJ, https://doi.org/10.7717/peerj.14142).
- Returner rules come from the report's derivation. Strength did not drop after 2 weeks off in 20 trained men (Hwang et al. 2017, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000001807). The protection against muscle damage from an earlier bout was gone after 12 weeks (Theodorou et al. 2026, Scand J Med Sci Sports, https://doi.org/10.1111/sms.70381). Tell returners they will likely rebuild faster than the first time, especially strength, but make no "muscle memory" promises (see `personal-goal` references for rates).
- Tell novices that early size gains are partly swelling (Damas et al. 2018, Eur J Appl Physiol, https://doi.org/10.1007/s00421-017-3792-9).

Also plan a minimal version for busy weeks: 1–2 short full-body sessions (Iversen 2021; Steele et al. 2023, Res Q Exerc Sport, https://doi.org/10.1080/02701367.2022.2070592).

### 5. Map the plan onto Gainer

- **One Gainer training plan per workout day type.** Full body ×3 becomes "Ganzkörper A" and "Ganzkörper B" (alternating), upper/lower becomes "Oberkörper" and "Unterkörper", and push/pull/legs becomes three plans. Name plans in the user's language.
- **Entries.** Each plan holds exercises in order with warm-up sets, working sets, an optional superset label, an optional repetition target and notes. Put the rep range into the repetition target (`repetitionTarget` with `type` "range", `low` and `high`, 1–100): Gainer shows it in the workout and suggests more weight only when all top sets reach the upper end. Do not set one for exercises on time or distance. Plan entries have no field for RIR, so write it into the entry notes, for example "2 RIR". Give the first exercise of each muscle group 1–3 warm-up sets.
- **Rhythm.** The training rhythm is a weekly rhythm (seven slots, Monday first), a cycle of 1–28 slots or a sequence. In a weekly rhythm or cycle each slot is a plan or a rest day. A sequence ("Reihenfolge") lists 1–28 different plans in order without dates or rest days; Gainer shows only which plan is next and continues after the last finished plan. Ask whether the user has fixed training days; without fixed days, propose a sequence, optionally with a weekly goal of 1–7 training days. Use the weekly rhythm when the user has fixed weekdays and every week looks the same. For A/B plans on fixed weekdays that alternate week by week (A-B-A, then B-A-B), use a 14-slot cycle, because a 7-slot cycle repeats the same week. For training independent of weekdays, use a short cycle, for example A, rest, B, rest (every other day). Space hard sessions for the same muscle at least 48 hours apart (Derivation).
- **Write flow.** Present the plans and the rhythm, and write only after the user agrees. Create plans with `save_training_plan`, then set the rhythm with `save_training_schedule`. Replacing an existing plan or rhythm needs the confirmation flow. A new rhythm drops all moved or skipped workouts of the old one, so tell the user before you write. Check the result with `get_training_schedule`.
- If write tools are missing, give the plan as text and point the user to the Gainer app.

### 6. Adjust from the user's own data

Individual responses vary enormously. In 287 untrained adults, muscle size changed between −11 % and +30 % and strength between −8 % and +60 % (Ahtiainen et al. 2016, Age, https://doi.org/10.1007/s11357-015-9870-1). After the first 8–12 weeks, the user's observed response is better information than any population default. Review progress from `get_training_analysis` and `get_exercise_context` after about 4–6 weeks, and re-check the "every 4–12 weeks" facts.
