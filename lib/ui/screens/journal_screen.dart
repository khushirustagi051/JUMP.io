import 'package:flutter/material.dart';

import '../../content/tile_info.dart';
import '../../contracts/game_contract.dart';
import '../../data/progress.dart';
import '../live_scene.dart';
import '../style.dart';

/// Every trap you have set off, with what it does. Unknown ones stay "???":
/// you only learn a trap by falling for it.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  static const _traps = [
    TileCode.fakeConfidence,
    TileCode.halfGone,
    TileCode.betrayal,
    TileCode.invisible,
    TileCode.spikes,
    TileCode.delayedTroll,
    TileCode.spinCycle,
    TileCode.gravity,
    TileCode.pattern,
    TileCode.fakeFinish,
  ];

  Set<String>? _known;

  @override
  void initState() {
    super.initState();
    Progress.load().then((p) {
      if (mounted) setState(() => _known = p.discovered);
    });
  }

  @override
  Widget build(BuildContext context) {
    final known = _known;
    final found = known == null ? 0 : _traps.where((t) => known.contains(t.code)).length;
    return Scaffold(
      backgroundColor: Ui.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const LiveScene(build: MenuScenes.ruins),
          Container(color: const Color(0xC007060F)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: const Padding(padding: EdgeInsets.only(right: 16), child: PxText('<', 20)),
                      ),
                      const PxText('TRAP JOURNAL', 18, color: Ui.gold),
                      const Spacer(),
                      PxText('$found OF ${_traps.length} FOUND', 9, color: Ui.dim),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: known == null
                        ? const Center(child: PxText('...', 14))
                        : GridView.count(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 12,
                            childAspectRatio: 4.6,
                            children: [for (final t in _traps) _entry(t, known.contains(t.code))],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _entry(TileCode t, bool known) {
    final info = tileInfo[t]!;
    final col = Color(info.color);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: known ? const Color(0xCC0B0910) : const Color(0x8807060F),
        border: Border.all(color: known ? col : Ui.locked, width: 1.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: known ? col : const Color(0x44000000),
              border: Border.all(color: known ? Ui.white : Ui.locked, width: 1.4),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: PxText(
                known ? info.symbol : '?',
                12,
                color: known ? (col.computeLuminance() > 0.45 ? Ui.ink : Ui.white) : Ui.lockedText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PxText(known ? info.name.toUpperCase() : '? ? ?', 8, color: known ? Ui.gold : Ui.lockedText),
                const SizedBox(height: 6),
                PxText(
                  known ? info.description.toUpperCase() : 'FALL FOR IT TO FIND OUT.',
                  6,
                  color: known ? Ui.white : Ui.lockedText,
                  height: 1.6,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
