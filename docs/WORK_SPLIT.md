# JUMP work split for 3 people

Three people work at the same time, each on their own branch. Nobody edits another person's files, so the three branches merge without conflicts.

| Person | Area | Tool | Branch | Number of prompts |
| --- | --- | --- | --- | --- |
| **A** | The game: renderer, player, traps, patterns, ghosts | Claude Code | `feat/game` | 1 |
| **B** | The app: screens, overlays, saving progress, Supabase, leaderboards | Claude Code | `feat/app` | 1 |
| **C** | Content: death messages, Pattern Journal text, levels 2–4, sounds, Supabase setup, LinkedIn post | Antigravity, Gemini or ChatGPT (free) | `feat/content` | 5, plus some tasks done by hand |

## How the pieces fit together

`main` already holds a project skeleton that everyone builds on:

- `lib/contracts/` holds the shared hand-off code: the `JumpGame` constructor, the game events, overlay names, level list and sound names. Nobody changes it on their own branch. If something is missing, agree in the group chat first, then change it on `main`.
- `lib/game/jump_game.dart` is a placeholder game with the real constructor. B builds screens against it while A replaces it.
- `lib/content/` holds starter files that C replaces with real content.
- `test/levels_test.dart` checks any level file. Run it with `flutter test test/levels_test.dart`.
- `pubspec.yaml` already lists every package and asset folder. **Nobody edits it.** A new sound or level file just goes into its folder.

| Files | Owner |
| --- | --- |
| `lib/game/**`, `assets/levels/level_00.json`, `assets/levels/level_01.json`, `test/game/**` | A |
| `lib/main.dart`, `lib/app/**`, `lib/ui/**`, `lib/data/**`, `supabase/**`, `test/app/**`, `android/app/src/main/AndroidManifest.xml` | B |
| `lib/content/**`, `assets/levels/level_02.json` to `level_04.json`, `assets/audio/**`, `assets/images/**`, `CREDITS.md`, `docs/LINKEDIN.md` | C |
| `lib/contracts/**`, `pubspec.yaml`, `docs/SRS.md`, `docs/LEVEL_FORMAT.md` | Shared. Change only on `main`, after agreeing |

**Merge order:** `feat/content` whenever it is ready, then `feat/game`, then `feat/app`. Before merging, each person merges the latest `main` into their branch and runs `flutter analyze` and `flutter test`.

**For the 9:00 AM submission:** A's Milestone 1 gives a playable game via `flutter run -t lib/game/dev_main.dart`. Record 15 seconds of it for the LinkedIn post that C drafts. Submit the repo link even if the branches aren't merged yet.

---

## Person A: the game (paste into Claude Code, once)

Start from an up-to-date clone: `git checkout main`, then `git pull`, then open Claude Code in the repo folder and paste:

