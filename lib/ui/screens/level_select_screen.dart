import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../contracts/audio.dart';
import '../../contracts/levels.dart';
import '../../data/progress.dart';
import '../live_scene.dart';
import '../style.dart';
import 'game_screen.dart';
import 'journal_screen.dart';
import 'title_screen.dart';

/// What the level select knows about a level file.
class _Card {
  const _Card(this.info, this.name, this.biome, {this.built = true});
  final LevelInfo info;
  final String name;
  final String biome;
  final bool built;
}

class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> {
  List<_Card>? _cards;
  Progress? _progress;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final progress = await Progress.load();
    final cards = <_Card>[];
    for (final info in levelCatalog) {
      try {
        final j = jsonDecode(await rootBundle.loadString('assets/levels/${info.id}.json')) as Map<String, dynamic>;
        final rooms = (j['rooms'] as List).cast<Map>();
        final biome = (rooms.first['biome'] ?? j['biome'] ?? 'meadow') as String;
        cards.add(_Card(info, (j['name'] as String?) ?? info.name, biome));
      } catch (_) {
        cards.add(_Card(info, info.name, 'meadow', built: false));
      }
    }
    if (mounted) {
      setState(() {
        _cards = cards;
        _progress = progress;
      });
    }
  }

  static String _biomeName(String b) => switch (b) {
    'ruins' || 'blue' => 'BLUE RUINS',
    'clock' => 'CLOCKWORK CATHEDRAL',
    'gold' => 'GOLDEN SANCTUM',
    'rot' => 'CORRUPTED SANCTUM',
    'depths' => 'HOLLOW DEPTHS',
    _ => 'FALLEN KINGDOM',
  };

  static Color _accent(String b) => switch (b) {
    'ruins' || 'blue' => const Color(0xFF6FA8E0),
    'clock' => const Color(0xFFD0604A),
    'gold' => const Color(0xFFE8C068),
    'rot' => const Color(0xFFB04AA0),
    'depths' => Ui.violet,
    _ => const Color(0xFFFFA55C),
  };

  Future<void> _play(_Card c) async {
    GameAudio.play(Sfx.uiTap);
    await Navigator.of(context).push(fadeRoute(GameScreen(level: c.info)));
    GameAudio.playMusic(Music.menu);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final progress = _progress;
    _Card? next;
    if (cards != null && progress != null) {
      for (final c in cards) {
        if (c.built && c.info.index <= progress.unlocked) next = c;
      }
    }
    return Scaffold(
      backgroundColor: Ui.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const LiveScene(build: MenuScenes.ruins),
          Container(color: const Color(0x99000000)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 230,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: const Padding(padding: EdgeInsets.only(right: 16), child: PxText('<', 20)),
                            ),
                            const PxText('THE CLIMB', 18, color: Ui.gold),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const PxText('FROM THE KINGDOM\nTO THE DEPTHS.', 8, color: Ui.dim, height: 1.8),
                        const Spacer(),
                        PxButton(
                          'TRAP JOURNAL',
                          height: 44,
                          onTap: () => Navigator.of(context).push(fadeRoute(const JournalScreen())),
                        ),
                        const SizedBox(height: 10),
                        if (next != null)
                          PxButton(
                            progress!.best(next.info.id) == null ? 'PLAY' : 'CONTINUE',
                            primary: true,
                            onTap: () => _play(next!),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: cards == null || progress == null
                        ? const Center(child: PxText('...', 14))
                        : ListView(children: [for (final c in cards) _card(c, progress)]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(_Card c, Progress progress) {
    final locked = !c.built || c.info.index > progress.unlocked;
    final best = progress.best(c.info.id);
    final accent = _accent(c.biome);
    final n = (c.info.index + 1).toString().padLeft(2, '0');
    final sub = !c.built
        ? 'COMING SOON'
        : (best == null ? _biomeName(c.biome) : '${formatTime(best.timeMs)}  ·  ${best.deaths} DEATHS');
    return GestureDetector(
      onTap: locked ? null : () => _play(c),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: locked ? const Color(0xAA07060F) : const Color(0xBB0B0910),
          border: Border.all(color: locked ? Ui.locked : accent, width: 1.4),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            PxText(n, 18, color: locked ? Ui.locked : accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PxText(
                    // Every level shows its name; locked ones are dimmed.
                    c.name.toUpperCase(),
                    9,
                    color: locked ? Ui.lockedText : Ui.white,
                  ),
                  const SizedBox(height: 7),
                  PxText(sub, 7, color: locked ? Ui.lockedText : Ui.dim),
                ],
              ),
            ),
            if (!locked)
              Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      margin: const EdgeInsets.only(left: 3),
                      width: 10,
                      height: 10,
                      color: i < (best?.stars ?? 0) ? Ui.gold : Ui.locked,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
