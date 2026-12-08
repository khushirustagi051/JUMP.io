# Level file format

Levels live in `assets/levels/<id>.json`. The game engine (`lib/game`) and the checker (`test/levels_test.dart`) both follow this page. Check a level with:

```
flutter test test/levels_test.dart
```

## Fields

| Field | Type | Meaning |
| --- | --- | --- |
| `id` | string | Same as the file name, e.g. `level_02` |
| `name` | string | Shown on the level card |
| `speed` | number, 4–14 | Forward speed in rows per second. Tutorial 7, hardest level about 11 |
| `gravity` | number | Base gravity multiplier. 1.0 is normal |
| `finishRow` | int, ≥ 60 | Row of the **real** finish gate. Rows run from 0 to `finishRow − 1` |
| `minTimeMs` | int | Fastest possible time. Use `finishRow / speed × 1000 × 0.9`, rounded. The server rejects anything faster |
| `parTimeMs` | int | Time for the 3rd star. About 1.8 × `minTimeMs` |
| `deathTarget` | int | Deaths allowed for the 2nd star |
| `palette` | 4–8 `#RRGGBB` strings | Level colours: background first, then track, then accents |
| `patterns` | map of name → list of codes | The hidden sequences, e.g. `"P1": ["S", "B", "H"]` |
| `lanes` | list | Which pattern runs in which lane over which rows (below) |
| `rows` | map of row number → `"a b c"` | Hand-written rows. They override patterns. 3 codes for left, centre and right, separated by single spaces |
| `checkpoints` | list of ints, ascending | Rows with a checkpoint gate. These rows must be `S` in all 3 lanes |
| `params` | map of code → settings | Optional tuning per tile code (below) |

## Tile codes

| Code | Tile | Code | Tile |
| --- | --- | --- | --- |
| `S` | Safe | `G` | Gravity Issues |
| `B` | The Betrayal | `D` | The Delayed Troll |
| `H` | Half Gone | `F` | Fake Finish |
| `C` | Fake Confidence | `X` | Gap (no tile) |
| `R` | The Spin Cycle | `J` | Barrier (jump over) |
| `I` | Invisible Betrayal | `L` | Low bar (slide under) |

## How a tile is chosen

For row `r` and lane `l` (0 = left, 1 = centre, 2 = right):

1. If `rows` has key `"r"`, use its code for lane `l`.
2. Otherwise take the **last** entry in `lanes` with `lane == l` and `from ≤ r < to`. Let `k = r − from + offset` (`offset` defaults to 0). Use the pattern reversed if `reverse` is true. The code is `pattern[k % pattern.length]`.
3. Otherwise the tile is `S`.

Because later `lanes` entries win, you can change the pattern partway through a level by adding another entry for the same lane with a later `from`.

## Lane entry

```json
{ "lane": 0, "from": 10, "to": 60, "pattern": "P1", "offset": 0, "reverse": false }
```

`offset` and `reverse` are optional.

## params

| Code | Keys | Default |
| --- | --- | --- |
| `B` | `triggerRows`: how far ahead the tile starts sliding | 3 |
| `C` | `delayMs`: time from landing to collapse | 350 |
| `H` | none | |
| `R` | `pushAfterMs`: time on the tile before being pushed | 400 |
| `G` | `gravity`: multiplier in the zone, e.g. 0.5 or 1.8 | 0.5 |
| `D` | `aheadRows`: how far ahead the trap fires; `trap`: `"spikes"` or `"drop"` | 4, `"spikes"` |
| `F` | none | |

## Rules the checker enforces

- Rows 0–4 are all `S`, so the player gets a safe start.
- Checkpoint rows are `S S S`.
- No 3 rows in a row are `X` in every lane, because a jump only covers about 2 rows.

## Rules of thumb for fair levels

- Every row must leave at least one path the player can survive, even if they have to learn it first.
- Introduce one new trap at a time and show it once on its own before mixing it with others.
- A pattern should repeat at least 3 times, so players can spot it.
- Put a checkpoint every 40–60 rows.

## Example

```json
{
  "id": "level_01",
  "name": "Betrayal Boulevard",
  "speed": 8.0,
  "gravity": 1.0,
  "finishRow": 160,
  "minTimeMs": 18000,
  "parTimeMs": 32000,
  "deathTarget": 12,
  "palette": ["#1a1c2c", "#5d275d", "#b13e53", "#ef7d57", "#ffcd75", "#a7f070"],
  "patterns": {
    "P1": ["S", "B", "H"],
    "P2": ["S", "S", "C"]
  },
  "lanes": [
    { "lane": 0, "from": 5, "to": 150, "pattern": "P1", "offset": 0 },
    { "lane": 1, "from": 5, "to": 150, "pattern": "P2", "offset": 1 },
    { "lane": 2, "from": 5, "to": 150, "pattern": "P1", "offset": 2, "reverse": true }
  ],
  "rows": {
    "40":  "J S J",
    "41":  "X L X",
    "50":  "S S S",
    "100": "S S S",
    "120": "F F F"
  },
  "checkpoints": [50, 100],
  "params": {
    "B": { "triggerRows": 3 },
    "C": { "delayMs": 350 }
  }
}
```

Rows 50 and 100 are written out as `S S S` because they are checkpoints. Row 120 is a Fake Finish across all lanes. The real finish is at row 160.
