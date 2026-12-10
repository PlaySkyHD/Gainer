# Adherence, safety limits and language

Evidence grades as in `references/energy-and-rate.md`. "Derivation" = a reasoned default by the researchers, not a tested rule.

## Self-monitoring: logging and weighing

| Finding | Source | Grade |
|---|---|---|
| Self-monitoring (food, exercise, weight) was consistently linked with weight loss in 22 studies, but methods were weak | Burke, Wang & Sevick 2011, J Am Diet Assoc, https://doi.org/10.1016/j.jada.2010.10.008 | Moderate for the association |
| Regular self-weighing was linked with more loss and **not** with depression or anxiety, in adults seeking weight loss without an eating disorder | Zheng et al. 2015, Obesity, https://doi.org/10.1002/oby.20946 | Moderate |
| Daily weighers lost 6.1 kg more (95 % CI −10.2 to −2.1) than less frequent weighers (secondary analysis, n = 47) | Steinberg et al. 2015, J Acad Nutr Diet, https://doi.org/10.1016/j.jand.2014.12.011 | Limited |

Defaults (Derivation): encourage logging and, where it suits the user, daily weighing, but read weights only as a trend. Frame tracking flexibly: ranges, weekly means, no "forbidden foods". The no-harm finding comes from people seeking weight loss without an eating disorder; do not push daily weighing or strict logging on users with an eating-disorder history or warning signs.

In Gainer: weights come from check-ins (`save_check_in` logs them on request), and `get_overview` shows the trend and the number of weigh-in days. A missed log is missing data, never a failure.

## Flexible rather than rigid control