```text
You are building the gameplay layer of JUMP, a Flutter + Flame pixel-art 3D runner for Android. The repo is already set up; work in it.

Read first: docs/SRS.md (sections 2.2, 3, 4.1–4.7, 5, 6.4), docs/LEVEL_FORMAT.md, docs/WORK_SPLIT.md, every file in lib/contracts/, lib/game/jump_game.dart (a placeholder you will replace) and test/levels_test.dart.

Git: create and work on branch feat/game. Commit and push after each milestone.

Only edit: lib/game/**, assets/levels/level_00.json, assets/levels/level_01.json, test/game/**. Do NOT edit pubspec.yaml (all packages are already there), lib/contracts/**, lib/content/**, lib/main.dart, lib/ui/**, lib/data/**. If you truly need a contract change, write it in docs/CONTRACT_CHANGES.md and use a workaround.

Contract to keep: JumpGame({required String levelId, required GameSettings settings, required GameCallbacks callbacks}) extends FlameGame and implements JumpGameApi. Load the level from assets/levels/<levelId>.json. Show and hide overlays by the names in GameOverlays (the app supplies the widgets): add hud on start, death on death, levelComplete at the real finish, controls when settings.buttonControls is true. Fire every GameCallbacks event. Play sounds with GameAudio.play(Sfx.x). The app shows death messages; you only set lastDeathCause.

MILESTONE 1: playable prototype. Do this first and fast; it is for a 9:00 AM submission.
- Pseudo-3D renderer exactly as SRS 3.1: draw the world into a 180x320 offscreen image every frame (PictureRecorder + toImageSync), then draw it scaled to the screen with FilterQuality.none, letterboxed to keep the aspect ratio. Perspective projection, tiles as quads drawn far to near, fog toward the horizon, colours from the level palette. Draw the player from primitives as a small pixel runner with a 2-frame run cycle; use assets/images/player.png instead if it exists.
- Third-person camera behind and above the player that eases between lanes.
- Auto-run, 3 lanes, swipe left/right/up/down (threshold from settings), jump, slide, fast drop. Fixed physics step of 1/120 s with an accumulator, so runs are deterministic.
- Tiles S, X, J, L and C (Fake Confidence). Death on falling or hitting something: freeze 0.4 s, then show the death overlay; retryFromCheckpoint() restarts.
- lib/game/dev_main.dart: a runnable entry point (flutter run -t lib/game/dev_main.dart) with GameWidget and simple debug overlays (death count, tap to retry), so the game can be tested without the app.
- assets/levels/level_00.json: the tutorial "Trust Issues" (S, X and B only, speed 7). It must pass test/levels_test.dart.
Commit "M1: playable prototype" and push.

MILESTONE 2: all mechanics.
- Tile behaviours as plug-in classes in lib/game/tiles/, registered by code (adding one = one class + one registry line): B, H, C, R, I, G, D, F, using params from the level file and defaults from LEVEL_FORMAT.md. Map each to its DeathCause.
- PatternEngine in lib/game/patterns/ that follows "How a tile is chosen" in LEVEL_FORMAT.md exactly. Track which pattern slot each tile came from, and fire onPatternDiscovered the first time the player triggers each slot.
- Checkpoints with a 1 s respawn countdown; the deaths, elapsedMs, progress and checkpointMarks values; the real finish at finishRow sets result, fires onLevelComplete and shows levelComplete. Fake Finish shows "LEVEL COMPLETE!" in the world for 1 s, then the floor drops.
- Invisible tiles: once stood on, draw them as faint outlines for the rest of the session.
- assets/levels/level_01.json "Betrayal Boulevard": introduces C and H with a 3-step pattern.
- Unit tests in test/game/ for PatternEngine (it must agree with resolve() in test/levels_test.dart) and for the level loader.
Commit "M2: all tile mechanics + patterns" and push.

MILESTONE 3: feel.
- Ghost replay (FR-70 to FR-73): record at 20 Hz; replay the last failed attempt as a see-through player; respect settings.ghostsEnabled.
- Tells (FR-30) for levels with index 2 or higher, never colour alone (a 1-pixel crack or notch).
- Screen shake and haptics (HapticFeedback), each only if enabled in settings; a GameAudio call for every Sfx.
- Make moveLeft, moveRight, jump and slide work for the on-screen buttons.
Commit "M3: ghosts, tells, juice" and push.

After each milestone run flutter analyze (zero issues) and flutter test (all passing) and fix problems before committing. Aim for 60 FPS: allocate nothing in the render loop and reuse Paint and Path objects. When done, open a pull request from feat/game to main (use gh if it is installed; otherwise tell me the link to open it) and list what works and what doesn't.
```

## Person B: the app and backend (paste into Claude Code, once)

Start from an up-to-date clone: `git checkout main`, then `git pull`, then open Claude Code in the repo folder and paste:

