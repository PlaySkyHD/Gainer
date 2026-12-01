# Exercise catalog provenance and license gate

Catalog versions `2026.08.1` to `2026.11.1` are small, project-authored metadata snapshots. Exercise names, instructions and the factual muscle/equipment classifications were entered specifically for Gainer.

## exercises-dataset (catalog version `2026.12.1`)

From catalog version `2026.12.1`, the catalog also contains entries derived from a third-party dataset. Review decision by the repository owner: approved for import, data only, no media.

- Source: https://github.com/hasaneyldrm/exercises-dataset
- Immutable revision: `7455efae41b330c265e7cd4b78dfa848e7ce5ebd`
- License of the data (names, categories, body parts, equipment, targets, muscle groups, instructions): MIT License, Copyright (c) 2026 Hasan Emir Yıldırım. The full license text follows below.
- Media: the images and animation GIFs are © Gym visual (https://gymvisual.com/) and are not covered by the MIT license. None of them is copied, linked or shipped.
- What was taken: the selection of exercises, their factual target and synergist muscles and their equipment. Each entry was given a German name and a short German instruction written for Gainer (condensed, not a literal translation), and the muscles were mapped to Gainer's fixed muscle keys and reviewed per exercise.
- What was left out: stretching, mobility, foam-rolling and pure cardio entries (they are planned for a separate catalog), entries that only repeat another entry with the same name and equipment (other camera angle, "v. 2", "(male)", "(female)"), entries whose German name differs from another entry with the same equipment only by punctuation, equipment or "Variante N", and entries that match an existing base exercise; the existing exercise keeps its ID and values.
- IDs: UUIDv5 in the URL namespace from `https://github.com/hasaneyldrm/exercises-dataset#<dataset id>`.

## Mobility catalog (catalog version `2026.12.1-mobility`)

A separate, read-only catalog (`mobility-catalog.v1.json`) holds the stretching, mobility and foam-rolling entries that the strength catalog leaves out. It is not part of the strength catalog, its volume, statistics or alternatives.

- Source: https://github.com/hasaneyldrm/exercises-dataset, immutable revision `7455efae41b330c265e7cd4b78dfa848e7ce5ebd`.
- License of the data: MIT License, Copyright (c) 2026 Hasan Emir Yıldırım (full text below). Media (© Gym visual) is not copied, linked or shipped.
- What was taken: the selection of 78 of the 106 entries left out of the strength catalog (55 stretches, 17 mobility and circling exercises, 6 foam-roll entries) with their English dataset name (for search). Each entry has a German name, a short German instruction written for Gainer (condensed, not a literal translation), body regions, equipment, "per side" and a default duration (stretch and mobility 30 s, foam roll 60 s).
- IDs: UUIDv5 in the URL namespace from `https://github.com/hasaneyldrm/exercises-dataset#<dataset id>`, same scheme as the strength catalog.
- What was left out (28 of the 106 entries):
  - Cardio devices and movements (become cardio sports instead of exercises):
  - `0684` run (equipment) (Laufen auf der Stelle (Variante 2))
  - `0685` run (Laufen auf der Stelle)
  - `0798` stationary bike walk (Ergometer-Training (Gehen))
  - `2138` stationary bike run v. 3 (Ergometer-Training (Laufen, Variante 3))
  - `2139` hands bike (Handkurbel-Ergometer)
  - `2141` walk elliptical cross trainer (Crosstrainer-Training (Gehen))
  - `2142` ski ergometer (Ski-Ergometer)
  - `2311` walking on stepmill (Treppensteigen am Stepper)
  - `2331` cycle cross trainer (Crosstrainer)
  - `2612` jump rope (Seilspringen)
  - `3637` wheel run (Laufen im Laufrad)
  - `3656` short stride run (Laufen mit kurzen Schritten)
  - `3666` walking on incline treadmill (Gehen auf dem Laufband (Steigung))
  - Plyometrics and conditioning (a conditioning mode is a separate topic):
  - `0020` balance board (Balance Board)
  - `0128` battling ropes (Battle Ropes)
  - `2271` left hook. boxing (Linker Haken (Boxen))
  - `3219` scissor jumps (male) (Scherensprünge)
  - `3220` astride jumps (male) (Hampelmann (Jumping Jacks, Variante 2))
  - `3221` half knee bends (male) (Halbe Kniebeugen)
  - `3223` star jump (male) (Hampelmann (Star Jump))
  - `3224` jack jump (male) (Hampelmann)
  - `3360` bear crawl (Bärenkrabbeln)
  - `3361` skater hops (Skater-Sprünge)
  - `3552` quick feet v. 2 (Quick Feet (Variante 2))
  - `3636` high knee against wall (High Knees an der Wand)
  - `3638` push to run (Push to Run)
  - `3671` ski step (Ski Step)
  - `3672` back and forth step (Schrittwechsel vor und zurück)

## Stable IDs

The stable UUIDs are permanent public identifiers. Renaming or reclassifying an entry requires a new catalog version but must retain its UUID. An entry must not be reassigned to a different exercise. Removed entries remain resolvable for historical snapshots.

## MIT License (exercises-dataset)

```
MIT License

Copyright (c) 2026 Hasan Emir Yıldırım

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation and data files (the "Software"),
to deal in the Software without restriction, including without limitation the
rights to use, copy, modify, merge, publish, distribute, sublicense, and/or
sell copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

This repository currently has no standalone distribution license. Project-authored parts are available only under the same private-use terms as the repository until the owner adds an explicit license.
