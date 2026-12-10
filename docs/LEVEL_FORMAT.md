# Level format (v3: landscape side-view climber)

A level is a stack of screens ("rooms"), drawn as text grids. The player starts at the bottom and climbs to the finish flag. Levels live in `assets/levels/<id>.json`. Check one with:

```
flutter test test/levels_test.dart
```

## A room

Every room is **24 columns × 12 rows** (landscape). One cell is 1 metre in the HUD. Write rows top first. Rooms are listed **bottom room first**, and the top row of one room sits right under the bottom row of the room above it.

```
"........................",   row 0  (top: partly behind the HUD)
"....................===.",
...
"..P.....................",   row 10
"========================"    row 11 (bottom corners: behind the buttons)
```

To jump from one screen into the next, an exit platform on row **r** reaches an entry platform on row **r + 8** of the next screen (4 rows up). For example, exit on row 3 and enter on row 11.

## Characters

| Char | Meaning |
| --- | --- |
| `.` | Air |
| `=` | Safe platform. You can jump up through it and land on top |
| `#` | Solid stone wall. Blocks from every side, and you bounce off it |
| `C` | **Fake Confidence**: collapses 0.35 s after you land |
| `H` | **Half Gone**: 0.3 s after you land, the half you are standing on drops |
| `B` | **The Betrayal**: slides sideways, out of reach, as you jump at it |
| `R` | **Spin Cycle**: flips over 0.4 s after you land, then resets |
| `I` | **Invisible**: solid, but not drawn until you stand on it |
| `D` | **Delayed Troll**: safe itself, but landing on it pops spikes up on the ledge above |
| `^` | Spikes: deadly to touch |
| `G` | Gravity zone: weaker gravity, so jumps go about twice as high |
| `P` | Player start (exactly one) |
| `K` | Checkpoint lantern |
| `F` | **Fake Finish** flag. Shows "LEVEL COMPLETE!", then its floor drops |
| `E` | Real finish flag (exactly one) |
| `1`–`9` | **Long Game** platform: looks normal, follows a script you write in `patterns` (below) |

`P`, `K`, `F` and `E` go in the air cell **directly above** a platform.
Neighbouring characters of the same kind merge into one wide platform. `###` stacked over several rows makes one tall wall.

## Long Game platforms (trap patterns)

A run of one digit, e.g. `111111`, is one platform whose cells are numbered from 0 (leftmost). Under `"patterns"`, give that digit a list of rules. Each rule fires **once per attempt**, nothing is random, so the player has to learn the pattern by dying.

```json
"patterns": {
  "1": [
    { "when": "land", "first": true, "cells": [3, 4, 5], "do": "drop", "target": [3, 4, 5], "delayMs": 150 },
    { "when": "walk", "dir": 1, "cells": [0, 1, 2], "do": "spikes", "target": [3, 4, 5] }
  ]
}
```

That is the three-try trap: land on the right half and it drops; land on the left and walk right and spikes come up; land on the left, then **hop** right, and you're safe.

| Key | Meaning |
| --- | --- |
| `when` | `land` (lands on it), `walk` (walks for `ms`, default 150, in `dir` 1 = right / -1 = left), `stand` (stays on those cells for `ms`, default 600, walking or not), `jump` (jumps off it) |
| `cells` | Only when the player is on these cells (default: any) |
| `first` | `land` only: only if it's the first landing on this platform this attempt |
| `after` | Only after rule number N (0-based) has fired |
| `do` | `drop` (cells crumble away), `spikes` (spikes shoot up), `restore` (cells come back) |
| `target` | Which cells the action hits (default: `cells`, or all) |
| `delayMs` | Wait before the action |

## How far you can jump

Hold to charge, then release. Press left or right while charging to aim (you can let go before releasing). You can steer a little in the air, so the table below is the minimum.

| Target is … rows higher | Widest gap you can cross (empty cells between edges) |
| --- | --- |
| 0–2 | 5 |
| 3 | 4 |
| 4 | 3 |
| 5 | 1–2, and it needs a full charge |
| 6+ | impossible (except in a `G` zone) |

- A ledge 3 rows up (2 empty rows between) is the comfortable default.
- **Falling more than 11 rows kills you** (splat). Falling back down is the main punishment, so place checkpoints carefully.
- Screen edges are walls.

## File

```json
{
  "id": "level_01",
  "name": "Betrayal Boulevard",
  "minTimeMs": 15000,
  "parTimeMs": 90000,
  "deathTarget": 12,
  "params": {
    "C": { "delayMs": 350 },
    "H": { "delayMs": 300 },
    "B": { "triggerPx": 36 },
    "R": { "pushAfterMs": 400 },
    "G": { "gravity": 0.5 },
    "D": { "aheadPx": 90 }
  },
  "rooms": [
    { "biome": "meadow", "grid": [ "20 strings of 12 characters" ] },
    { "biome": "ruins",  "grid": [ "..." ] }
  ]
}
```

| Field | Meaning |
| --- | --- |
| `id` | Same as the file name |
| `name` | Shown on the level card |
| `minTimeMs` | Fastest believable time |
| `parTimeMs` | Finish under this for the 3rd star |
| `deathTarget` | Die this many times or fewer for the 2nd star |
| `params` | Optional tuning (defaults shown above). `B.triggerPx` is how close you get before it slides (15 px = 1 cell). `D.aheadPx` is how far above it looks for a ledge to spike |
| `rooms[].biome` | `meadow` (sunset), `ruins` (dusk) or `depths` (dark purple) |

## Rules the checker enforces

- Every room is exactly 20 rows of 12 known characters.
- Exactly one `P` and one `E`, with the finish above the start.
- `P`, `K`, `F` and `E` each have a platform (not spikes) directly below.

## Rules of thumb

- Build the safe route first, then add the trolls. Every room needs a way up.
- Introduce one new trap on its own before mixing it with others.
- Put a checkpoint every 1–2 rooms.
- Nothing is random: a level plays the same every time, so every death teaches the player something.
