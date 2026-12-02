import 'dart:math';
import 'package:flutter/material.dart';
import '../utils/moon_phase.dart';

/// The Moon, drawn for its exact phase: a dark disc with the gold Moon
/// artwork showing through only where it's lit. Seen from the Northern
/// Hemisphere (lit on the right while waxing, on the left while waning).
///
/// Pass [phase] for the exact drawing. [moonPhase] (a name) is the older,
/// image-per-phase fallback.
class MoonPhaseWidget extends StatelessWidget {
  final MoonPhase? phase;
  final String? moonPhase;

  const MoonPhaseWidget({this.phase, this.moonPhase, super.key})
      : assert(phase != null || moonPhase != null);

  /// The gold disc's radius as a fraction of the image (the rest is a thin dark ring).
  static const double _goldRadius = 0.932;

  String _imagePath(String name) {
    switch (name.toLowerCase()) {
      case 'new moon':        return 'assets/images/new_moon.png';
      case 'waxing crescent': return 'assets/images/waxing_crescent.png';
      case 'first quarter':   return 'assets/images/first_quarter.png';
      case 'waxing gibbous':  return 'assets/images/waxing_gibbous.png';
      case 'full moon':       return 'assets/images/full_moon.png';
      case 'waning gibbous':  return 'assets/images/waning_gibbous.png';
      case 'last quarter':    return 'assets/images/last_quarter.png';
      case 'waning crescent': return 'assets/images/waning_crescent.png';
      default:                return 'assets/images/new_moon.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = phase;
    if (p == null) return Image.asset(_imagePath(moonPhase!));

    return Semantics(
      label: '${p.name}, ${p.percentLit}% lit',
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The unlit Moon, with the faintest gold "earthshine".
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // Both colors fully opaque, so the gold halo behind the Moon can't show through.
                gradient: RadialGradient(
                  colors: [Color.alphaBlend(const Color(0xFFDBA54A).withOpacity(0.06), Colors.black), Colors.black],
                  radius: 0.9,
                ),
              ),
            ),
            ClipPath(
              clipper: MoonLitClipper(illumination: p.illumination, waxing: p.waxing, radiusFraction: _goldRadius),
              child: Image.asset('assets/images/full_moon.png', fit: BoxFit.contain),
            ),
          ],
        ),
      ),
    );
  }
}

/// The lit part of the Moon: the outer edge on the lit side is a half circle,
/// and the line between light and dark (the terminator) is a half ellipse
/// whose width follows the lit fraction.
class MoonLitClipper extends CustomClipper<Path> {
  final double illumination;
  final bool waxing;
  final double radiusFraction;

  const MoonLitClipper({required this.illumination, required this.waxing, this.radiusFraction = 1});

  @override
  Path getClip(Size size) => litPath(size, illumination: illumination, waxing: waxing, radiusFraction: radiusFraction);

  static Path litPath(Size size, {required double illumination, required bool waxing, double radiusFraction = 1}) {
    final c = size.center(Offset.zero);
    final r = min(size.width, size.height) / 2 * radiusFraction;
    // Terminator half-width: +r at New (no light), 0 at the quarters, −r at Full.
    final a = r * (1 - 2 * illumination.clamp(0.0, 1.0));
    final side = waxing ? 1.0 : -1.0;

    const steps = 96;
    final path = Path();
    // Outer edge of the lit side, top to bottom.
    for (var s = 0; s <= steps; s++) {
      final phi = -pi / 2 + pi * s / steps;
      final pt = Offset(c.dx + side * r * cos(phi), c.dy + r * sin(phi));
      s == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    // Terminator, bottom back to top.
    for (var s = steps; s >= 0; s--) {
      final phi = -pi / 2 + pi * s / steps;
      path.lineTo(c.dx + side * a * cos(phi), c.dy + r * sin(phi));
    }
    return path..close();
  }

  @override
  bool shouldReclip(MoonLitClipper old) =>
      old.illumination != illumination || old.waxing != waxing || old.radiusFraction != radiusFraction;
}
