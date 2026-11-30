# Why the scale jumps: salt, water and glycogen

Read this when the user worries about a sudden rise or drop on the scale, asks whether a salty or high-carb meal made them gain fat, asks about water weight, or wants to "drop water" before a photo, weigh-in or competition.

Evidence grades as in `references/sodium-health.md`. "Derivation" marks a reasoned default of the researchers, not a tested rule.

## 1. The short answer

Day-to-day swings on the scale are mostly water and gut content, not fat. Judge body weight by the weekly trend, never by one morning.

## 2. Glycogen binds water

- Glycogen is stored with 3–4 parts water and drives weight swings early in a diet and the quick regain after carbohydrate loading (Kreitzman, Coxon & Szaz 1992, Am J Clin Nutr, https://doi.org/10.1093/ajcn/56.1.292S). Limited (n = 11).
- In muscle, each gram of glycogen is stored with at least 3 g of water (Fernández-Elías et al. 2015, Eur J Appl Physiol, https://doi.org/10.1007/s00421-015-3175-z; classic precursor: Olsson & Saltin 1970, Acta Physiol Scand, https://doi.org/10.1111/j.1748-1716.1970.tb04764.x). Limited.
- Ketogenic diets lower measured fat-free mass more than higher-carbohydrate diets, partly through glycogen and water, especially in short trials (Aragon et al. 2026, J Int Soc Sports Nutr, https://doi.org/10.1080/15502783.2026.2740266).

So a high-carb day refills glycogen and adds water; starting low-carb or a diet sheds it. Do not compute a kilogram figure from the size of the glycogen stores: the sources do not establish how large those stores are, so any "your glycogen weighs X kg" figure would be invented.

## 3. Salt and water: more complicated than "salt binds water"

- 32 men in a metabolic ward: with 550 instead of 50 mmol sodium per day, plasma volume rose by 315 ml, but total body water and body weight did not rise (Heer et al. 2000, Am J Physiol Renal Physiol, https://doi.org/10.1152/ajprenal.2000.278.4.F585). Limited.
- In Mars500 simulations with fixed salt intake, body sodium swung by 200–400 mmol in roughly monthly rhythms without changes in weight (Rakova et al. 2013, Cell Metab, https://doi.org/10.1016/j.cmet.2012.11.013). More salt made the body conserve water and lowered drinking (Rakova et al. 2017, J Clin Invest, https://doi.org/10.1172/JCI88530). Limited.
- EFSA: sodium stored in bone, muscle and skin could explain why more sodium does not necessarily change body weight (EFSA NDA 2019, https://doi.org/10.2903/j.efsa.2019.5778).

Say: "A salty meal can add some water weight for a day or two; the size is variable and often small." Do not promise a fixed number of kilograms per gram of salt.

## 4. Normal fluctuations

- Body weight runs about 0.35 % higher at weekends than on weekdays, and about 1.35 % higher after Christmas, which was not fully lost in the following months (Turicchi et al. 2020, PLoS One, https://doi.org/10.1371/journal.pone.0232152). Moderate for the pattern.
- Weight is highest on Sunday and Monday and falls through the week; such weekend-weekday swings "should be considered as normal" (Orsama et al. 2014, Obes Facts, https://doi.org/10.1159/000356147). Limited.
- As a hydration marker, body weight only works against a baseline of at least 3 days (McDermott et al. 2017, J Athl Train, https://doi.org/10.4085/1062-6050-52.9.02).

Derivation:

- A jump of 0.5–2 kg after a day high in carbohydrates and salt that disappears within 2–4 days is not fat.
- Compare 7-day averages, weigh under the same conditions (morning, after the toilet, before eating and drinking), and compare like with like, Monday with Monday.
- In the first one or two weeks of a new diet or a switch to low-carb, part of the loss is glycogen and water; do not read it as the long-term rate.

## 5. Water and salt manipulation

- Bodybuilding peak week: water loading (65.4 % of competitors, 4–12 l per day), water restriction, and sodium restriction or loading are not shown to be effective or safe. Case reports describe hyperkalaemia, hyponatraemia, water intoxication and rhabdomyolysis with spironolactone, and severe hypokalaemia with loop diuretics (Escalante et al. 2021, BMC Sports Sci Med Rehabil, https://doi.org/10.1186/s13102-021-00296-y). Limited to Very limited.
- Extreme weight-making in combat sports can be dangerous (Reale et al. 2017, Eur J Sport Sci, https://doi.org/10.1080/17461391.2017.1297489; Reale et al. 2018, Int J Sport Nutr Exerc Metab, https://doi.org/10.1123/ijsnem.2017-0183). In 1997 three college wrestlers died of overheating and dehydration while cutting weight fast (CDC MMWR 1998, https://pubmed.ncbi.nlm.nih.gov/9480411/).

Derivation: for non-competitors, water or salt manipulation brings no fat-loss or visual benefit. Combined with diuretics it is dangerous. Do not plan it; refer competitors who want to cut weight to a doctor or a qualified sports dietitian, and anyone using diuretics to a doctor.

## 6. Reading Gainer data for a scale question

1. `get_overview` (7, 30 or 90 days) and `list_check_ins` for the weight entries. Use the weekly trend; a missing check-in is a missing value, not a change.
2. Compare the last days with the same weekday a week earlier and with the 7-day average.
3. `get_nutrition_days` for the days before the jump: unusually high carbohydrates or salt, a restaurant or party day, or a large late meal fit a water or gut-content swing. Salt totals are incomplete when entries have no salt value, and salt added in cooking is usually not logged; say so.
4. `list_workouts` or `list_cardio_sessions` for an unusually hard or long session the day before; `list_check_ins` for sleep if the user logs it.
5. Wait for the trend: if the 7-day average still rises after 2–4 days, look at intake versus target with the nutrition tools, not at salt.

Answer pattern: "Your weight on <day> was <x> kg, <y> kg above last week's average. The day before, you logged <carbs> g carbohydrates and <salt> g salt (only entries with a salt value counted). A jump like this after a carb- and salt-rich day usually fades within a few days and is water, not fat. Let's look at the 7-day average next week."
