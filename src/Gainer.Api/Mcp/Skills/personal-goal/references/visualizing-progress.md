# Showing goals and progress

Read this when the user wants to see their progress towards a goal, or when you present a goal, a target range or a review. It covers the standard visual, the data to plot from Gainer, how to render it in different clients, and safe, neutral language.

## Why make progress visible

- Progress monitoring raised goal attainment (d+ = 0.40, 95 % CI 0.32–0.48; 138 RCTs, N = 19,951). Effects were larger when progress was physically recorded and when it was reported or shared (Strong) (Harkin et al. 2016, Psychol Bull, https://doi.org/10.1037/bul0000025).
- Daily weighing with graph feedback: 162 adults with overweight lost 2.6 ± 5.9 kg vs 0.5 ± 4.4 kg in controls over year 1 and kept the loss in year 2. The effect was modest (Moderate) (Pacanowski & Levitsky 2015, J Obes, https://doi.org/10.1155/2015/763680).
- Daily weighers lost 6.1 kg more than less frequent weighers (secondary analysis, non-randomised, n = 47, Limited) (Steinberg et al. 2015, J Acad Nutr Diet, https://doi.org/10.1016/j.jand.2014.12.011).
- Across 17 studies, regular self-weighing went with more weight loss and not with depression or anxiety. These were adults seeking weight loss, and people with eating disorders were excluded (Moderate) (Zheng et al. 2015, Obesity, https://doi.org/10.1002/oby.20946).

## The standard visual

This design is a Derivation. No RCT compares smoothed with raw weight displays.

**Weight chart**

| Element | What it shows | How |
|---|---|---|
| Daily weigh-ins | the raw data | faint dots; days without a weigh-in stay empty, never zero |
| Trend line | the real direction | bold line: 7–10-day rolling mean of logged days, or an exponential moving average with α ≈ 0.1 |
| Target corridor | where the trend should run | shaded band from the start trend, between the slow and the fast plausible rate (see `references/realistic-rates.md`) |
| "You are here" | the latest trend value | marker on the trend line with date |
| Next milestone | the next 4–6-week sub-goal | horizontal mark or label at the milestone weight |
| Goal date range | when the goal may be reached | shaded vertical band at the goal weight between the early and late edge, never a single date |

**Behaviour chart beside it**

Show process goals next to the weight: sessions per week against the planned number, days with protein at target, days with a weigh-in. Users then see progress even when the scale stalls.

**Strength goals**

Show the estimated 1RM or a rep-max trend per main exercise, with expected slowing over time. Do not draw a straight-line extrapolation. Strength rises fast in the first year and then plateaus (Steele et al. 2023, Res Q Exerc Sport, https://doi.org/10.1080/02701367.2022.2070592).

### Choosing the smoothing

- **7–10-day rolling mean:** easy to explain and reacts within about a week. Use it by default.
- **EMA with α ≈ 0.1:** from the practitioner book "The Hacker's Diet" (smoothing constant 0.9, so 10 % weight on the newest reading). Its author says it lags "roughly equivalent to a 20 day simple moving average". It is smoother but reacts later, and the source is not peer-reviewed (Walker, The Hacker's Diet, "Signal and Noise", https://www.fourmilab.ch/hackdiet/e4/signalnoise.html).

The two are alternatives, not equivalents. Name the one you used.

Expect normal noise: about 0.35 % within the week, with weekend peaks (Turicchi et al. 2020, PLOS ONE, https://doi.org/10.1371/journal.pone.0232152; Orsama et al. 2014, Obes Facts, https://doi.org/10.1159/000356147).

## Data to plot from Gainer

Use the app's figures where it has them. Every figure needs its period.

| Series | Tool |
|---|---|
| Daily weights | `get_overview` (daily weight series, 7, 30 or 90 days) or `list_check_ins` (up to 366 days) |
| Current trend value and weekly trend | `get_overview`: average of the period's last 7 days and weekly trend. Use these for "you are here" and the stated pace. |
| Trend line over time | the rolling mean or EMA over logged days. Gainer returns only the current 7-day value, so the line is your own calculation; say so. |
| Waist, hip, chest, upper arms, thighs | `list_body_measurements` (measured days in cm, changes per measure) |
| Goal, start weight, start date | `get_body_goals` |
| Sessions per week | `list_workouts`; planned sessions from `get_training_schedule` |
| Protein and calorie days | `get_nutrition_days` with targets from `get_nutrition_targets`; averages from `get_nutrition_averages` |
| Strength trend | `get_exercise_progress` or `get_exercise_context` |

A day without a check-in is missing, not zero. Do not interpolate missing days into dots. With fewer than about two weeks of weigh-ins, show the dots and say that no trend can be read yet.

## Render it for the client

**If the client can draw charts or artifacts**, build the weight chart and the behaviour chart. Describe the series to plot:

- x: date; y: kg.
- Series 1, dots: date and weight for each logged day.
- Series 2, line: date and trend value (name the method).
- Band: from the start date, upper edge = start trend − weeks × slow rate × start weight, lower edge = start trend − weeks × fast rate × start weight. For gain, swap the signs.
- Point: "you are here" at the latest trend value.
- Marker: next milestone weight and its expected week range.
- Vertical band: the goal date range.
- Second chart: bars for sessions per week, with a line for the planned number.

**Otherwise, use a compact table** with week, expected range and actual 7-day mean. Example for a cut from 80 kg at 0.5–1.0 % a week (illustrative numbers, not user data):

| Week | Expected range | Actual 7-day mean |
|---|---|---|
| 0 | 80.0 | 80.0 |
| 2 | 78.4–79.2 | 78.9 |
| 4 | 76.8–78.4 | 78.0 |
| 6 | 75.2–77.6 | — |
| 8 | 74.0–76.8 | — |

Then add one or two lines of text, for example: "Your 7-day mean is 78.0 kg (last 7 days, 6 weigh-ins), within the expected range. Next milestone: 77 kg, expected between week 4 and week 8 of the original range. Sessions: 11 of 12 planned in the last 4 weeks."

**In plain text only**, give the same three facts: current trend with period, position relative to the expected range, and the next milestone with its week range.

In German answers write the numbers the German way ("78,0 kg").

## Milestones and framing

- Split long goals into sub-goals every 4–6 weeks. In children with maths difficulties, proximal sub-goals produced progress, self-efficacy and interest, while distant goals alone "had no demonstrable effects" (Moderate for the principle, indirect population) (Bandura & Schunk 1981, J Pers Soc Psychol, https://doi.org/10.1037/0022-3514.41.3.586).
- Give a head start by counting steps already done, such as the finished intake or the first workout. In the goal-gradient study, café customers bought coffee faster as they neared a free coffee, and a 12-stamp card with 2 bonus stamps was filled faster than a plain 10-stamp card (Kivetz, Urminsky & Zheng 2006, J Mark Res, https://doi.org/10.1509/jmkr.43.1.39).
- Motivation can sag in the middle of a goal, depending on whether progress is framed from the start or from the end (Bonezzi, Brendl & De Angelis 2011, Psychol Sci, https://doi.org/10.1177/0956797611404899). When commitment was uncertain, emphasising what was done ("to date") increased adherence. When commitment was certain, emphasising what remained ("to go") did (Koo & Fishbach 2008, J Pers Soc Psychol, https://doi.org/10.1037/0022-3514.94.2.183). So early on, show what has been done. Around the midpoint, if the user is committed, show what remains.

The goal-gradient and framing evidence comes from consumer and lab tasks, not from exercise or body-composition goals (Limited to Moderate, indirect). Use it as a design default, not as a proven effect in fitness.

## Safety and language

### Watch for warning signs

Stop optimising, point out the observation neutrally, and refer to a doctor or registered dietitian when the data or the conversation show:

- weight dropping faster than the plausible band for several weeks, or very low logged intake;
- compensatory exercise, a missing period, recurring injuries or infections;
- fear of foods, binge eating or vomiting, rigid rules, or distress about the body.

Physique athletes have a raised risk of eating and body-image disorders (Helms, Aragon & Fitschen 2014, JISSN, https://doi.org/10.1186/1550-2783-11-20). With such signs, do not encourage daily weighing or a tighter chart, because the self-weighing evidence excluded people with eating disorders (Zheng 2015). Offer a behaviour-only view instead (sessions, meals, sleep) and suggest professional support. In pregnancy, breastfeeding, diabetes, kidney disease, a history of eating disorders and for minors, set no weight-rate or calorie targets and refer.

### Neutral weight language

- Use "weight", "body composition" and "health goals". Avoid "obese" and "fat" unless the user uses these words; in studies they were the least acceptable terms (Moderate) (Puhl 2020, Obes Rev, https://doi.org/10.1111/obr.13008).
- Weight stigma causes physical and psychological harm and reduces quality of care. An international consensus calls for respectful, evidence-based language (Rubino et al. 2020, Nat Med, https://doi.org/10.1038/s41591-020-0803-x).
- Describe a plateau or a rise as data ("the trend has been flat for 2 weeks"), never as failure.

### Expectations and false hope

- 60 women with obesity set goal weights 32 % below their weight on average. A 17 kg loss would have "disappointed" them. After 48 weeks and 16 kg lost, 47 % had not reached even their "disappointed" weight (Moderate) (Foster et al. 1997, J Consult Clin Psychol, https://doi.org/10.1037/0022-006X.65.1.79).
- Unrealistic expectations about the speed, amount and ease of change feed a cycle of failed attempts, the "false hope syndrome" (Limited to Moderate) (Polivy & Herman 2002, Am Psychol, https://doi.org/10.1037/0003-066x.57.9.677).
- How initial expectations relate to weight loss, regain or dropout is "largely unclear" (Limited) (Crawford & Glover 2012, Br J Health Psychol, https://doi.org/10.1111/j.2044-8287.2011.02059.x). Discussing unrealistic expectations at the start is still recommended (Burgess, Hassmén & Pumpa 2017, Clin Obes, https://doi.org/10.1111/cob.12183).

So the first goal is a behaviour goal. Outcomes appear as ranges with individual spread. Never promise kilograms or a date. Charts show corridors and ranges, not a single line ending on a single day.
