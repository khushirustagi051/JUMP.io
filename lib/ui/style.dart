import 'package:flutter/material.dart';

import '../contracts/audio.dart';

/// Shared colours and text for the UI. The smooth look (default) uses the
/// Grenze Gotisch blackletter with soft glows; build with PIXEL_ART=true for the original
/// pixel font.
abstract final class Ui {
  static const ink = Color(0xFF0B0910);
  static const white = Color(0xFFF4F0EA);
  static const dim = Color(0xFFB4AACB);
  static const gold = Color(0xFFFFD27A);
  static const blood = Color(0xFFE0303E);
  static const violet = Color(0xFF8A6AF0);
  static const locked = Color(0xFF3A3256);
  static const lockedText = Color(0xFF5A4F7E);

  /// The smooth look (gothic blackletter, rounded controls) matches the art.
  static const smooth = true;

  /// Grenze Gotisch reads smaller than the pixel font at the same size.
  static const _scale = 1.7;

  /// Blackletter is unreadable in capitals: ALL-CAPS strings are shown in
  /// Title Case ("THE CLIMB" -> "The Climb").
  static String text(String s) {
    if (!smooth || s != s.toUpperCase()) return s;
    const small = {'OF', 'THE', 'TO', 'A', 'AN', 'AND', 'FOR', 'IT', 'IS', 'IN', 'ON', 'AT', 'BY'};
    var first = true;
    return s.splitMapJoin(
      RegExp(r"[A-Z']+"),
      onMatch: (m) {
        final w = m[0]!;
        final keepSmall = !first && small.contains(w);
        first = false;
        if (keepSmall) return w.toLowerCase();
        return w[0] + w.substring(1).toLowerCase();
      },
      onNonMatch: (n) {
        if (n.contains(RegExp(r'[.!?\n]'))) first = true;
        return n;
      },
    );
  }

  static TextStyle style(double size, {Color color = white, double height = 1.45, bool bold = true}) => smooth
      ? TextStyle(
          fontFamily: 'GrenzeGotisch',
          fontSize: size * _scale,
          fontVariations: [FontVariation('wght', bold ? 600 : 450)],
          letterSpacing: size * 0.03,
          color: color,
          height: height * 0.85,
          shadows: [
            const Shadow(color: Color(0xCC000000), offset: Offset(0, 1.5), blurRadius: 3),
            if (color != white && color != dim) Shadow(color: color.withValues(alpha: 0.45), blurRadius: 10),
          ],
        )
      : TextStyle(
          fontFamily: 'PressStart2P',
          fontSize: size,
          color: color,
          height: height,
          shadows: const [Shadow(color: ink, offset: Offset(2, 2))],
        );
}

/// UI text: gothic blackletter with a soft shadow.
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
    Ui.text(text),
    textAlign: align,
    style: Ui.style(size, color: color, height: height),
  );
}

/// A button that sinks when pressed: rounded and translucent in the smooth
/// look, chunky in the pixel look.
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
    final p = widget.primary;
    final decoration = Ui.smooth
        ? BoxDecoration(
            gradient: p
                ? const LinearGradient(
                    colors: [Color(0xFFFFE3A0), Color(0xFFE9A94E)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  )
                : LinearGradient(
                    colors: [const Color(0xCC1C1830), const Color(0xCC0B0910)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p ? const Color(0xFFFFF0C8) : const Color(0x88F4F0EA), width: 1.4),
            boxShadow: [
              if (!_down) const BoxShadow(color: Color(0x99000000), offset: Offset(0, 4), blurRadius: 10),
              if (p) const BoxShadow(color: Color(0x55FFD27A), blurRadius: 18),
            ],
          )
        : BoxDecoration(
            color: p ? Ui.gold : const Color(0xCC0B0910),
            border: Border.all(color: p ? Ui.ink : Ui.white, width: 3),
            boxShadow: _down ? null : const [BoxShadow(color: Ui.ink, offset: Offset(0, 4))],
          );
    final textStyle = Ui.smooth
        ? Ui.style(10, color: p ? Ui.ink : Ui.white).copyWith(shadows: p ? const [] : null)
        : TextStyle(fontFamily: 'PressStart2P', fontSize: 13, color: p ? Ui.ink : Ui.white);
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
          decoration: decoration,
          child: Center(child: Text(Ui.text(widget.label), style: textStyle)),
        ),
      ),
    );
  }
}

/// Skull icon for the death counter.
class SkullIcon extends StatelessWidget {
  const SkullIcon({super.key, this.size = 21});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: Ui.smooth ? const _SmoothSkull() : const _Skull()),
  );
}

class _SmoothSkull extends CustomPainter {
  const _SmoothSkull();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final bone = Paint()
      ..isAntiAlias = true
      ..color = Ui.white;
    final shadow = Paint()
      ..isAntiAlias = true
      ..color = const Color(0x99000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    void shape(Canvas c, Paint p, Offset o) {
      c.drawOval(Rect.fromLTWH(s * 0.1, s * 0.04, s * 0.8, s * 0.66).shift(o), p);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.27, s * 0.55, s * 0.46, s * 0.3).shift(o),
          Radius.circular(s * 0.08),
        ),
        p,
      );
    }

    shape(canvas, shadow, const Offset(0, 1.5));
    shape(canvas, bone, Offset.zero);
    final hole = Paint()
      ..isAntiAlias = true
      ..color = Ui.ink;
    canvas.drawOval(Rect.fromLTWH(s * 0.24, s * 0.3, s * 0.2, s * 0.22), hole);
    canvas.drawOval(Rect.fromLTWH(s * 0.56, s * 0.3, s * 0.2, s * 0.22), hole);
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.5, s * 0.52)
        ..lineTo(s * 0.45, s * 0.62)
        ..lineTo(s * 0.55, s * 0.62)
        ..close(),
      hole,
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawRect(Rect.fromLTWH(s * (0.36 + i * 0.1), s * 0.74, s * 0.03, s * 0.1), hole);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 7x7 pixel skull icon.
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
