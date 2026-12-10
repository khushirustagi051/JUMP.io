import 'package:flutter/material.dart';

import '../../contracts/audio.dart';
import '../live_scene.dart';
import '../style.dart';
import 'level_select_screen.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  @override
  void initState() {
    super.initState();
    GameAudio.playMusic(Music.menu);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ui.ink,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          GameAudio.play(Sfx.uiTap);
          Navigator.of(context).push(fadeRoute(const LevelSelectScreen()));
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            const LiveScene(build: MenuScenes.title),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 28),
                  const PxText('JUMP', 60, color: Ui.gold, align: TextAlign.center, height: 1),
                  const SizedBox(height: 16),
                  const PxText('JUST UNO MORE JUMP', 11, align: TextAlign.center),
                  const Spacer(),
                  const _Blink(child: PxText('TAP TO BEGIN', 14, align: TextAlign.center)),
                  const SizedBox(height: 22),
                  const PxText('APP-O-THON 2026', 8, color: Ui.dim, align: TextAlign.center),
                  SizedBox(height: MediaQuery.sizeOf(context).height * 0.08),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Blink extends StatefulWidget {
  const _Blink({required this.child});
  final Widget child;

  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Opacity(opacity: _c.value < 0.65 ? 1 : 0, child: child),
    child: widget.child,
  );
}

/// A short fade between screens.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 220),
  reverseTransitionDuration: const Duration(milliseconds: 180),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
);