```text
You are building the app shell, local storage and Supabase backend of JUMP, a Flutter + Flame pixel-art runner for Android. The repo is already set up; work in it.

Read first: docs/SRS.md (sections 2, 4.6, 4.8–4.10, 5, 6.1–6.3), docs/WORK_SPLIT.md, docs/LEVEL_FORMAT.md, every file in lib/contracts/ and lib/content/, and lib/game/jump_game.dart. That game file is a placeholder that someone else is replacing on another branch; its constructor and JumpGameApi will not change, so build against it.

Git: create and work on branch feat/app. Commit and push after each milestone.

Only edit: lib/main.dart, lib/app/**, lib/ui/**, lib/data/**, supabase/**, test/app/**, android/app/src/main/AndroidManifest.xml. Do NOT edit lib/game/**, lib/contracts/**, lib/content/**, assets/levels/**, pubspec.yaml (everything is already there: flutter_riverpod 3, hive, hive_flutter, shared_preferences, supabase_flutter, flame, flame_audio). If you truly need a contract change, write it in docs/CONTRACT_CHANGES.md and use a workaround.

Look and feel: a retro pixel UI. Font family 'PressStart2P' (already bundled) everywhere. Colours: background #1a1c2c, accent #ffcd75, danger #b13e53, success #a7f070. Square 2–4 px borders, no rounded Material look, chunky buttons that shift down when pressed, short fades between screens. Portrait only (SystemChrome). Add the INTERNET permission to the main AndroidManifest.

MILESTONE 1: app shell and game screen. Do this first; it is for a 9:00 AM submission.
- App shell with Riverpod (ProviderScope) and a simple router.
- Screens FR-100 (title, "Tap to Jump"), FR-102 (main menu) and FR-103 (level select from levelCatalog, with locked state, stars, best time and fewest deaths).
- Game screen: GameWidget<JumpGame> with an overlayBuilderMap entry for every GameOverlays name:
  - HUD: deaths, a mm:ss.t timer, a progress bar with checkpoint marks and a pause button, driven by the JumpGameApi ValueListenables.
  - Pause menu (FR-105).
  - Death overlay (FR-106): pickDeathMessage(lastDeathCause, previous: lastMessage) and the death count; tapping anywhere calls retryFromCheckpoint.
  - Level complete (FR-107).
  - On-screen controls (FR-06).
  The placeholder game's slide() fakes a death, so add a debug button to test the death overlay.
Commit "M1: app shell, menus, game screen + overlays" and push.

MILESTONE 2: saving on the phone.
- Settings screen (FR-110), saved with shared_preferences and exposed as a GameSettings provider. The volume sliders set GameAudio.sfxVolume and GameAudio.musicVolume. Play menu music with GameAudio.playMusic.
- Hive store for level progress (best time, fewest deaths, total deaths, stars, completed, unlocked), journal discoveries and a pending-sync queue. Finishing a level unlocks the next one (FR-53). Stars follow FR-54, using parTimeMs and deathTarget from the level JSON.
- Pattern Journal screen (FR-108): for each level, read "patterns" from assets/levels/<id>.json and show each pattern as a row of slots. A slot shows "?" until it is discovered (from onPatternDiscovered), then shows the tileInfo name, colour and symbol. Reveal every slot once the level is complete.
- Profile screen (FR-111).
Commit "M2: settings, progress, journal" and push.

MILESTONE 3: Supabase.
- supabase/migrations/001_init.sql:
  - Tables profiles, levels, level_progress, runs and journal_entries. Seed levels with all 5 levels, taking min_time_ms, par_time_ms and death_target from the JSON files.
  - RLS on every table, exactly as SRS 6.2.
  - Views speedrun_board and hall_of_shame.
  - A SECURITY DEFINER function submit_run as in SRS 6.3: auth check, minimum time, death range, a limit of 30 calls per minute, insert the run, upsert the best progress, return the rank. Grant EXECUTE to authenticated only.
- Read SUPABASE_URL and SUPABASE_ANON_KEY from --dart-define. If they are missing or the network is down, the app must still work fully offline: no crashes and no spinners that never end.
- Auth (FR-80 to FR-82): "Play as Guest" signs in anonymously. Optional email sign-up and sign-in links to the anonymous user. The display name must be unique, 3–16 characters, and checked against a small banned-word list. Skip Google sign-in unless it is trivial.
- SupabaseRepository and a sync queue: upload progress, the journal, and runs (through rpc submit_run) when online. On a conflict keep the better value (FR-83).
- Leaderboard screen (FR-109): a Speedrun tab for each level plus a Hall of Shame tab, showing the top 50 and the player's own rank. Cache it and show an "offline" label when there is no network (FR-93).
- supabase/README.md: how to run the migration in the Supabase SQL editor, which auth providers to enable, and the exact flutter run command with --dart-define.
Commit "M3: Supabase auth, sync, leaderboards" and push.

After each milestone run flutter analyze (zero issues) and flutter test (all passing) and fix problems before committing. Never commit keys. When done, open a pull request from feat/app to main (use gh if it is installed; otherwise tell me the link to open it) and list what works and what doesn't.
```

