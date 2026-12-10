import 'package:flutter/material.dart';

import '../contracts/audio.dart';

/// Shared colours and text for the pixel UI.
abstract final class Ui {
  static const ink = Color(0xFF0B0910);
  static const white = Color(0xFFF4F0EA);
  static const dim = Color(0xFFA89CC0);
  static const gold = Color(0xFFFFD27A);
  static const blood = Color(0xFFE0303E);
  static const violet = Color(0xFF8A6AF0);
  static const locked = Color(0xFF3A3256);
  static const lockedText = Color(0xFF4A3F6E);

  static TextStyle style(double size, {Color color = white, double height = 1.45}) => TextStyle(
    fontFamily: 'PressStart2P',
    fontSize: size,
    color: color,
    height: height,
    shadows: const [Shadow(color: ink, offset: Offset(2, 2))],
  );
}

/// Pixel-font text with a hard drop shadow.
class PxText extends StatelessWidget {
  const PxText(
    this.text,
    this.size, {
    super.key,
    this.color = Ui.white,
    this.align = TextAlign.left,
    this.height = 1.45,
  });

  final String text;
  final double size;
  final Color color;
  final TextAlign align;
  final double height;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    style: Ui.style(size, color: color, height: height),
  );
}

/// A chunky button that sinks when pressed.
class PxButton extends StatefulWidget {
  const PxButton(this.label, {super.key, required this.onTap, this.primary = false, this.height = 52});

  final String label;
  final VoidCallback onTap;
  final bool primary;
  final double height;

  @override
  State<PxButton> createState() => _PxButtonState();
}

class _PxButtonState extends State<PxButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final fill = widget.primary ? Ui.gold : const Color(0xCC0B0910);
    final text = widget.primary ? Ui.ink : Ui.white;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        GameAudio.play(Sfx.uiTap);
        widget.onTap();
      },
      child: Padding(
        padding: EdgeInsets.only(top: _down ? 4 : 0, bottom: _down ? 0 : 4),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: widget.primary ? Ui.ink : Ui.white, width: 3),
            boxShadow: _down ? null : const [BoxShadow(color: Ui.ink, offset: Offset(0, 4))],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(fontFamily: 'PressStart2P', fontSize: 13, color: text),
            ),
          ),
        ),
      ),
    );
  }
}

/// 7x7 pixel skull icon.
class SkullIcon extends StatelessWidget {
  const SkullIcon({super.key, this.size = 21});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: const CustomPaint(painter: _Skull()),
  );
}

class _Skull extends CustomPainter {
  const _Skull();
  static const rows = ['.xxxxx.', 'xxxxxxx', 'x..x..x', 'x..x..x', 'xxx.xxx', '.xxxxx.', '.x.x.x.'];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 7;
    final p = Paint()..color = Ui.white;
    final s = Paint()..color = Ui.ink;
    for (final paint in [s, p]) {
      final off = identical(paint, s) ? 2.0 : 0.0;
      for (var j = 0; j < 7; j++) {
        for (var i = 0; i < 7; i++) {
          if (rows[j][i] == 'x') canvas.drawRect(Rect.fromLTWH(i * cell + off, j * cell + off, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String formatTime(int ms) {
  final m = ms ~/ 60000;
  final s = (ms % 60000) ~/ 1000;
  final t = (ms % 1000) ~/ 100;
  return '$m:${s.toString().padLeft(2, '0')}.$t';
}
