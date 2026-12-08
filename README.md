# JUMP – Just Uno More Jump

**Just one more jump. What could possibly go wrong?**

JUMP is a pixel-art 3D runner for Android, built with Flutter and Flame and backed by Supabase. The camera sits behind the player, who runs across a three-lane track of floating tiles over a void, and every tile is hiding something. Platforms slide away, split in half, collapse, spin, turn invisible or flip gravity. Each level is the same on every attempt, so each death teaches you part of its hidden pattern.

*JUMP. Fall. Rage. Respawn. Repeat.*

## Documents

- [Software Requirements Specification](docs/SRS.md)
- [Work split and prompts](docs/WORK_SPLIT.md)
- [Level file format](docs/LEVEL_FORMAT.md)

## Run

```
flutter pub get
flutter run                              # the app
flutter run -t lib/game/dev_main.dart    # the game alone (after Milestone 1)
flutter test                             # includes the level checker
```

## Tech stack

| Layer | Technology |
| --- | --- |
| App | Flutter (Dart 3) |
| Game engine | Flame |
| Rendering | Pseudo-3D projection drawn at 180 × 320 and scaled up with nearest-neighbour sampling |
| State | Riverpod |
| Local storage | Hive, shared_preferences |
| Backend | Supabase (Auth, Postgres, RLS) |

## Built for

APP-O-THON 2026 · CHRIST University – CUCS
