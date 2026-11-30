# Practice: reading an amino acid table and reaching leucine per meal

Read this when the user shows an amino acid table or a protein powder label, asks how much leucine a food or meal has, wants a plant-based meal that reaches the per-meal target, or asks which foods give the most protein per calorie.

Everything computed here is a typical value from a food database, not the value of the user's product. Say so in the answer.

Evidence grades as in `references/amino-acids-and-diaas.md`.

## The FAO formula

- Digestible amino acid = mg amino acid per g protein × true ileal digestibility.
- DIAAS (%) = 100 × the lowest ratio of (digestible amino acid per g food protein) / (same amino acid per g reference protein).
- The same ratio without digestibility is the Amino Acid Score (AAS).
- Sources: FAO 2013, Dietary protein quality evaluation in human nutrition, FAO Food and Nutrition Paper 92, https://www.fao.org/ag/humannutrition/35978-02317b979a686a57aa4593304ffc17f06.pdf; Matthews et al. 2025, J Nutr, https://doi.org/10.1016/j.tjnut.2025.07.005.

Reference pattern for adults (mg per g protein): leucine 61, lysine 48, sulphur amino acids (Met + Cys) 23, tryptophan 6.6, histidine 16, isoleucine 30, threonine 25, valine 40, aromatic amino acids (Phe + Tyr) 41 (FAO 2013).

## Reading a label, step by step (Derivation)

1. Find the unit. If the table says "per 100 g protein", divide by 100 to get g per g protein and multiply by 1000 for mg/g. Example: "leucine 10.5 g/100 g protein" = 105 mg/g.
2. If the table says "per 100 g product", first divide each value by the product's protein per 100 g, then convert as in step 1.
3. Divide by the reference value. 105 / 61 = 1.72 for leucine, so leucine is not limiting.
4. Check lysine (48), sulphur amino acids (23) and above all tryptophan (6.6). A missing or zero tryptophan line points to collagen protein.
5. The lowest ratio is the limiting amino acid.
6. Leucine per serving = leucine per 100 g product × serving weight in g / 100. Aim for about 2.5–3 g per main meal (see `references/leucine-and-plant-protein.md`).

