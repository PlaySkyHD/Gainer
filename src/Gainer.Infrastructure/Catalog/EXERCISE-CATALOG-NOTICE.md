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