---

## Person C: content (5 prompts plus some tasks by hand)

### Setup (once)

```text
git clone https://github.com/khushirustagi051/JUMP.io
cd JUMP.io
git checkout -b feat/content
```

The best tool is **Antigravity** (free). Open the `JUMP.io` folder in it and its built-in AI can read and edit the files directly. With Gemini or ChatGPT in a browser instead, copy each file's contents into the prompt and paste the answer back into the file.

After each prompt, save the file, then:

```text
git add -A
git commit -m "content: <what you did>"
git push -u origin feat/content
```

If Flutter is installed, run `flutter test` before pushing. If not, ask A or B to run it on your branch.

### Prompt C1: LinkedIn post (needed by 9:00 AM)

```text
Write a LinkedIn post for our college hackathon project. Save it as docs/LINKEDIN.md.

Project: JUMP – Just Uno More Jump. A pixel-art 3D runner game for Android, built in one week at APP-O-THON 2026. The camera sits behind the player as they run across three lanes of floating platforms, and the platforms troll you: they slide away, collapse, spin, turn invisible or change gravity. Every level is the same each time, so every death teaches you the level's hidden pattern. There is a Pattern Journal, ghost replays of your last attempt, funny death messages, and a "Hall of Shame" leaderboard for the most deaths.
Tech: Flutter, the Flame game engine, a custom pixelated pseudo-3D renderer, Supabase (auth, Postgres, leaderboards).
Team: <our 3 names>. Repo: https://github.com/khushirustagi051/JUMP.io

Rules: under 150 words, a fun hook as the first line, no more than 3 emojis, end with 4–6 hashtags. It must tag Labyrinth and CHRIST University – CUCS (write them as @Labyrinth and @CHRIST University – CUCS so we can turn them into real tags). Mention that a short gameplay clip is attached.
```

### Prompt C2: death messages

Open `lib/content/death_messages.dart` (in a browser AI, paste its contents where it says `<paste the file here>`).

```text
I'm making a funny troll platformer game called JUMP. Every time the player dies, it shows a short sarcastic message based on what killed them. Here is my Dart file:

<paste the file here>

Rewrite the whole file. Keep the imports, the map name, the DeathCause keys and the pickDeathMessage function exactly as they are. Only replace the lists so every DeathCause has 7 messages.

Rules: every message under 55 characters. Family-friendly: no swearing and nothing about real people. Each one roasts the player or the platform and fits its cause:
- fell: fell into the void
- barrier: ran into a wall
- lowBar: didn't slide under a bar
- betrayal: the platform slid away
- halfGone: half the platform vanished
- fakeConfidence: the platform collapsed after landing
- spinCycle: a spinning platform threw them off
- invisible: misjudged an invisible platform
- gravity: gravity suddenly changed
- delayedTroll: a trap fired a few seconds later
- fakeFinish: the finish line was fake

Inside single-quoted strings, write apostrophes as \'. Output only the complete Dart file.
```

### Prompt C3: Pattern Journal text

Open `lib/content/tile_info.dart`.

```text
This Dart file holds the text for the "Pattern Journal" in my troll platformer game JUMP. Each tile type gets a name, a description, an ARGB colour and a one-character symbol:

<paste the file here>

Rewrite the whole file. Keep the class, the map name, every TileCode key, every name, every symbol and every colour exactly as they are. Only rewrite the description strings. Each description must be under 80 characters, witty but genuinely useful: say what the tile does and hint at how to survive it (for example, "Lands you, then leaves you. Jump off fast."). Output only the complete Dart file.
```

