import 'package:shared_preferences/shared_preferences.dart';

/// Best result on one level.
class LevelBest {
  const LevelBest(this.timeMs, this.deaths, this.stars);
  final int timeMs;
  final int deaths;
  final int stars;
}

/// Progress saved on the phone: which levels are unlocked and best results.
class Progress {
  Progress._(this._prefs);

  static Progress? _instance;
  final SharedPreferences _prefs;

  static Future<Progress> load() async => _instance ??= Progress._(await SharedPreferences.getInstance());

  /// Index of the highest unlocked level.
  int get unlocked => _prefs.getInt('unlocked') ?? 0;

  bool get soundOn => _prefs.getBool('sound') ?? true;

  /// Trap codes the player has set off at least once (for the journal).
  Set<String> get discovered => (_prefs.getStringList('journal') ?? const []).toSet();

  Future<void> discover(String code) async {
    final d = discovered;
    if (d.add(code)) await _prefs.setStringList('journal', d.toList());
  }

  Future<void> setSound(bool on) => _prefs.setBool('sound', on);

  LevelBest? best(String levelId) {
    final s = _prefs.getString('best_$levelId');
    if (s == null) return null;
    final p = s.split(',').map(int.parse).toList();
    return LevelBest(p[0], p[1], p[2]);
  }

  /// Stars: 1 for finishing, 1 for deaths <= target, 1 for time <= par.
  static int starsFor({required int timeMs, required int deaths, required int parTimeMs, required int deathTarget}) =>
      1 + (deaths <= deathTarget ? 1 : 0) + (timeMs <= parTimeMs ? 1 : 0);

  /// Records a finished run; keeps the best of each value and unlocks the next level.
  Future<void> record(String levelId, int index, {required int timeMs, required int deaths, required int stars}) async {
    final old = best(levelId);
    final next = old == null
        ? LevelBest(timeMs, deaths, stars)
        : LevelBest(
            timeMs < old.timeMs ? timeMs : old.timeMs,
            deaths < old.deaths ? deaths : old.deaths,
            stars > old.stars ? stars : old.stars,
          );
    await _prefs.setString('best_$levelId', '${next.timeMs},${next.deaths},${next.stars}');
    if (index + 1 > unlocked) await _prefs.setInt('unlocked', index + 1);
  }
}
