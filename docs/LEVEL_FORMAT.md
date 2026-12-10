# Level format (v2: side-view climber)

A level is a stack of screens ("rooms"), drawn as text grids. The player starts at the bottom and climbs to the finish flag. Levels live in `assets/levels/<id>.json`. Check one with:

```
flutter test test/levels_test.dart
```

## A room

Every room is **12 columns × 20 rows**. One cell is 1 metre in the HUD. Write rows top first. Rooms are listed **bottom room first**, and the top row of one room sits right under the bottom row of the room above it.

```
"............",   row 0  (top: partly behind the HUD)
"...=====....",
...
".P..........",   row 18
"============"    row 19 (bottom: partly behind the buttons)
```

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

`P`, `K`, `F` and `E` go in the air cell **directly above** a platform.
Neighbouring characters of the same kind merge into one wide platform. `###` stacked over several rows makes one tall wall.

## How far you can jump

Hold to charge, then release. You jump in the direction you're holding (straight up if none). You can't steer in the air.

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
