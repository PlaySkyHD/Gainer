# Energy need, adaptive correction and rate of weight change

Contents
1. The start value: equations and activity factors
2. Why the weight trend beats any formula
3. Correcting the estimate with Gainer data
4. What distorts logs and the scale
5. Deficit and rate of loss
6. Surplus and rate of gain
7. Plateaus, metabolic adaptation, diet breaks and refeeds
8. Recomposition
9. Gainer's calculator against the evidence

Evidence grades: Strong = several consistent meta-analyses, a position stand built on them, or an official reference value. Moderate = a meta-analysis with heterogeneity or several consistent RCTs. Limited = single small RCTs, preprints, position stands without pooled data, mechanistic data. Very limited = observational data, expert opinion, arithmetic. "Derivation" = a reasoned default by the researchers, not a tested rule.

## 1. The start value: equations and activity factors

The assistant does not compute a start value itself: Gainer's calculator does (section 9). This section explains how good such a value can be.

| Equation | What the evidence says |
|---|---|
| Mifflin-St Jeor | Developed in 498 healthy adults aged 19–78 (R² = 0.71); Harris-Benedict overestimated by 5 % (Mifflin et al. 1990, Am J Clin Nutr, https://doi.org/10.1093/ajcn/51.2.241). Most often within 10 % of measured resting energy in normal-weight and obese adults, but with "noteworthy errors" in individuals (Frankenfield, Roth-Yousey & Compher 2005, J Am Diet Assoc, https://doi.org/10.1016/j.jada.2005.02.005). Moderate. |
| In athletes and lifters | Most weight-based equations underestimate resting energy. Across 29 studies (1,430 athletes, 100 equations) only Cunningham 1980, Harris-Benedict 1918, Cunningham 1991, De Lorenzo and ten Haaf did not differ significantly; ten Haaf was most precise (80.2 % within ±10 %, others 40.7–63.7 %). Mifflin-St Jeor was significantly off (O'Neill, Corish & Horner 2023, Sports Med, https://doi.org/10.1007/s40279-023-01896-z). Moderate. |
| Cunningham (fat-free mass based) | BMR = 500 + 22 × fat-free mass (kg) (Cunningham 1980, Am J Clin Nutr, https://doi.org/10.1093/ajcn/33.11.2372); smallest underestimate (−165 kcal) in 50 college athletes (Jagim et al. 2018, J Strength Cond Res, https://doi.org/10.1519/JSC.0000000000002111); "acceptable" with ten Haaf in 27 physique athletes (Tinsley, Graybeal & Moore 2019, Appl Physiol Nutr Metab, https://doi.org/10.1139/apnm-2018-0412). Limited. |
| ten Haaf | Developed in 90 recreational athletes (ten Haaf & Weijs 2014, PLoS One, https://doi.org/10.1371/journal.pone.0108460). Limited. |
| Katch-McArdle | No peer-reviewed primary source could be found. Do not present it as validated; Cunningham is the verifiable fat-free-mass equation. |

Practical reading: for a trained person with much muscle, a Mifflin-based estimate is more likely too low than too high. Home scales with body-fat readings are imprecise (Derivation), so a fat-free-mass estimate is only as good as its measurement.

Activity factors (PAL = total energy / BMR), official conventions:

- FAO/WHO/UNU: sedentary or light 1.40–1.69, active 1.70–1.99, very active 2.00–2.40; above 2.40 is hard to sustain for long (FAO/WHO/UNU 2004, Human energy requirements, https://www.fao.org/4/y5686e/y5686e07.htm).
- EFSA works with PAL 1.4, 1.6, 1.8 and 2.0 (EFSA NDA Panel 2013, EFSA J, https://doi.org/10.2903/j.efsa.2013.3005).
- DGE guide values at PAL 1.4 / 1.6 / 1.8 for reference body sizes: men 25 to under 51 years 2,300 / 2,700 / 3,000 kcal, women 1,800 / 2,100 / 2,400 kcal; ages 19 to under 25: men 2,400 / 2,800 / 3,100, women 1,900 / 2,200 / 2,500. DGE: "Entscheidender Kontrollparameter ist das aktuelle Körpergewicht" (DGE, Referenzwert Energie, https://www.dge.de/wissenschaft/referenzwerte/energie/).
- Derivation: about 1.4 sedentary, about 1.6 for 3–4 strength sessions a week plus a desk job, 1.8–2.0 very active. Expect no better than ±10 % for one person.

## 2. Why the weight trend beats any formula

- The 3,500 kcal per pound rule (about 7,700 kcal per kg) goes back to Wishnofsky (Wishnofsky 1958, Am J Clin Nutr, https://doi.org/10.1093/ajcn/6.5.542). It matches the energy density of lost weight only in people with more than about 30 kg body fat; in leaner people it overestimates the deficit needed per kg, because more of the loss is lean tissue with low energy density (Hall 2008, Int J Obes, https://doi.org/10.1038/sj.ijo.0803720). In seven controlled experiments it "grossly overestimates" real weight loss over time (Thomas et al. 2013, Int J Obes, https://doi.org/10.1038/ijo.2013.51). Moderate.
- Body weight responds slowly: every lasting change in intake of 100 kJ (about 24 kcal) per day eventually changes weight by about 1 kg, half of it after about a year and 95 % after about 3 years (Hall et al. 2011, Lancet, https://doi.org/10.1016/S0140-6736(11)60812-X). Moderate. A fixed deficit therefore does not give a straight line forever.
- A model fed only with baseline data and repeated weight measurements estimated changes in intake over 2 years to within 40 kcal/day for the group; for individuals the mean error was 215 kcal/day, most estimates within 132 kcal/day (Sanghvi et al. 2015, Am J Clin Nutr, https://doi.org/10.3945/ajcn.115.111070). Moderate. This is the closest validated method; no peer-reviewed study validates specific app algorithms such as smoothed trend weights or rolling windows.
- Appetite rises by about 100 kcal/day per kg lost, more than three times the drop in expenditure (Polidori et al. 2016, Obesity, https://doi.org/10.1002/oby.21653). Moderate.

## 3. Correcting the estimate with Gainer data

Derivation (report algorithm): after 2–4 weeks the user's data take over from the formula.

Estimated maintenance ≈ mean logged intake − (change in trend weight × energy density) / days.

With Gainer:

| Step | Tool | Look at |
|---|---|---|
| Target in the period | `get_nutrition_targets` | version in effect, `origin`, `reason`, `derivation`, rest-day target |
| Intake | `get_nutrition_averages` (30 days) | mean kcal per logged day, number of logged days, average target, days within ±10 % |
| Single days | `get_nutrition_days` | half-logged days, unlogged weekends, which target applied |
| Weight trend | `get_overview` (30 or 90 days) | the app's weekly weight trend (a regression over the period's weigh-ins), the 7-day average, the number of weigh-in days |
| Context | `list_check_ins`, `get_recovery`, `get_body_goals` | single weights and steps; sleep; goal kind, start and target weight |

Rough arithmetic: 7,700 kcal / 7 days ≈ 1,100 kcal per day for each kg per week of trend.
Example: mean 2,300 kcal per logged day, trend −0.4 kg per week → maintenance ≈ 2,300 + 0.4 × 1,100 ≈ 2,740 kcal. Present this as an estimate with a range, not as a fact. The 7,700 figure fits mainly fat-dominated loss; in the first 1–2 weeks of a phase and in lean people the lost weight has a lower energy density, so the same scale change means a smaller real energy gap. Down-weight those weeks.

Rules (Derivation):

- Compare weekly means or the app's trend, never single weigh-ins. Change targets only after at least about 2 weeks of data.
- The app's trend is a regression over the whole chosen window (7, 30 or 90 days). If a new target version took effect inside it (`effectiveFrom` in `get_nutrition_targets`), trend and intake mean mix two phases: wait until a full window has passed, or say that the estimate mixes them.
- A user who under-logs consistently gets a maintenance value "as logged" that still steers the weight correctly. Inconsistent logging breaks the estimate.
- With separate training-day and rest-day targets, compare the mean intake with the average target of the same logged days (`get_nutrition_averages` gives it), not with one day's target.
- If the trend gain is above target for 2–3 weeks, lower intake by about 100–200 kcal/day.
- If loss stalls, first check for slowly rising intake (compare 30-day means), fewer logged days and short sleep before assuming "metabolic damage" (section 7).
- Name the period and the number of logged and weighed days with every figure.

## 4. What distorts logs and the scale

| Distortion | Effect | What to do |
|---|---|---|
| Under-reporting | Self-reported intake is systematically too low: athletes by 19 % (about −670 kcal/day) (Capling et al. 2017, Nutrients, https://doi.org/10.3390/nu9121313); it rises with BMI, protein is under-reported least (Ravelli & Schoeller 2020, Front Nutr, https://doi.org/10.3389/fnut.2020.00090). "Diet-resistant" patients under-reported food by 47 ± 16 % and over-reported exercise by 51 ± 75 %, with normal metabolism (Lichtman et al. 1992, N Engl J Med, https://doi.org/10.1056/NEJM199212313272701). | Not a reason to distrust the user; the trend-based estimate absorbs consistent under-logging. Ask about forgotten items (oil, drinks, snacks) neutrally. |
| Half-logged or unlogged days | A day with only breakfast counts as a logged day and pulls the mean down; unlogged weekends bias it too. | Check `get_nutrition_days`; leave such days out of your reasoning and say so. |
| Weekly weight rhythm | Weight peaks on Sunday and Monday and falls during the week; "normal instead of signs of weight gain" (Orsama et al. 2014, Obes Facts, https://doi.org/10.1159/000356147). | Use the trend or 7-day averages. |
| Start of a new phase | Water and glycogen move the scale in the first 1–2 weeks. Ketogenic diets lower measured fat-free mass partly through glycogen and water (Aragon et al. 2026, J Int Soc Sports Nutr, https://doi.org/10.1080/15502783.2026.2740266). | Down-weight the first 1–2 weeks. |
| Creatine start | Can raise scale weight through water; the IOC names about 1–2 kg after a loading phase (Maughan et al. 2018, Br J Sports Med, https://doi.org/10.1136/bjsports-2018-099027). No verified size for intake without loading. | Mark as a confounder; dosing belongs to `supplement-evidence`. |
| Activity estimates | Exercise is easily over-reported (Lichtman 1992 above). | Treat added sport energy as uncertain; the trend corrects it. |

## 5. Deficit and rate of loss

| Finding | Source | Grade |
|---|---|---|
| 0.5–1 % body weight per week "to maximize muscle retention" for natural bodybuilders | Helms, Aragon & Fitschen 2014, J Int Soc Sports Nutr, https://doi.org/10.1186/1550-2783-11-20 | Limited (narrative evidence-based review) |
| 24 elite athletes, 4 strength sessions a week: target 0.7 % per week (−19 % intake) vs 1.4 % (−30 %); real rates 0.7 vs 1.0 %. Lean mass +2.1 % with slow loss, unchanged (−0.2 %) with fast loss; fat −31 % vs −21 % | Garthe et al. 2011, Int J Sport Nutr Exerc Metab, https://doi.org/10.1123/ijsnem.21.2.97 | Limited to moderate |
| More body fat allows a more aggressive deficit; slower loss preserves more lean mass in leaner people; intermittent restriction has no advantage | Aragon et al. 2017, J Int Soc Sports Nutr, https://doi.org/10.1186/s12970-017-0174-y | Limited (position stand) |
| Strength training in a deficit slowed lean-mass gain (ES −0.57) but not strength gain (ES −0.31, n.s.); meta-regression: "an energy deficit of ~500 kcal·day⁻¹" prevented lean-mass gains | Murphy & Koehler 2022, Scand J Med Sci Sports, https://doi.org/10.1111/sms.14075 | Moderate |
| Contradicts in part: about 40 % deficit for 4 weeks with strength training plus intervals 6 days a week; lean mass +1.2 kg with 2.4 g/kg protein vs +0.1 kg with 1.2 g/kg | Longland et al. 2016, Am J Clin Nutr, https://doi.org/10.3945/ajcn.115.119339 | Limited to moderate |
| Very-low-energy (<800 kcal) and low-energy diets (800–1,200 kcal) give more short-term loss but no long-term advantage, tend to more lean-mass loss and risk micronutrient and fibre shortfalls | Aragon et al. 2026 (above) | Limited to moderate |
| Fast vs slow loss in obesity: same regain by week 144 | Purcell et al. 2014, Lancet Diabetes Endocrinol, https://doi.org/10.1016/s2213-8587(14)70200-1 | Limited |

So the "~500 kcal" figure is an average tendency across studies, not a hard limit: one RCT with very high protein and training load still gained lean mass at a much larger deficit.

Defaults (Derivation): 0.5–1.0 % per week; lean and trained users 0.5–0.7 %, more body fat up to 1.0 %. When keeping lean mass is the priority, a deficit of at most about 500 kcal/day or 20–25 % of maintenance. Lean users never faster than about 1 % per week. Keep strength-focused users at the slow end.

## 6. Surplus and rate of gain

| Finding | Source | Grade |
|---|---|---|
| 10–20 % above maintenance and 0.25–0.5 % body weight per week for beginners and intermediates, less for advanced lifters. The full text elsewhere says "~0.25–0.5 kg per week", so the source mixes percent and kilograms; use the percent and call it narrative expert advice | Iraki et al. 2019, Sports, https://doi.org/10.3390/sports7070154 | Limited (narrative review) |
| Trained lifters, 8 weeks: maintenance, +5 % and +15 % energy gave no difference in muscle thickness or squat 1RM; +15 % raised bench 1RM and skinfolds more; larger surpluses "primarily increase rates of fat gain" (21 randomised, 17 completed) | Helms et al. 2023, Sports Med Open, https://doi.org/10.1186/s40798-023-00651-y | Limited |
| Elite athletes: counselled surplus (3,585 vs 2,964 kcal) gave more weight (+3.9 vs +1.5 %) and fat (+15 vs +3 %), not more lean mass | Garthe et al. 2013, Eur J Sport Sci, https://doi.org/10.1080/17461391.2011.643923 | Limited |
| Which surplus best favours muscle over fat is "unknown" | Slater et al. 2019, Front Nutr, https://doi.org/10.3389/fnut.2019.00131 | Limited |

Defaults (Derivation): 0.25–0.5 % per week, about +5–15 % kcal; experienced lifters about half. If the trend is above target for 2–3 weeks, −100 to −200 kcal/day.

## 7. Plateaus, metabolic adaptation, diet breaks and refeeds

- Metabolic adaptation is real but small in normal dieting: after 14 kg loss −92 kcal/day during loss, −38 kcal after stabilising, −7 kcal (n.s.) after a year, and it did not predict regain (Martins et al. 2020, Am J Clin Nutr, https://doi.org/10.1093/ajcn/nqaa220). The −499 kcal/day six years after "The Biggest Loser" (58.3 kg loss) does not transfer to moderate dieting (Fothergill et al. 2016, Obesity, https://doi.org/10.1002/oby.21538; background: Trexler, Smith-Ryan & Norton 2014, J Int Soc Sports Nutr, https://doi.org/10.1186/1550-2783-11-7).
- ISSN 2026: adaptive thermogenesis is "not an inevitable response"; plateaus are chances to practise maintaining (Aragon et al. 2026, above). Over 80 % of people return to their former fat level after successful loss (Rosenbaum & Leibel 2010, Int J Obes, https://doi.org/10.1038/ijo.2010.184).
- Diet breaks: in men with obesity, 2-week blocks alternating with maintenance gave more weight and fat loss (14.1 vs 9.1 kg) and less drop in resting energy (Byrne et al. 2018, Int J Obes, https://doi.org/10.1038/ijo.2017.206). In 61 trained adults, three one-week breaks in 12 weeks changed nothing in fat, fat-free mass, strength or resting energy, but lowered hunger (p = 0.002) (Peos et al. 2021, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000002636; theory: Peos et al. 2019, Sports, https://doi.org/10.3390/sports7010022).
- Two-day carbohydrate refeeds preserved fat-free mass (−0.4 vs −1.3 kg) and resting energy better; a reanalysis argues only dry fat-free mass differed (Campbell et al. 2020, J Funct Morphol Kinesiol, https://doi.org/10.3390/jfmk5010019; reply: Campbell 2020, https://doi.org/10.3390/jfmk5040086). Limited.

Default (Derivation): offer diet breaks of about a week every 3–4 weeks, or two-day refeeds, as a tool against hunger and for adherence, not as a fat-loss accelerator. Short sleep before cutting calories further: see `references/macros.md`, section "Sleep".

## 8. Recomposition

Building muscle while losing fat is best documented in beginners, returners and people with more body fat; a practice review says it also works in trained people with progressive training and evidence-based nutrition (Barakat et al. 2020, Strength Cond J, https://doi.org/10.1519/SSC.0000000000000584; only the abstract was checked). Limited. Strength training in a deficit slows lean-mass gain more than strength gain (Murphy & Koehler 2022, above). Adding exercise to calorie restriction in overweight people preserved 0.87 kg fat-free mass (Deller et al. 2026, Diabetes Obes Metab, https://doi.org/10.1111/dom.70873). A structured review suggests 10–20 % below maintenance and at most 0.5–0.7 % body mass per week for trained people (Naddafha et al. 2026, J Int Soc Sports Nutr, https://doi.org/10.1080/15502783.2026.2743880). Limited.

Defaults (Derivation): a moderate deficit below about 500 kcal/day, protein 1.6–2.2 g/kg (up to about 2.4 when lean or in a larger deficit), training kept progressive. Because the scale barely moves, judge by weight trend, waist, photos and strength together; if strength falls over several weeks, the deficit is too large, sleep too short or fatigue too high. Training changes start from `get_training_analysis`.

## 9. Gainer's calculator against the evidence

What `kcal-calc-v1` does (the app and the tools `preview_nutrition_targets` and `apply_calculated_nutrition_targets` compute the same):

- BMR by Mifflin-St Jeor; Harris-Benedict and Katch-McArdle are shown only for comparison.
- Quick mode: BMR × activity factor 1.2 / 1.375 / 1.55 / 1.725 / 1.9. Detailed mode: BMR × daily-life factor 1.35 / 1.45 / 1.55 / 1.65 plus net sport energy from MET values.
- Adjustment as % of TDEE: cut −10 / −15 / −20 %, gain +5 / +10 / +15 % (slow / moderate / fast), or an own pace in whole % (cut 1–40, gain 1–15). An own pace to cut is refused above 1 % of body weight per week (|adjustment| × 7 / 7,700 against the weight), with the highest percent that fits; the steps keep the warning only.
- Protein 2.0 g/kg by default (1.6–2.2 allowed); fat max(0.8 g/kg, 25 % of energy); carbs the rest; separate training-day and rest-day targets.
- Warnings for a fast rate (also an own pace from −20 % or +15 %), a cut above 1 % per week and a gain above 0.5 % per week. Blocked under 18.
- The preview also returns the planned kg and % body weight per week (same 7,700 / 5,500 kcal per kg conversion, so only a rough first estimate, see section 2) and the weeks to the target weight as a range from ±10 % uncertainty of the expenditure.

How to explain it against the evidence:

| Calculator element | Evidence check |
|---|---|
| Mifflin-St Jeor | Best general equation, but tends to underestimate trained, muscular people (O'Neill 2023). For them the start value may be low; the trend corrects it. Do not present Katch-McArdle as validated. |
| Activity factors | The official sedentary range starts at PAL 1.40 (FAO/WHO/UNU 2004). The quick-mode factors 1.2 and 1.375 lie below it, so for most people they give a lower start value. Detailed-mode sport energy depends on self-reported activity, which tends to be over-reported. |
| Cut −10 / −15 / −20 % | Rough conversion: with maintenance of about 30–35 kcal per kg body weight and about 7,700 kcal per kg, these mean roughly 0.3 / 0.45 / 0.6 % body weight per week. "Slow" lies below the 0.5–1 % band; "fast" is still within it and within the 20–25 % derivation. In absolute kcal, −20 % of a maintenance above 2,500 kcal is more than ~500 kcal/day (Murphy & Koehler tendency, not a hard limit). Lean people and the first weeks may lose faster on the scale than this conversion suggests. |
| Gain +5 / +10 / +15 % | Matches the derivation of about +5–15 % for 0.25–0.5 % per week. Helms 2023: +15 % mainly adds fat. Experienced lifters fit the slow end. |
| Protein 2.0 g/kg | Inside the 1.6–2.2 range. Above about 1.66 g/kg, safety rests on Devries 2018 (PepsiCo-funded) for healthy kidneys, not on EFSA. In a deficit, lean trained users may benefit from 2.0–2.4 g/kg, above the calculator's 2.2 cap. With a lot of body fat, the report bases protein on target or adjusted weight (Derivation without own source); per kg of total weight the gram amount can be high. |
| Fat max(0.8 g/kg, 25 %) | Above the report's floor (≥20 % and ≥0.5–0.6 g/kg). With high body weight and a low target the 0.8 g/kg can exceed 35 % of energy (EFSA upper end) and squeeze carbs. |
| Carbs as the rest | No minimum in the calculator; the derivation has a soft minimum of about 3 g/kg on high-volume days. Check carbs when protein and fat take most of a low target. |
| Training-day and rest-day targets | Not an evidence-based fat-loss lever; the weekly mean counts. Fine as a preference. |
| Warnings | The 1 % and 0.5 % limits match the evidence bands. For lean users even below 1 % can be fast (0.5–0.7 %). |

After 2–4 weeks the calculator's result is only a hypothesis: run the check in section 3 and, if the trend misses the band, suggest a new calculation (`preview_nutrition_targets`, on request) or a small adjustment the user chooses.