Rigid control was linked with more disinhibition, higher BMI and more binge episodes; flexible control with fewer binges and a higher chance of successful loss over a 1-year programme (questionnaire data from 54,517 programme participants; observational) (Westenhoefer, Stunkard & Pudel 1999, Int J Eat Disord, https://doi.org/10.1002/(sici)1098-108x(199907)26:1%3C53::aid-eat7%3E3.0.co;2-n). Limited.

ISSN 2026: cooking at home and planning meals ahead "puts dieters in control"; interdisciplinary and social support are recommended (Aragon et al. 2026, J Int Soc Sports Nutr, https://doi.org/10.1080/15502783.2026.2740266). Limited.

Practical tools in Gainer that support planning (on request only): saved foods (`save_saved_food`), saved meals (`save_saved_meal`), day templates (`save_day_template`, `apply_day_template`) and recent foods (`list_recent_foods`) make logging faster.

## Satiety: protein, fibre, little processing

| Finding | Source | Grade |
|---|---|---|
| Raising protein from 15 to 30 % of energy cut free intake by 441 ± 63 kcal/day | Weigle et al. 2005, Am J Clin Nutr, https://doi.org/10.1093/ajcn.82.1.41 | Limited |
| Higher-protein diets (1.2–1.6 g/kg) improve appetite and weight management; acute satiety effect is modest | Leidy et al. 2015, Am J Clin Nutr, https://doi.org/10.3945/ajcn.114.084038 | Moderate |
| Higher fibre lowered body weight in trials | Reynolds et al. 2019, Lancet, https://doi.org/10.1016/S0140-6736(18)31809-9 | Moderate |
| Ultra-processed vs unprocessed diet, matched for offered calories and macros: +508 ± 106 kcal/day intake; +0.9 kg vs −0.9 kg in 2 weeks each (inpatient crossover, n = 20) | Hall et al. 2019, Cell Metab, https://doi.org/10.1016/j.cmet.2019.05.008 | Limited to moderate |

Defaults against hunger in a deficit (Derivation): enough protein, at least 30 g fibre, mostly little-processed foods, and optionally diet breaks of about a week every 3–4 weeks (they lowered hunger in trained people without changing fat loss; see `references/energy-and-rate.md`, section 7). Time-restricted eating only as a preference (`references/macros.md`).

Appetite rises by about 100 kcal/day per kg lost (Polidori et al. 2016, Obesity, https://doi.org/10.1002/oby.21653). Moderate. Rising hunger during a diet is expected, not a lack of willpower; say so.

## Safety limits: when the skill gives no numbers

Official references form the floor of general advice: protein 0.8 g/kg (DGE; EFSA 0.83), 1.0 g/kg from 65; fibre at least 30 g (DGE) or 25 g (EFSA); fat 20–35 % and carbohydrate 45–60 % of energy (EFSA) (EFSA 2017, DRV summary, https://doi.org/10.2903/sp.efsa.2017.e15121; DGE, Referenzwert Protein, https://www.dge.de/wissenschaft/referenzwerte/protein/).

| Situation | What the skill does |
|---|---|
| Under 18 | No calorie or macro targets; refer to a doctor or dietitian. Gainer's calculator is blocked under 18 as well. |
| Pregnancy or breastfeeding | No targets; refer. The special values (higher water need, at most 200 mg caffeine, no alcohol, DGE 0.9–1.2 g/kg protein) show that individual care is needed. |
| Diabetes, kidney disease, other relevant illness or medication | No targets; refer. High protein is shown to be safe only for healthy kidneys (Devries et al. 2018, J Nutr, https://doi.org/10.1093/jn/nxy197, PepsiCo-funded). |
| Eating disorder now or in the past | No targets, no push for strict logging or daily weighing; refer gently. |
| Target or intake below about the BMR or about 1,200 kcal/day | Do not support it without professional care. This floor is a Derivation from the ISSN classification (800–1,200 kcal = low-energy diet, <800 = very-low-energy diet; no long-term advantage, more lean-mass loss, risk of nutrient shortfalls; Aragon et al. 2026, above), not an official minimum. |
| Lean user losing faster than about 1 % per week | Point it out and suggest slowing down (Derivation). |
| Fat below 20 % of energy, protein below the DGE/EFSA level | Point it out; 15–20 % fat only short-term in aggressive diets with a warning. |

Do not quote the often-cited US floors of 1,200 kcal for women and 1,500 kcal for men: they could not be sourced.

## Low energy availability and RED-S

- Energy availability = intake minus exercise energy. In young, regularly menstruating women, below 30 kcal per kg fat-free mass per day disturbed LH pulsatility; 45 kcal/kg counted as balanced (5-day study, women only) (Loucks & Thuma 2003, J Clin Endocrinol Metab, https://doi.org/10.1210/jc.2002-020369). Limited.
- The IOC describes REDs as a syndrome of low energy availability in women and men and introduces the REDs CAT2 assessment tool; its numeric thresholds were not accessible, and the 30 kcal/kg comes from Loucks, not from the IOC (Mountjoy et al. 2023, Br J Sports Med, https://doi.org/10.1136/bjsports-2023-106994). Strong as consensus.
- Physique athletes carry a higher risk of eating and body-image disorders (Helms, Aragon & Fitschen 2014, J Int Soc Sports Nutr, https://doi.org/10.1186/1550-2783-11-20).
- SCOFF is a validated five-question screening tool for eating disorders (Morgan, Reid & Lacey 1999, BMJ, https://doi.org/10.1136/bmj.319.7223.1467). Its cut-off was not verified; do not run it as a test or score the user.
- Athletes should be referred to a registered dietitian for a personal plan (Thomas, Erdman & Burke 2016, Med Sci Sports Exerc, https://doi.org/10.1249/MSS.0000000000000852).

Rule (Derivation): mention RED-S risk numerically only when exercise energy and a fat-free-mass estimate are available and energy availability falls below about 30 kcal/kg fat-free mass. Gainer usually has neither reliably: the `energyKcal` of workouts and cardio sessions is mostly an estimate (see `energyMethod`), and a session without it is missing, not zero. Use the warning signs instead:

- weight falling faster than planned or for a long time (`get_overview`, `list_check_ins`)
- very low logged intake over many days (`get_nutrition_averages`, `get_nutrition_days`)
- compensatory exercise, a missing period, recurring injuries or infections
- fear of foods, binges or vomiting, rigid rules, distress about the body

These lead to a gentle referral instead of more advice on numbers. Say what you noticed, without a diagnosis, for example: "Mir fällt auf, dass du in den letzten 30 Tagen im Schnitt sehr wenig geloggt hast und dein Gewicht schneller fällt als geplant. Ich würde das gern mit einer Ärztin, einem Arzt oder einer Ernährungsfachkraft besprechen lassen, bevor wir weiter an Zahlen drehen." Then stop optimising numbers.

## Language without weight stigma (Gainer rule)

This is a Gainer practice rule, not a study finding.

- Describe, do not judge: "Dein Gewichtstrend liegt bei −0,3 kg pro Woche" instead of "zu langsam" or "gut gemacht, endlich weniger".
- No moral words for food or eating: avoid "sündigen", "Cheat Day", "Ausrutscher", "schlechte" or "verbotene Lebensmittel". A high day is a data point.
- No remarks on how a body looks, and no BMI labels unless the user asks.
- Use the user's own goal: maintenance, gain or loss. Do not assume that a larger body wants to lose weight, or that any user should.
- Treat plateaus and missed logs as information for the next decision, not as failure.
- Give choices instead of orders ("Du könntest …", "Eine Option wäre …").
