# JUMP – Just Uno More Jump: Software Requirements Specification

Version 1.0 · 8 December 2026

## Refined concept

JUMP is a pixel-art 3D runner for Android phones. The camera sits behind the player, and the floating platforms can't be trusted. The player runs forward on their own along a three-lane track of tiles over a void. They swipe to change lanes, jump and slide. The track looks easy, but each tile runs a hidden behaviour: it slides away, splits, collapses, spins, turns invisible or changes gravity. Every level is the same on every attempt, so each death teaches the player part of the level's pattern. Players beat a level by remembering what they saw, not just by reacting quickly.

**Tagline:** Just one more jump. What could possibly go wrong?

### What changed from the original idea

| Area | Original | Refined | Why |
| --- | --- | --- | --- |
| Platform | Web (React + Vite) | Android app (Flutter) | The brief needs a mobile app. Flutter builds a working APK from VS Code, so Android Studio isn't required. |
| Camera and control | Free-roam 3D parkour | Third-person runner camera behind the player, 3 lanes, automatic forward run | Swipe controls suit a phone better than a virtual joystick. A fixed track also makes levels quicker to design and deaths easier to read. |
| Rendering | Three.js true 3D | Pseudo-3D ("2.5D") projection drawn at 180 × 320 pixels and scaled up without smoothing | The pixel look comes from the low resolution itself, not a filter. Avoids Flutter's experimental 3D packages. Runs at 60 FPS on mid-range phones. |
| Game engine | Hand-written in JavaScript | Flame engine on Flutter | Provides the game loop, input, sprites, audio and Flutter UI overlays. |
| Backend | Supabase | Supabase (unchanged), with an offline-first local store | Supabase has an official Flutter SDK. Offline play keeps the game working at a demo venue with bad Wi-Fi. |
| Pattern recognition | Described as an idea | A **Pattern Journal** screen and pattern rules in level files | Shows judges the core idea in a single screen. |
| Leaderboard | Time and deaths | **Speedrun** board (fewest deaths, then fastest time) and a **Hall of Shame** board (most deaths) | The Hall of Shame turns failing into part of the fun. |

### Core loop

1. Pick a level and start running.
2. Read the track and react, or remember what happened last time.
3. Die. Get a death message, and the Pattern Journal records the tile behaviour that killed you.
4. Respawn at the last checkpoint, with a ghost of your last attempt running beside you.
5. Finish the level, see the full pattern, and post your time and death count to the leaderboard.

*JUMP. Fall. Rage. Respawn. Repeat.*

## 1. Introduction

### 1.1 Purpose

This SRS lists what JUMP v1.0 must do and how well it must do it. The team builds against it from 8 to 11 December 2026 and shows the result at the APP-O-THON final on 12 December 2026. It is written for the development team, the mentors and the judging panel.

### 1.2 Scope

JUMP v1.0 is a single-player Android game. It includes:

- 1 tutorial and 4 main levels, all built from data files that describe the trap patterns.
- 8 trap tile types plus standard obstacles: gaps, barriers to jump over and low bars to slide under.
- Checkpoints, a death counter, death messages, ghost replay and the Pattern Journal.
- Guest play and optional sign-in, progress synced to the cloud, and two leaderboards.

These are out of scope for v1.0: iOS builds, real-time multiplayer, in-app purchases, a level editor and user-made levels.

### 1.3 Definitions

| Term | Meaning |
| --- | --- |
| Lane | One of 3 side-by-side running columns: left, centre and right. |
| Row | One step of track depth, 3 tiles wide. A level is a list of rows. |
| Tile | One platform cell in a row. It has a **behaviour**, such as SAFE or COLLAPSE. |
| Pattern | A fixed sequence of tile behaviours repeated along a lane, such as `SAFE → SHIFT → HALF → COLLAPSE`. |
| Tell | A small visual hint that warns of a tile's behaviour, such as a 1-pixel crack. |
| Attempt | One life, from spawn or checkpoint until death or finish. |
| Run | All the attempts from starting a level until finishing it. |
| Ghost | A see-through copy of the player that replays the previous attempt. |
| Pseudo-3D | A 3D look made by scaling 2D shapes by their distance from the camera. |
| RLS | Row Level Security in Postgres: rules that say which rows each user can read or write. |
| MoSCoW | Priority labels: **M**ust, **S**hould, **C**ould, **W**on't (for now). |

