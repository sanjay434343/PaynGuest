import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../models/user_profile.dart';
import '../../providers/app_state_provider.dart';
import '../../services/app_router.dart';

// Swap these for your app's existing theme colors if you have constants.
const Color _kYellow = Color(0xFFFBE38A);
const Color _kYellowDeep = Color(0xFFF8D866);
const Color _kNavy = Color(0xFF111936);

class AllSetupScreen extends StatefulWidget {
  const AllSetupScreen({super.key});

  @override
  State<AllSetupScreen> createState() => _AllSetupScreenState();
}

class _AllSetupScreenState extends State<AllSetupScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro; // one-shot choreography
  late final AnimationController _loop; // ambient, repeating
  late final AnimationController _confetti; // burst

  late final Animation<double> _circleScale;
  late final Animation<double> _checkDraw;
  late final Animation<double> _titleT;
  late final Animation<double> _subtitleT;
  late final Animation<double> _chipT;
  late final Animation<double> _cardWipe;
  late final Animation<double> _buttonT;

  late final List<_Particle> _particles;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _confetti = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );

    Animation<double> iv(double a, double b, Curve c) => CurvedAnimation(
      parent: _intro,
      curve: Interval(a, b, curve: c),
    );

    _circleScale = iv(0.00, 0.35, Curves.elasticOut);
    _checkDraw = iv(0.22, 0.45, Curves.easeOutCubic);
    _titleT = iv(0.40, 0.65, Curves.easeOutBack);
    _subtitleT = iv(0.50, 0.75, Curves.easeOutCubic);
    _chipT = iv(0.60, 0.85, Curves.easeOutBack);
    _cardWipe = iv(0.48, 0.78, Curves.easeInOutCubic);
    _buttonT = iv(0.72, 1.00, Curves.easeOutBack);

    final rnd = math.Random(11);
    const palette = [
      Color(0xFF22C55E),
      Color(0xFF3B82F6),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
    ];
    _particles = List.generate(70, (i) {
      return _Particle(
        angle: -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.5,
        speed: 0.35 + rnd.nextDouble() * 0.75,
        size: 5 + rnd.nextDouble() * 6,
        spin: (rnd.nextDouble() - 0.5) * 14,
        color: palette[rnd.nextInt(palette.length)],
        isCircle: rnd.nextBool(),
      );
    });

    _intro.forward();
    _playEntranceHaptics();
  }

  Future<void> _playEntranceHaptics() async {
    // Choreographed to match the visuals: pop -> check -> celebration -> settle
    await Future.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    HapticFeedback.heavyImpact(); // circle pops in

    await Future.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    HapticFeedback.mediumImpact(); // check finishes drawing
    _confetti.forward(from: 0);

    // Confetti "crackle": quick decaying taps
    for (final ms in [70, 90, 120, 160, 220]) {
      await Future.delayed(Duration(milliseconds: ms));
      if (!mounted) return;
      HapticFeedback.selectionClick();
    }

    await Future.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    HapticFeedback.lightImpact(); // button appears
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _onContinue() async {
    if (_leaving) return;
    _leaving = true;
    HapticFeedback.mediumImpact();
    await Future.delayed(const Duration(milliseconds: 90));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    final appState = context.read<AppStateProvider>();
    await appState.completeSetup();
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      final target = appState.selectedRole == UserRole.pgOwner
          ? AppRoutes.ownerHome
          : AppRoutes.userHome;
      context.go(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final scale = Responsive.scale(context);
    final appState = context.watch<AppStateProvider>();
    final name = appState.userProfile?.name ?? 'there';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final green = Colors.green.shade600;

    return Scaffold(
      body: Stack(
        children: [
          // Ambient drifting blobs
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _loop,
              builder: (_, __) =>
                  CustomPaint(painter: _BlobPainter(_loop.value, isDark)),
            ),
          ),

          // Confetti burst
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confetti,
                builder: (_, __) => CustomPaint(
                  painter: _ConfettiPainter(
                    t: _confetti.value,
                    particles: _particles,
                    origin: const Offset(0.5, 0.36),
                  ),
                ),
              ),
            ),
          ),

          // Tap anywhere on the screen = same action as the button
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onContinue,
            ),
          ),

          // Button pinned to the bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Responsive.centeredContainer(
                context: context,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
                  child: _Reveal(
                    animation: _buttonT,
                    dy: 40,
                    child: _ContinueButton(
                      loop: _loop,
                      scale: scale,
                      onPressed: _onContinue,
                    ),
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Responsive.centeredContainer(
              context: context,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Check badge with ripples
                    SizedBox(
                      width: 220 * scale,
                      height: 220 * scale,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_intro, _loop]),
                        builder: (_, __) {
                          return CustomPaint(
                            painter: _RipplePainter(
                              progress: _loop.value,
                              color: green,
                              visible: _circleScale.value.clamp(0.0, 1.0),
                            ),
                            child: Center(
                              child: Transform.scale(
                                scale: _circleScale.value,
                                child: Transform.translate(
                                  offset: Offset(
                                    0,
                                    math.sin(_loop.value * math.pi * 2) * 4,
                                  ),
                                  child: Container(
                                    width: 128 * scale,
                                    height: 128 * scale,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.green.shade400,
                                          Colors.green.shade700,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: green.withValues(alpha: 0.45),
                                          blurRadius: 36,
                                          spreadRadius: 2,
                                          offset: const Offset(0, 14),
                                        ),
                                      ],
                                    ),
                                    child: CustomPaint(
                                      painter: _CheckPainter(_checkDraw.value),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),

                    // "All set," + yellow name card on ONE line
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _Reveal(
                            animation: _titleT,
                            dy: 20,
                            child: Text(
                              'All set,',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontStyle: FontStyle.italic,
                                fontSize: 28 * scale,
                                letterSpacing: -0.5,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          SizedBox(width: 10 * scale),
                          // Card wipes in left -> right
                          AnimatedBuilder(
                            animation: _cardWipe,
                            builder: (_, child) => ClipRect(
                              clipper: _WipeClipper(_cardWipe.value),
                              child: child,
                            ),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12 * scale,
                                vertical: 2 * scale,
                              ),
                              decoration: BoxDecoration(
                                color: _kYellow,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontFamily: 'DancingScript',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 30 * scale,
                                  height: 1.2,
                                  color: _kNavy,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Subtitle
                    _Reveal(
                      animation: _subtitleT,
                      dy: 20,
                      child: Text(
                        'Your account is ready.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.6,
                          ),
                          fontSize: 16 * scale,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Reveals a widget from its left edge to its right edge.
class _WipeClipper extends CustomClipper<Rect> {
  final double t;
  _WipeClipper(this.t);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * t.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(_WipeClipper old) => old.t != t;
}

// ───────────────────────── Reveal helper ─────────────────────────

class _Reveal extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  final double dy;
  final double scaleFrom;

  const _Reveal({
    required this.animation,
    required this.child,
    this.dy = 24,
    this.scaleFrom = 1,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) {
        final v = animation.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * dy),
            child: Transform.scale(
              scale: scaleFrom + (1 - scaleFrom) * v,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── Continue button ─────────────────────────

class _ContinueButton extends StatefulWidget {
  final AnimationController loop;
  final double scale;
  final VoidCallback onPressed;

  const _ContinueButton({
    required this.loop,
    required this.scale,
    required this.onPressed,
  });

  @override
  State<_ContinueButton> createState() => _ContinueButtonState();
}

class _ContinueButtonState extends State<_ContinueButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = widget.scale;
    const base = _kYellow;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticFeedback.selectionClick();
        setState(() => _pressed = true);
      },
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onPressed();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: widget.loop,
          builder: (_, __) {
            // Shimmer sweep + gentle breathing glow
            final sweep = (widget.loop.value * 2 % 1.0);
            final glow =
                0.30 + 0.15 * math.sin(widget.loop.value * math.pi * 2);
            return Container(
              width: double.infinity,
              height: 58 * scale,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(colors: [_kYellow, _kYellowDeep]),
                boxShadow: [
                  BoxShadow(
                    color: base.withValues(alpha: glow),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment(-1.6 + sweep * 3.2, 0),
                        widthFactor: 0.35,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0),
                                Colors.white.withValues(alpha: 0.22),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Let\'s get started',
                          style: TextStyle(
                            color: _kNavy,
                            fontSize: 17 * scale,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Transform.translate(
                          offset: Offset(
                            3 * math.sin(widget.loop.value * math.pi * 4),
                            0,
                          ),
                          child: Container(
                            width: 30 * scale,
                            height: 30 * scale,
                            decoration: const BoxDecoration(
                              color: _kNavy,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 22 * scale,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ───────────────────────── Painters ─────────────────────────

class _CheckPainter extends CustomPainter {
  final double t;
  _CheckPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * 0.28, h * 0.52)
      ..lineTo(w * 0.44, h * 0.67)
      ..lineTo(w * 0.73, h * 0.36);

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}

class _RipplePainter extends CustomPainter {
  final double progress;
  final Color color;
  final double visible;

  _RipplePainter({
    required this.progress,
    required this.color,
    required this.visible,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (visible <= 0) return;
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    for (int i = 0; i < 3; i++) {
      final p = (progress * 1.5 + i / 3) % 1.0;
      final r = maxR * (0.55 + 0.45 * p);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1 - p) + 0.5
        ..color = color.withValues(alpha: (1 - p) * 0.35 * visible);
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.progress != progress || old.visible != visible;
}

class _BlobPainter extends CustomPainter {
  final double t;
  final bool dark;
  _BlobPainter(this.t, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    void blob(Offset c, double r, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: dark ? 0.22 : 0.18),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawCircle(c, r, paint);
    }

    final a = t * math.pi * 2;
    blob(
      Offset(
        size.width * (0.2 + 0.1 * math.sin(a)),
        size.height * (0.15 + 0.05 * math.cos(a)),
      ),
      size.width * 0.6,
      Colors.green,
    );
    blob(
      Offset(
        size.width * (0.85 + 0.08 * math.cos(a)),
        size.height * (0.8 + 0.05 * math.sin(a)),
      ),
      size.width * 0.7,
      Colors.purple,
    );
    blob(
      Offset(
        size.width * (0.7 + 0.1 * math.sin(a + 2)),
        size.height * (0.3 + 0.06 * math.cos(a + 1)),
      ),
      size.width * 0.45,
      Colors.blue,
    );
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t || old.dark != dark;
}

class _Particle {
  final double angle, speed, size, spin;
  final Color color;
  final bool isCircle;
  const _Particle({
    required this.angle,
    required this.speed,
    required this.size,
    required this.spin,
    required this.color,
    required this.isCircle,
  });
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final List<_Particle> particles;
  final Offset origin;

  _ConfettiPainter({
    required this.t,
    required this.particles,
    required this.origin,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    const gravity = 1.6;
    final ox = size.width * origin.dx;
    final oy = size.height * origin.dy;
    final scale = size.shortestSide;

    for (final p in particles) {
      final x = ox + math.cos(p.angle) * p.speed * t * scale * 1.1;
      final y =
          oy +
          math.sin(p.angle) * p.speed * t * scale * 1.1 +
          0.5 * gravity * t * t * scale;
      final opacity = (1 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.5,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