Limits:
- Without digestibility data this gives an AAS, not a DIAAS, and it overrates poorly digestible plant foods (Mathai, Liu & Stein 2017, Br J Nutr, https://doi.org/10.1017/S0007114517000125; Rutherfurd et al. 2015, J Nutr, https://doi.org/10.3945/jn.114.195438).
- No study shows that this hand calculation predicts MPS. It is a screening aid.
- Label accuracy and "amino spiking" of powders were not researched; do not make claims about them.

## Protein claims

- FAO proposes "source of protein" at 10 % of the reference value (50 g) per 100 g of solid food, 5 % per 100 ml, 5 % per 100 kcal or 10 % per serving; "high" is twice that; quality claims additionally need a DIAAS of about 75 (Strong as guidance, not EU law) (FAO 2013).
- Per 100 kcal that is "source" from 2.5 g and "high" from 5 g protein. Almost all pulses are "high" by amount but not by quality (DIAAS below 75) (Derivation).
- The EU thresholds commonly quoted for "source of protein" and "high protein" could not be verified. Do not state them as fact, and give no legal advice on labels.

## Typical values per 100 g as eaten (USDA, US samples)

Composition from USDA FoodData Central SR Legacy (https://fdc.nal.usda.gov/). The columns "protein per 100 kcal", "g food for 2.5 g leucine" and "kcal for 2.5 g leucine" were computed by the researchers (Derivation).

| Food | kcal | Protein g | Protein g per 100 kcal | Leucine g | Leucine % of protein | Lysine % | Met + Cys % | g food for 2.5 g leucine | kcal for 2.5 g leucine |
|---|---|---|---|---|---|---|---|---|---|
| Soy protein isolate | 335 | 88.3 | 26.4 | 6.78 | 7.7 | 6.0 | 2.5 | 37 | 123 |
| Gelatin, dry | 335 | 85.6 | 25.6 | 2.45 | 2.9 | 4.0 | 0.7 | 102 | 341 (tryptophan 0) |
| Light tuna, canned in water | 86 | 19.4 | 22.6 | 1.51 | 7.8 | 8.8 | 3.9 | 165 | 142 |
| Cod, cooked | 105 | 22.8 | 21.7 | 1.86 | 8.1 | 9.2 | 4.0 | 135 | 141 |
| Egg white, raw | 52 | 10.9 | 21.0 | 1.02 | 9.3 | 7.4 | 6.3 | 246 | 128 |
| Chicken breast, roasted | 165 | 31.0 | 18.8 | 2.33 | 7.5 | 8.5 | 4.0 | 107 | 177 |
| Pork tenderloin, roasted | 143 | 26.2 | 18.3 | 2.23 | 8.5 | 9.3 | 3.9 | 112 | 160 |
| Beef top sirloin, lean, broiled | 177 | 30.8 | 17.4 | 2.45 | 8.0 | 8.5 | 3.9 | 102 | 181 |
| Cottage cheese, 1 % fat | 72 | 12.4 | 17.2 | 1.27 | 10.3 | 8.1 | 3.9 | 196 | 141 |
| Ground beef 95 % lean, broiled | 174 | 26.3 | 15.1 | 2.05 | 7.8 | 8.3 | 3.6 | 122 | 212 |
| Tofu, firm, calcium sulphate | 144 | 17.3 | 12.0 | 1.39 | 8.1 | 5.1 | 1.6 | 180 | 259 |
| Tofu, firm, nigari | 78 | 9.0 | 11.6 | 0.73 | 8.1 | 5.1 | 1.5 | 343 | 268 |
| Salmon, farmed, cooked | 206 | 22.1 | 10.7 | 1.80 | 8.1 | 9.2 | 4.0 | 139 | 287 |
| Tempeh | 192 | 20.3 | 10.6 | 1.43 | 7.0 | 4.5 | 1.8 | 175 | 336 |
| Plain yogurt, skim | 56 | 5.7 | 10.2 | 0.58 | 10.1 | 9.0 | 3.9 | 433 | 243 |
| Skim milk | 34 | 3.4 | 9.9 | 0.32 | 9.5 | 8.4 | 3.2 | 784 | 266 |
| Edamame, prepared | 121 | 11.9 | 9.8 | 0.75 | 6.3 | 6.3 | 2.2 | 336 | 406 |
| Mozzarella, part skim | 254 | 24.3 | 9.6 | 2.37 | 9.7 | 10.2 | 3.4 | 106 | 268 |
| Egg, whole, hard-boiled | 155 | 12.6 | 8.1 | 1.08 | 8.5 | 7.2 | 5.4 | 233 | 360 |
| Lentils, boiled | 116 | 9.0 | 7.8 | 0.65 | 7.3 | 7.0 | 2.2 | 382 | 443 |
| Kidney beans, boiled | 127 | 8.7 | 6.8 | 0.74 | 8.5 | 7.0 | 2.2 | 340 | 431 |
| Black beans, boiled | 132 | 8.9 | 6.7 | 0.71 | 8.0 | 6.9 | 2.6 | 353 | 466 |
| Green peas, boiled | 84 | 5.4 | 6.4 | 0.32 | 6.0 | 5.9 | 2.1 | 781 | 656 |
| Soy drink, unfortified | 54 | 3.3 | 6.1 | 0.19 | 5.7 | 4.0 | 0.8 | 1344 | 726 |
| Hemp seeds, hulled | 553 | 31.6 | 5.7 | 2.16 | 6.9 | 4.0 | 5.1 | 116 | 639 |
| Chickpeas, boiled | 164 | 8.9 | 5.4 | 0.63 | 7.1 | 6.7 | 2.7 | 396 | 650 |
| Pumpkin seeds, dried | 559 | 30.2 | 5.4 | 2.42 | 8.0 | 4.1 | 3.1 | 103 | 578 |
| Oats, dry | 389 | 16.9 | 4.3 | 1.28 | 7.6 | 4.2 | 4.3 | 195 | 757 |
| Pasta, cooked | 158 | 5.8 | 3.7 | 0.43 | 7.5 | 2.3 | 3.0 | 576 | 910 |
| Quinoa, cooked | 120 | 4.4 | 3.7 | 0.26 | 5.9 | 5.4 | 3.6 | 958 | 1149 |
| Peanut butter, smooth | 598 | 22.2 | 3.7 | 1.55 | 7.0 | 3.1 | 2.2 | 162 | 967 |
| Almonds | 579 | 21.2 | 3.7 | 1.47 | 7.0 | 2.7 | 1.8 | 170 | 983 |
| Whole-wheat bread | 278 | 8.4 | 3.0 | 0.57 | 6.8 | 2.9 | 3.8 | 436 | 1211 |
| Brown rice, cooked | 123 | 2.7 | 2.2 | 0.21 | 7.8 | 3.6 | 3.2 | 1168 | 1437 |
| Potato, baked flesh | 93 | 2.0 | 2.1 | 0.12 | 6.0 | 6.1 | 2.9 | 2119 | 1970 |

- These are US samples. German database values (for example quark or Harzer cheese) and amino acid data for seitan, mycoprotein and whey powder are missing.
- Pulses are about 7 % lysine and 2–2.7 % Met + Cys; cereals about 2–4 % lysine and 3–4 % Met + Cys. That is why pulses and grains complement each other.

## Plant-only meals that reach about 2.5 g leucine (Derivation from USDA values)

| Meal | Leucine | Protein | kcal |
|---|---|---|---|
| 200 g firm tofu (calcium sulphate) + 150 g cooked brown rice | 3.1 g | 38.6 g | 473 |
| 150 g tempeh + 100 g cooked chickpeas | 2.8 g | 39.3 g | 452 |
| 60 g oats + 30 g soy protein isolate + 250 ml unsweetened soy drink | 3.3 g | 44.8 g | 469 |
| 200 g cooked lentils + 200 g cooked pasta + 20 g pumpkin seeds | 2.7 g | 35.7 g | 660 |
| 250 g cooked kidney beans + 100 g whole-wheat bread | 2.4 g (just under) | 30.1 g | 596 |
| For comparison: 120 g roasted chicken breast | 2.8 g | 37.2 g | 198 |

What follows (Derivation):
- Soy foods and isolates (soy, pea, potato) reach the target with moderate calories. Pulses plus grains get there too, but need about 450–650 kcal per meal.
- That fits maintenance or a surplus, but is hard in a big deficit, so vegan dieters benefit most from tofu, tempeh or isolates.
- Seitan is wheat gluten and therefore lysine-limited; pair it with pulses or soy.
- When you present these meals, say they are calculations from typical database values, not measured meals.

## Protein density bands for planning (Derivation)

| Protein per 100 kcal | Foods |
|---|---|
| 15 g or more | lean fish, poultry, lean meat, egg white, low-fat cottage cheese or quark, protein isolates |
| 9–13 g | tofu, tempeh, salmon, skim dairy, edamame, mozzarella |
| 5–8 g | whole eggs, lentils, beans, chickpeas, seeds |
| under 5 g | grains, nuts and nut butters, potatoes |

## Using the user's Gainer data with these tables

- Gainer stores protein grams per entry, not amino acids. To estimate leucine for a logged meal, add up the protein grams of that meal's entries from `get_nutrition_days`, match each food to the closest row above, and multiply protein by its leucine share. Present the result as an estimate from typical values.
- For a product the user names or scans, `search_foods` or `get_food_by_barcode` give its protein per 100 g; the amino acid table, if the user has one, comes from the label.
- Never write an amino acid value into a log entry, and never present a typical value as the value of the user's product.
