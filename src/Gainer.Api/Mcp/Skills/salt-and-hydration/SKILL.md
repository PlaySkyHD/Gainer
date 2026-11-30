---
name: salt-and-hydration
description: "Evidence on salt, electrolytes and drinking: too much and too little sodium, blood pressure, iodised salt, potassium salt substitutes, sweat losses, electrolyte products, how much to drink, and why salt, water and carbohydrates move the scale. Use when the user asks about salt, sodium, electrolytes, sweating, water intake or a sudden jump on the scale."
---

# Salt, electrolytes and drinking

Read the skill `fitness-data-principles` first for tool use and data rules. Read the user memory with `get_user_memory` before advising: blood pressure, kidney or heart disease, medication, pregnancy, diet form, sport and heat exposure change the answer. When the user tells you something durable this topic needs later (for example "I sweat a lot and get salt crusts", a measured sweat rate, "I take blood pressure tablets", "I use potassium salt"), offer to save it with `save_user_memory`, only with the user's OK and only if the write tools exist.

## The rule kernel

Most healthy people need no special salt or drinking strategy. A few levers matter:

| Topic | Default | Why |
|---|---|---|
| Daily salt | below 5–6 g salt (about 2–2.4 g sodium); WHO below 5 g, EFSA 2 g sodium, DGE 6 g salt | Less sodium lowers blood pressure dose-dependently, more so with hypertension and in older age. Germans eat about 8.4–10 g. |
| Biggest lever | bread, sausage, cheese, ready meals, not the salt shaker | These supply about half of German salt. |
| Too little salt | rare in healthy people; do not deliberately go below about 1.5 g sodium | The J-curve ("low salt is dangerous") comes mainly from spot-urine estimates and disappears with repeated 24-hour urine. |
| Potassium | eat plenty from vegetables, fruit, pulses, potatoes, dairy | The sodium-potassium ratio predicts risk best. No high-dose potassium supplements. |
| Salt at home | iodised salt | Iodine supply in Germany is low. |
| Potassium salt substitute | good option for healthy adults; doctor first with kidney disease, blood pressure or heart medication, heart failure, pregnancy | Strong outcome data, but mainly from one large Chinese trial. |
| Strength session | no extra sodium, no electrolyte product | A 60–75 minute session at room temperature loses little sodium; meals cover it (Derivation). |
| Extra sodium | only for sessions over 2 hours, great heat, salt crusts or known salty sweat, several hot sessions a day, ultra events, fast rehydration | Then about 0.5–1 g sodium per litre or salty food (Derivation, not a position-stand value). |
| Daily drinking | drink to thirst; pale morning urine and a stable morning weight mean enough | About 30–35 ml/kg per day from drinks and food, at least about 1.4–1.5 l from drinks (Derivation from DGE and EFSA). |
| Around training | lose less than 2 % body weight, never gain weight while training, replace each lost kilo with 1.25–1.5 l plus salty food after hot or long sessions | Sweat rate = weight before − weight after + drinks − urine. |
| Overdrinking | the main cause of hyponatraemia in long events; salt tablets do not prevent it | Weight gain during an event is a warning sign. |
| Scale jumps | 0.5–2 kg after a carb- and salt-rich day that fades in 2–4 days is water and glycogen, not fat | Judge weight by 7-day averages, same conditions, Monday with Monday (Derivation). |

Cramps are not explained by salt or dehydration. "Salt for the pump" is unsupported.

## Use the Gainer data

- **Salt intake:** `get_nutrition_days` shows salt per entry and per day; `get_nutrition_averages` gives the average salt per logged day over 7 or 30 days. Entries without a salt value do not count, so the total can be too low: say so, and check in the day entries how many have salt. Salt added in cooking or at the table is usually not logged, and food logs underestimate sodium anyway. Present the figure as a lower bound with its period, for example "mindestens Ø 7,2 g Salz pro Tag (letzte 30 Tage, nur Einträge mit Salzwert)". Convert to sodium only when the user compares with a sodium value (salt ÷ 2.5).
- **Salt target:** `get_nutrition_targets` may hold a salt target the user set. Do not set one yourself; `set_nutrition_targets` only saves numbers the user chose.
- **Water:** `get_water` lists ml per day; only days with a stored value appear, and a missing day is not zero. The daily water goal is stored only on the phone and is not available: say so instead of guessing it. Gainer's water log is drinks only, so compare it with drink values (DGE about 1.2–1.5 l), not with EFSA's total water including food. Log water with `log_water` (`addMl` to add, `totalMl` to set the day, which needs confirmation over a stored value), only when the user asks.
- **Body weight:** `list_check_ins` and `get_overview`. Judge by the weekly trend, not single days. Weights from before and after training are not the morning weight; do not save them as check-ins.
- **Long or hot sessions:** `list_cardio_sessions` and `get_cardio_session` give duration, which tells you whether the over-2-hours trigger applies. Gainer has no temperature or sweat data; ask.
- **Blood pressure is not in Gainer.** Never infer it from other data; ask, or refer.

## Safety and referral

- No diagnoses or treatment advice. With high blood pressure or blood pressure medication, kidney, heart or liver disease, heart failure, diuretics, ACE inhibitors, sartans, SSRIs or lithium, past hyponatraemia, or pregnancy: refer to a doctor before any change in salt, potassium, electrolytes or fluid. Give general facts, no amounts.
- Ask about blood pressure, kidney and heart disease and medication before suggesting potassium salt, electrolyte products or extra salt.
- Confusion, headache, nausea, vomiting or swelling during or after a long event: urgent medical help, never "drink more" or "take salt". Brown urine: doctor at once.
- Never suggest salt or water restriction, water loading or diuretics for "definition", a photo or a weigh-in. Refer competitors to a doctor or qualified sports dietitian.
- Very low drinking, repeated dizziness or fainting, or signs of disordered eating around weight: point it out neutrally and suggest professional help.

## Do not state as fact

These claims are unverified, come only from secondary sources or the manufacturer, or are the researchers' own calculation:

- "3–6 g sodium per day is optimal" (spot-urine cohorts only).
- A share of "salt-sensitive" people; a WHO potassium target of 90 mmol.
- Sodium contents of typical sports drinks or of the WHO oral rehydration solution: read the actual label.
- A kilogram figure for glycogen stores or for water per gram of salt.
- That sea salt or "gourmet" salts are usually non-iodised: tell the user to check the label.
- LMNT and other product contents are manufacturer data; 0.5–1 g sodium per litre is a derivation.
- Barnes et al. 2019 sweat data come from a lab linked to the sports-drink industry; name that when you use them.
- DGE sodium values and the German food-source shares come from secondary reports.

## References

| Question | Read |
|---|---|
| Salt vs sodium, official values, how much Germans eat, blood pressure and events, potassium, stomach cancer, the J-curve, hormones and lipids, iodised salt, potassium salt substitutes and who must not use them | `references/sodium-health.md` |
| How much to drink, hydration markers, coffee and alcohol, sweat rate and sweat sodium, when extra sodium helps, cramps, hyponatraemia, electrolyte products such as LMNT, safety rules | `references/sweat-and-drinking.md` |
| Why the scale jumped, glycogen and water, salt and water, weekly rhythms, peak week and weight cutting, reading Gainer weight and nutrition data for a jump | `references/scale-weight.md` |

Cite the source from the reference file when you give a number, and say when a value is a derivation or comes from a secondary source.