### 1.4 References

- The original JUMP project proposal from the team.
- The APP-O-THON student guidelines for 8 December 2026.
- [Flutter documentation](https://docs.flutter.dev) · [Flame engine documentation](https://docs.flame-engine.org) · [Supabase Flutter documentation](https://supabase.com/docs/reference/dart/introduction)
- The section layout follows IEEE 830 and ISO/IEC/IEEE 29148.

## 2. Overall description

### 2.1 Product perspective

JUMP is a standalone Flutter app. Supabase is its only outside service. All gameplay runs on the phone. The cloud handles accounts, progress backup and leaderboards, and the game stays fully playable offline.

### 2.2 Gameplay model

- **Camera:** behind and above the player, looking down the track, in the usual endless-runner view. The horizon sits about 35% from the top of the screen.
- **Movement:** the player runs forward at the level's set speed, starting at 8 tiles per second. Swipe left or right to change lane (snaps in 0.12 s). Swipe up to jump (about 2 tiles long at normal gravity). Swipe down to slide, or to drop fast while in the air.
- **Track:** rows of 3 tiles floating over a void. An empty cell is a gap. Falling below the track, hitting a barrier or being caught by a trap ends the attempt.
- **Levels have an end:** each level is 120–300 rows long with 2–3 checkpoint gates. It is not an endless runner, so layouts can be learned.
- **Same every time:** a level plays exactly the same on every attempt. Patterns come from the level file, not from random numbers, so memory is rewarded.

### 2.3 User classes

| User | Description | Needs |
| --- | --- | --- |
| Guest player | Installs and plays without signing up | Instant play, progress saved on the phone |
| Registered player | Signs in with email or Google | Progress across devices, a name on the leaderboards |
| Demo judge | Tries the game for 2–3 minutes at the final | A tutorial that teaches in under 60 s, a quick first 'aha' moment |
| Developer | Team member writing levels | Level files that are easy to read and change |

### 2.4 Operating environment

- Android 8.0 (API 26) or later, portrait only, screens from 5.5 to 7 inches.
- Target device: a mid-range phone with 4 GB RAM from 2021 or later.
- Works offline. Needs a network connection only for sign-in, sync and leaderboards.

### 2.5 Design and implementation constraints

- **Time:** a playable build by 9:00 AM on 8 Dec and a finished build by the end of 11 Dec 2026.
- **Team:** 3–4 students. Every member commits to GitHub under their own account, as the guidelines require.
- **Tooling:** VS Code or Antigravity with the Flutter SDK. Android Studio is optional. AI coding tools are allowed.
- **Assets:** only original pixel art or CC0 packs, such as Kenney, and fonts under the SIL Open Font License. The game borrows the runner genre's camera and swipe controls, but none of another game's characters, art, music or names.
- **Cost:** free services only, such as the Supabase free tier.

### 2.6 Assumptions and dependencies

- Organisers may announce surprise twists during the event. Levels live in data files and each tile behaviour is a separate plug-in, so new mechanics can be added without rewriting the engine.
- Free Supabase projects pause after a week without use. The team will open the project before the 12 Dec demo.
- The demo will run on a real Android phone mirrored to a projector. A screen-recorded backup video is prepared in case the live demo fails.

## 3. Technology stack

The stack is Flutter for the app, Flame for the game loop, a hand-written pseudo-3D renderer for the pixel look, and Supabase for the backend. It keeps the team in one language (Dart) and runs from VS Code.

| Layer | Technology | Purpose |
| --- | --- | --- |
| App framework | Flutter (stable channel), Dart 3 | Menus, overlays, navigation and the Android build |
| Game engine | `flame` | Game loop, components, gesture input, sprite sheets |
| Rendering | Custom pseudo-3D projector on a Flutter `Canvas` | Draws the track and sprites to a 180 × 320 image, then scales it up with `FilterQuality.none` so the pixels stay crisp |
| Audio | `flame_audio` | 8-bit sound effects and looping chiptune music |
| State management | `flutter_riverpod` | Shares profile, settings and progress between the Flutter UI and the Flame game |
| Local storage | `shared_preferences` (settings), `hive` (progress, ghosts, journal, pending sync) | Offline-first saves |
| Backend | `supabase_flutter`, which connects to Supabase Auth and Postgres | Accounts, progress backup, leaderboards, checking submitted runs |
| Art | Aseprite, LibreSprite or Piskel, plus Kenney CC0 pixel packs | 16 × 16 tiles, a 24 × 32 player sprite sheet |
| Font | Press Start 2P or a similar OFL pixel font, bundled with the app | Pixel-style menu and HUD text |
| Audio assets | jsfxr or ChipTone for sound effects, CC0 chiptune for music | Retro sound |
| Tooling | VS Code or Antigravity, GitHub, GitHub Actions (optional APK build) | Development, collaboration, release |

### 3.1 How the pixelated 3D look works

1. Every frame, the world is drawn to a **180 × 320 offscreen image** using `PictureRecorder` and `toImageSync`.
2. Each tile's world position (lane x, height y, depth z) is projected to the screen: `scale = focal / (z − cameraZ)`, `screenX = centreX + x × scale`, `screenY = horizonY + (cameraHeight − y) × scale`.
3. Tiles are drawn as 4-sided shapes from far to near (the painter's algorithm), with colour bands that change by depth. Sprites are scaled to whole-pixel sizes.
4. The small image is scaled up to fill the screen with `FilterQuality.none`. This gives the blocky, low-resolution 3D look of 1990s pseudo-3D racing games.

### 3.2 Alternatives considered

| Option | Verdict | Reason |
| --- | --- | --- |
| Flutter + `flutter_scene` or `flame_3d` (real 3D) | Rejected | Both are experimental, have few examples and are risky to learn in 4 days |
| Flutter + a 3D WebView (Three.js) | Rejected | Two languages, a slow bridge between them, and poor touch latency |
| Unity or Godot | Fallback only | Best for real 3D, but the brief asks for an Android app built in VS Code, and the team would be starting from zero |
| Firebase in place of Supabase | Rejected | Supabase was already planned, and leaderboards are simple SQL views on Postgres |

### 3.3 Fallback if per-frame image rendering is too slow

Draw straight to the screen through Flame's fixed-resolution camera (`CameraComponent.withFixedResolution(width: 180, height: 320)`). Use an anti-aliasing-off `Paint` and snap every coordinate to whole numbers. The pixel look is slightly less exact, but the game logic stays the same.

## 4. Functional requirements

Priorities: **M** = needed for the demo, **S** = should ship by 11 Dec, **C** = only if there is time.

### 4.1 Player control and physics

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-01 | The player runs forward automatically at the speed set in the level file. | M |
| FR-02 | A horizontal swipe of at least 24 dp moves the player one lane. A swipe past the outer lane does nothing. | M |
| FR-03 | An upward swipe starts a jump. Jump height and gravity come from the current gravity setting. | M |
| FR-04 | A downward swipe on the ground starts a 0.6 s slide. In the air it starts a fast drop. | M |
| FR-05 | A swipe made up to 0.15 s before landing is carried out on landing. | S |
| FR-06 | An optional mode shows on-screen buttons (◀ ▲ ▼ ▶) instead of swipes. | C |
| FR-07 | Haptic feedback plays on jumping, landing, being trapped and dying. It can be turned off in Settings. | S |

### 4.2 Rendering and camera

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-10 | The world is drawn at 180 × 320 and scaled up with nearest-neighbour sampling so the pixels stay crisp, as described in section 3.1. | M |
| FR-11 | The camera follows the player from behind and above. It slides smoothly between lanes and drops slightly on landing. | M |
| FR-12 | Rows are drawn up to at least 24 rows ahead and fade into fog near the horizon. | M |
| FR-13 | Each level has its own colour palette of 4–8 colours. | S |
| FR-14 | The screen shakes for 2–4 pixels on death and when traps go off. This can be turned off. | C |

### 4.3 Trap tiles

Each tile behaviour is a plug-in class registered under a code. A level file lists codes and the game builds the matching tiles. Exact timings and distances are set in each level file, so the team can tune levels without code changes.

| ID | Code | Name | Behaviour in the runner | Pri |
| --- | --- | --- | --- | --- |
| FR-20 | `S` | Safe | A normal platform. Plain-looking tiles are not always this one. | M |
| FR-21 | `B` | The Betrayal | When the player is 3 rows away, the tile slides one lane to the side, opening a gap. The player must follow it or dodge. | M |
| FR-22 | `H` | Half Gone | When the player lands, the far half of the tile disappears. The player must jump straight away. | M |
| FR-23 | `C` | Fake Confidence | Looks safe. Collapses 0.35 s after the player lands. | M |
| FR-24 | `R` | The Spin Cycle | Rotates around the running direction. While on it, the player is pushed one lane in the spin direction after 0.4 s. | S |
| FR-25 | `I` | Invisible Betrayal | Not drawn until the player stands on it. Once found, it shows as a faint outline on later attempts. | M |
| FR-26 | `G` | Gravity Issues | Changes gravity and jump height while the player is in that zone (for example low-g ×0.5 or heavy ×1.8). Its rule is shown in the Pattern Journal. | S |
| FR-27 | `D` | The Delayed Troll | Landing on it arms a trap a set number of rows ahead (default 4), such as spikes or a drop. The trap is not on the tile you just landed on. | S |
| FR-28 | `F` | Fake Finish | Looks like the finish gate. Crossing it shows "LEVEL COMPLETE!" for 1 s, then the floor drops and the track goes on. | M |
| FR-29 | `X` `J` `L` | Gap, Barrier, Low bar | Standard obstacles: a gap (no tile), a barrier to jump over and a bar to slide under. | M |
| FR-30 | — | Tells | From level 2 on, some trap tiles show a small hint, such as a 1-pixel crack or a slightly different colour. Hints never rely on colour alone. | S |

### 4.4 Hidden pattern system

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-40 | A level can define named patterns, such as `P1 = S,B,H,C`, and assign them to ranges of rows in each lane. The pattern repeats along the lane. | M |
| FR-41 | Patterns can be reversed, shifted by a number of rows per lane, or alternated between two patterns. These are used in later levels. | S |
| FR-42 | Rows written out by hand in the level file override the pattern. This is how puzzles and Fake Finishes are placed. | M |
| FR-43 | **Pattern Journal:** each level has a journal page showing every pattern as a sequence of slots. A slot shows **?** until the player has triggered that behaviour, then shows its icon and name. | M |
| FR-44 | When a level is finished, its journal page reveals every pattern in full. | S |
| FR-45 | Journal progress is saved per player and synced to the cloud. | S |

### 4.5 Levels, checkpoints and progression

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-50 | Levels load from JSON files in `assets/levels/`. Section 6.4 gives the format. | M |
| FR-51 | Ships with 1 tutorial and 4 main levels (table below). Only the tutorial and Level 1 are needed for the demo. | M |
| FR-52 | Passing a checkpoint gate saves the restart point. After a death, the player respawns there with a 1-second countdown. | M |
| FR-53 | Finishing a level unlocks the next one. | M |
| FR-54 | Each level awards up to 3 stars: finish it, finish with ≤ the level's death target, and finish under its target time. | S |
| FR-55 | **No-checkpoint mode** becomes available after a level is finished. It has its own leaderboard. | C |

| Level | Name | Introduces | Pattern difficulty |
| --- | --- | --- | --- |
| 0 | Trust Issues (tutorial) | Controls, Safe, Gap, Betrayal | 1 pattern, length 2 |
| 1 | Betrayal Boulevard | Fake Confidence, Half Gone | 3-step pattern, same in every lane |
| 2 | Now You See Me | Invisible, Tells, Fake Finish | 4-step pattern, shifted per lane |
| 3 | Spin Doctor | Spin Cycle, Gravity Issues | Reversed and alternating patterns |
| 4 | The Long Con | Delayed Troll, 2 Fake Finishes, every mechanic | Mixed patterns with misleading tells |

### 4.6 Death and feedback

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-60 | The HUD shows the death count for the current run and a running timer. | M |
| FR-61 | On death, the game freezes for 0.4 s, the screen shakes, and a death message for that cause of death appears. Tap anywhere or wait 1.5 s to retry. | M |
| FR-62 | There are at least 5 death messages per cause, picked so the same one never shows twice in a row. Examples: "That platform had commitment issues." · "Gravity is more of a suggestion here." · "You were SO close. (You weren't.)" | M |
| FR-63 | After the 10th death on one level, a hint shows in the Pattern Journal for the next unknown slot. | C |
| FR-64 | Sound effects play for jump, land, lane change, trap going off, death, checkpoint and the Fake Finish fanfare. | S |

### 4.7 Ghost replay

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-70 | Each attempt records the player's state (distance, lane, height, action) 20 times per second. | S |
| FR-71 | On the next attempt, a see-through ghost replays the last failed attempt and fades out where that attempt died. | S |
| FR-72 | The best finishing run is kept as a "best ghost" that the player can race against. | C |
| FR-73 | Ghosts can be turned off in Settings. | S |

### 4.8 Accounts and sync

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-80 | On first launch the player can tap Play as Guest. This creates a Supabase anonymous session, or a local-only profile if offline. | M |
| FR-81 | The player can sign up or sign in with email and password, or Google. A guest account upgrades and keeps its progress. | S |
| FR-82 | The player picks a unique display name of 3–16 characters, checked against a list of banned words. | S |
| FR-83 | Progress, journal and finished runs are saved on the phone first, then uploaded when online. If the same data changed in two places, the better value wins (fewer deaths, lower time). | S |

### 4.9 Leaderboards

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-90 | The **Speedrun** board for each level ranks players by fewest deaths, then fastest time. It shows the top 50 and the player's own rank. | S |
| FR-91 | The **Hall of Shame** board ranks players by total deaths across all levels. | S |
| FR-92 | Runs are sent through the `submit_run` server function, which rejects impossible times or death counts (see section 6.3). | S |
| FR-93 | Leaderboards show a cached copy with an "offline" label when there is no network. | C |

### 4.10 Screens and UI

| ID | Screen | Contents | Pri |
| --- | --- | --- | --- |
| FR-100 | Splash and title | Pixel logo and a "Tap to Jump" prompt | M |
| FR-101 | Sign-in | Guest, email or Google sign-in | S |
| FR-102 | Main menu | Play, Journal, Leaderboard, Settings, Profile | M |
| FR-103 | Level select | Level cards showing lock state, stars, best time and fewest deaths | M |
| FR-104 | In-game HUD | Deaths, timer, progress bar with checkpoint markers, pause button | M |
| FR-105 | Pause | Resume, Restart, Journal, Settings, Quit | M |
| FR-106 | Death overlay | Death message, death count, tap to retry | M |
| FR-107 | Level complete | Time, deaths, stars, the full pattern, Submit, Next | M |
| FR-108 | Pattern Journal | One page per level with pattern slots, tile icons and descriptions | M |
| FR-109 | Leaderboard | Tabs for each level's Speedrun board and the Hall of Shame | S |
| FR-110 | Settings | Music and sound volume, haptics, screen shake, ghosts, controls mode, swipe sensitivity | S |
| FR-111 | Profile | Display name, total deaths, levels finished, sign out | C |

## 5. Non-functional requirements

| ID | Category | Requirement | How it is checked |
| --- | --- | --- | --- |
| NFR-01 | Performance | 60 FPS during play on the target device. Never below 30 FPS on a 3 GB RAM phone from 2019. | Flutter DevTools performance view with a release build |
| NFR-02 | Responsiveness | The player visibly reacts within 50 ms of a swipe. | Slow-motion video of a swipe |
| NFR-03 | Startup | Cold start to the main menu in 4 s or less. Level load in 1 s or less. | Stopwatch on the target device |
| NFR-04 | Size | Release APK of 60 MB or less, with all audio compressed. | `flutter build apk --release --split-per-abi` |
| NFR-05 | Same every attempt | Physics uses a fixed 1/120 s step, so the same inputs always give the same result. Ghosts and level layouts must replay exactly. | Replay a recorded input file twice and compare positions |
| NFR-06 | Offline | Every gameplay feature works in airplane mode. Sync catches up within 10 s of the network returning. | Manual test |
| NFR-07 | Security | The client app holds only the Supabase anon key. Row Level Security is on for every table. Players can write only their own rows. Leaderboards are read-only views. | Try to write another user's row from the SQL console as an anon user |
| NFR-08 | Run checking | `submit_run` rejects runs faster than the level's `min_time_ms`, runs with negative or impossible death counts, and more than 30 submissions per minute from one player. | Unit test of the database function |
| NFR-09 | Usability | A new player clears the tutorial's first trap within 3 attempts. Every menu action takes at most 2 taps from the main menu. | Test with 3 classmates who haven't played |
| NFR-10 | Accessibility | Tells and the HUD never rely on colour alone. Text is at least 8 px at native resolution, which is about 24 sp on screen. Screen shake, haptics and flashes can be turned off. | Checklist review |
| NFR-11 | Reliability | No crash in 30 minutes of continuous play. Progress survives the app being killed mid-level, keeping the last checkpoint. | Soak test, then force-stop the app |
| NFR-12 | Maintainability | Adding a tile behaviour means one new class and one registry line. Adding a level means one JSON file. `flutter analyze` shows no warnings. | Code review |
| NFR-13 | Legal | Every asset is original, CC0 or OFL, and listed in `CREDITS.md`. | Asset audit |
| NFR-14 | Battery | Under 10% battery drain in 20 minutes of play on the target device. | Android battery stats |

## 6. System architecture and data

### 6.1 Architecture

```mermaid
flowchart LR
  subgraph Phone["Android phone · Flutter app"]
    direction TB
    UI["<b>Flutter UI</b><br/>title, menus, level select, Pattern Journal,<br/>leaderboard, settings, HUD and overlays"]
    GAME["<b>Flame game (JumpGame)</b><br/>fixed 1/120 s physics · Player · swipe input<br/>TrackManager + PatternEngine<br/>TileBehaviour registry: S B H C R I G D F + X J L<br/>PixelRenderer 180×320 · GhostRecorder"]
    STATE["<b>App state (Riverpod)</b><br/>profile, settings, progress, journal, current run"]
    DATA["<b>Data layer</b><br/>LocalStore (Hive + shared_preferences)<br/>SyncQueue → SupabaseRepository"]
    UI -->|hosts GameWidget, overlays| GAME
    GAME -->|deaths, checkpoints, finishes| STATE
    UI -.->|reads| STATE
    STATE -->|save locally, queue sync| DATA
  end
  subgraph Cloud["Supabase (cloud)"]
    direction TB
    AUTH["<b>Auth</b><br/>guest, email, Google"]
    TABLES["<b>Tables + RLS</b><br/>profiles, runs,<br/>level_progress, journal_entries"]
    RPC["<b>submit_run()</b><br/>checks limits, saves run + best progress"]
    VIEWS["<b>Leaderboard views</b><br/>speedrun_board, hall_of_shame"]
  end
  DATA -->|HTTPS| Cloud
```

The game itself never calls the network. It sends events to app state, and the data layer saves them on the phone first, then uploads them to Supabase when online. The dotted arrow shows that the UI also reads app state directly, for things like settings, progress and the journal.

Suggested project layout:

```
lib/
  main.dart
  app/              router, theme, providers
  ui/screens/       title, menu, level_select, journal, leaderboard, settings, profile
  ui/overlays/      hud, pause, death, level_complete
  game/
    jump_game.dart
    render/         pixel_renderer.dart, projector.dart, palette.dart
    world/          player.dart, track_manager.dart, camera_rig.dart
    tiles/          tile_behaviour.dart, registry.dart, betrayal.dart, half_gone.dart, ...
    patterns/       pattern_engine.dart
    ghost/          ghost_recorder.dart, ghost_player.dart
  data/             local_store.dart, sync_queue.dart, supabase_repo.dart, models/
assets/
  levels/           level_00.json ... level_04.json
  images/           tiles.png, player.png, ui.png
  audio/            sfx/, music/
supabase/
  migrations/       001_init.sql
```

### 6.2 Data model (Supabase Postgres)

| Table or view | Columns | Who can access it (RLS) |
| --- | --- | --- |
| `profiles` | `id` uuid PK → `auth.users`, `display_name` text unique, `created_at` | Anyone can read. A player can update only their own row. |
| `levels` | `id` text PK, `name`, `order_index`, `min_time_ms`, `par_time_ms`, `death_target`, `version` | Anyone can read. Only the team edits it, from the dashboard. |
| `level_progress` | `user_id`, `level_id`, `completed`, `best_time_ms`, `fewest_deaths`, `total_deaths`, `stars`, `updated_at`. PK (`user_id`, `level_id`) | A player can read, insert and update only their own rows. |
| `runs` | `id` uuid PK, `user_id`, `level_id`, `time_ms`, `deaths`, `checkpoints_used`, `no_checkpoint`, `client_version`, `created_at` | A player can read their own rows. New rows come only from `submit_run`. |
| `journal_entries` | `user_id`, `level_id`, `pattern_id`, `slot_index`, `discovered_at`. PK is all of the first four | A player can read and insert only their own rows. |
| `speedrun_board` (view) | Each player's best run per level, ranked by `deaths` (fewest first) then `time_ms` (fastest first), with `display_name` | Read-only |
| `hall_of_shame` (view) | Each player's total deaths across all levels, highest first | Read-only |

### 6.3 The `submit_run` server function

`submit_run(level_id, time_ms, deaths, checkpoints_used, no_checkpoint)` runs on the server with elevated rights (`SECURITY DEFINER`). In order, it:

1. Rejects the call if there is no signed-in user (`auth.uid()` is null).
2. Rejects it if the level is unknown, `time_ms < levels.min_time_ms`, or `deaths` is outside 0–9,999.
3. Rejects it if the player already submitted 30 or more runs in the last 60 seconds.
4. Inserts the run into `runs`.
5. Updates `level_progress`, keeping the lower of the old and new times and death counts.
6. Returns the player's rank on `speedrun_board`.

### 6.4 Level file format

Each row is written as 3 codes for the left, centre and right lanes. Rows listed under `rows` override the patterns. Codes are from section 4.3.

```json
{
  "id": "level_01",
  "name": "Betrayal Boulevard",
  "speed": 8.0,
  "gravity": 1.0,
  "finishRow": 160,
  "minTimeMs": 19000,
  "parTimeMs": 35000,
  "deathTarget": 12,
  "palette": ["#1a1c2c", "#5d275d", "#b13e53", "#ef7d57", "#ffcd75", "#a7f070"],
  "patterns": {
    "P1": ["S", "B", "H"],
    "P2": ["S", "S", "C"]
  },
  "lanes": [
    { "lane": 0, "from": 0, "to": 150, "pattern": "P1", "offset": 0 },
    { "lane": 1, "from": 0, "to": 150, "pattern": "P2", "offset": 1 },
    { "lane": 2, "from": 0, "to": 150, "pattern": "P1", "offset": 2, "reverse": true }
  ],
  "rows": {
    "0":   "S S S",
    "40":  "J S J",
    "41":  "X L X",
    "120": "F F F"
  },
  "checkpoints": [50, 100],
  "params": {
    "B": { "triggerRows": 3 },
    "C": { "delayMs": 350 },
    "D": { "aheadRows": 4, "trap": "spikes" },
    "G": { "gravity": 0.5 }
  }
}
```

Ghost recordings are saved on the phone as lists of `[t_ms, distance, lane, y, action]` samples. Each one is about 20 KB for a 30-second attempt. Only the last failed attempt and the best finishing run are kept for each level.

## 7. Delivery plan

### 7.1 Roadmap

```mermaid
gantt
  title JUMP delivery plan, 8 to 12 Dec 2026
  dateFormat YYYY-MM-DD
  axisFormat %d %b
  section Gates
  Submission at 9 AM, GitHub and LinkedIn :milestone, g1, 2026-12-08, 0d
  Feature freeze, end of 11 Dec           :milestone, g2, 2026-12-12, 0d
  Final demo 12 Dec, 11 AM                :milestone, g3, 2026-12-12, 0d
  section Phases
  Kick-off sprint (7.30 to 9 AM)          :p0, 2026-12-08, 1d
  Core mechanics                          :p1, 2026-12-08, 2d
  Patterns and content                    :p2, 2026-12-10, 1d
  Backend and polish                      :p3, 2026-12-11, 1d
```

| Phase | When | Deliverables |
| --- | --- | --- |
| Kick-off sprint | 8 Dec, 7:30–9:00 AM | Repo + Flame skeleton, 3-lane runner with swipes, pixel renderer, gaps + Fake Confidence, death counter + retry |
| Core mechanics | 8–9 Dec | All 8 trap tiles, level JSON loader, checkpoints and respawn, death messages, tutorial + Level 1 |
| Patterns and content | 10 Dec | PatternEngine and Journal, ghost replay, Levels 2–4, menus and settings, sound and music |
| Backend and polish | 11 Dec | Supabase auth and sync, `submit_run` and leaderboards, playtest and bug fixes, release APK and backup video, README and CREDITS.md |

All **M** requirements must work by the end of 10 Dec. 11 Dec is for the backend and fixing bugs, not for new gameplay.

### 7.2 First 90 minutes (needed for the 9:00 AM submission)

- [ ] Create the GitHub repo and give every member access. Add `README.md` with the pitch and a screenshot.
- [ ] Run `flutter create jump`, add `flame`, lock the screen to portrait, add a pixel font.
- [ ] Draw 3 lanes of flat tiles at 180 × 320 and scale them up to the screen.
- [ ] Make the player run forward on their own, with swipes for lane changes and jumping.
- [ ] Add gaps and one trap (Fake Confidence), plus the death counter and tap-to-retry.
- [ ] Record a 15-second screen capture. Post on LinkedIn tagging Labyrinth and CHRIST University – CUCS. Submit the Google Form.

### 7.3 Team roles

| Role | Owns | Key requirements |
| --- | --- | --- |
| Engine lead | Pixel renderer, camera, player physics, input | FR-01–14, NFR-01, NFR-05 |
| Mechanics and levels | Tile behaviours, PatternEngine, level JSON files, ghost replay | FR-20–55, FR-70–73 |
| UI, art and audio | Screens, overlays, Pattern Journal UI, sprites, sound effects, music | FR-60–64, FR-100–111 |
| Backend and release | Supabase schema, RLS, `submit_run`, sync, leaderboards, APK build | FR-80–93, NFR-06–08 |

A team of 3 merges "UI, art and audio" with "Backend and release". Everyone commits under their own GitHub account, with one feature branch per requirement group.

### 7.4 Risks

| Risk | Likelihood | Impact | Mitigation |
| --- | --- | --- | --- |
| Rendering to an image every frame is too slow on older phones | Medium | High | Use the fixed-resolution camera fallback (section 3.3) and test on the weakest phone the team has |
| Swipes are misread during fast play | Medium | High | Tune the threshold, add an input buffer (FR-05), add on-screen buttons (FR-06) |
| Too much scope for 4 days | High | Medium | Build in MoSCoW order and keep 11 Dec for fixes only |
| Traps feel unfair rather than funny | Medium | Medium | Same layout every attempt, tells, a Pattern Journal hint after 10 deaths, playtests with classmates |
| Wi-Fi fails at the demo | Medium | Medium | Offline-first design, cached leaderboard, backup video |
| Supabase project paused or limits hit | Low | Medium | Open it on 11 Dec. The free tier is far above demo traffic. |
| Organisers announce a surprise feature | High | Low | Tiles are plug-ins and levels are data files, so a new mechanic means one class and one JSON change |

### 7.5 Demo script for the final (about 4 minutes)

1. **Hook (20 s):** "Every jump looks easy until the game decides otherwise." Hand the phone to a judge.
2. **Tutorial (40 s):** the judge dies on a Betrayal tile and gets a death message.
3. **Learning (60 s):** retry with the ghost beside you, then open the Pattern Journal and point out the slot that was just discovered.
4. **Level 2 (60 s):** an invisible tile, then the Fake Finish trick.
5. **Backend (40 s):** submit the run and show the Speedrun board and the Hall of Shame.
6. **Close (20 s):** the tech stack in one slide and what each member built. "JUMP. Fall. Rage. Respawn. Repeat."

### 7.6 Acceptance criteria for v1.0

- [ ] Every **M** requirement passes a manual test on 2 different Android phones.
- [ ] Tutorial and Levels 1–4 can each be finished by a team member, with no-death runs recorded as proof.
- [ ] NFR-01, NFR-06 and NFR-07 are checked and their results written in the README.
- [ ] A release APK is attached to a GitHub release, and the repo has commits from every member.