### Prompt C4: levels 2 and 3

Open `docs/LEVEL_FORMAT.md` and paste its contents into the prompt.

```text
Here is the level file format for my runner game:

<paste docs/LEVEL_FORMAT.md here>

Following that format exactly, write two level files.

1. assets/levels/level_02.json. id "level_02", name "Now You See Me". Introduces I (Invisible Betrayal) and F (Fake Finish), and uses tiles from earlier levels (S, B, H, C, X, J, L). speed 9, gravity 1.0, finishRow 200, 3 checkpoints. Use a 4-step pattern that is shifted by a different offset in each lane. Put one Fake Finish row ("F F F") about 20 rows before finishRow.

2. assets/levels/level_03.json. id "level_03", name "Spin Doctor". Introduces R (Spin Cycle) and G (Gravity Issues). speed 10, finishRow 220, 3 checkpoints. Use at least one reversed pattern, and switch patterns halfway through using a second lanes entry with a later "from". Add params for R and G.

For both: rows 0–4 are all S. Every checkpoint row is "S S S" in rows. Never 3 rows in a row that are X in all lanes. Every row must leave at least one lane the player can survive. minTimeMs = round(finishRow / speed × 1000 × 0.9); parTimeMs = about 1.8 × minTimeMs; deathTarget 15 for level 2 and 20 for level 3. Use a different 6-colour palette for each level (dark background first). Before answering, check every rule above yourself. Output the two JSON files in separate code blocks, with nothing else.
```

### Prompt C5: level 4

```text
Using the same level format as before (paste docs/LEVEL_FORMAT.md again if this is a new chat), write assets/levels/level_04.json:

id "level_04", name "The Long Con". It is the final level and mixes every tile type: S, B, H, C, R, I, G, D, F, X, J, L. It introduces D (The Delayed Troll) with params {"aheadRows": 4, "trap": "spikes"}. Include TWO Fake Finish rows, at about rows 200 and 245. speed 11, finishRow 270, 4 checkpoints, deathTarget 25. Use 3 different patterns: at least one reversed and one switched partway through.

Rules: rows 0–4 are all S. Checkpoint rows are "S S S". Never 3 rows in a row that are X in all lanes. Every row leaves a survivable lane. minTimeMs = round(finishRow / speed × 1000 × 0.9); parTimeMs = about 1.8 × minTimeMs. Use a 6-colour palette that looks menacing (dark background first). Check every rule before answering. Output only the JSON.
```

**If the level checker fails:** paste the error message from `flutter test test/levels_test.dart` into the same chat with "Fix this error and output the whole corrected JSON again." That counts as a bonus prompt.

### Tasks done by hand (no AI needed)

- [ ] **Supabase project** (about 10 min): create a free project at supabase.com. Under Authentication, turn on **anonymous sign-ins** and **Email**. Send B the **Project URL** and the **anon key** in the group chat. Never put them in git.
- [ ] **Sound effects** (about 20 min): make them at [sfxr.me](https://sfxr.me) and export as WAV into `assets/audio/sfx/` with exactly these names: `jump.wav`, `land.wav`, `laneChange.wav`, `trap.wav`, `death.wav`, `checkpoint.wav`, `fakeFinish.wav`, `levelComplete.wav`, `uiTap.wav`.
- [ ] **Music** (about 10 min): find 2 CC0 chiptune loops on [OpenGameArt](https://opengameart.org) (filter the licence to CC0), convert them to OGG, and save them as `assets/audio/music/menu.ogg` and `assets/audio/music/level.ogg`. Keep all audio under 5 MB in total.
- [ ] **CREDITS.md**: add a row for every sound and track (name, author, licence, link).
- [ ] **LinkedIn post**: post the text from C1 with the 15-second gameplay clip from A, tagging Labyrinth and CHRIST University – CUCS. Then put the post link in the Google Form.
- [ ] **Final demo prep** (11 Dec): record a 2-minute backup video of the full game and make the 1-slide tech stack summary for the presentation.
