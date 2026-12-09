import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/aurora_background.dart';

const double _tau = math.pi * 2;

// ---------------------------------------------------------------------------
// Motion helpers
// ---------------------------------------------------------------------------

/// Damped spring as a Curve: overshoots ~15% then settles.
class _SpringCurve extends Curve {
  const _SpringCurve({this.damping = 6.0, this.freq = 3.2});
  final double damping;
  final double freq;

  @override
  double transformInternal(double t) {
    if (t >= 1) return 1.0;
    return 1 - math.exp(-damping * t) * math.cos(freq * math.pi * t);
  }
}

const _spring = _SpringCurve();

/// Maps [v] inside the window [a]..[b] to 0..1 through curve [c].
double _seg(double v, double a, double b, [Curve c = Curves.easeOutCubic]) {
  if (b <= a) return v >= b ? 1.0 : 0.0;
  return c.transform(((v - a) / (b - a)).clamp(0.0, 1.0));
}

/// Element presence: springs in during [a]..[b] of the enter value [e] and is
/// sucked back toward the centre shape on exit [x], staggered by index [i].
double _pop(
  double e,
  double x,
  int i,
  double a,
  double b, [
  Curve c = _spring,
]) {
  final s = math.min(i * 0.04, 0.4);
  return _seg(e, a, b, c) * (1 - _seg(x, s, s + 0.55, Curves.easeInBack));
}

/// Places [child] at [target] (offset from the stage centre). At p = 0 it sits
/// collapsed in the centre shape; at p = 1 it is at its target. Spring
/// overshoot (p > 1) makes it fly slightly past and settle back.
class _Fly extends StatelessWidget {
  const _Fly({
    required this.target,
    required this.p,
    required this.child,
    this.rot = 0,
  });

  final Offset target;
  final double p;
  final double rot;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: target * p,
      child: Transform.rotate(
        angle: (1 - p) * rot,
        child: Transform.scale(
          scale: p.clamp(0.0, 1.5),
          child: Opacity(opacity: p.clamp(0.0, 1.0), child: child),
        ),
      ),
    );
  }
}

Color _cardColor(bool dark) => dark ? const Color(0xFF1E293B) : Colors.white;
Color _accent(bool dark) =>
    dark ? ThemeService.primary : ThemeService.onPrimary;
Color _onAccent(bool dark) => dark ? ThemeService.onPrimary : Colors.white;

BoxDecoration _cardDeco(
  bool dark, {
  double radius = 18,
  Color? glow,
  double glowAlpha = 0.0,
}) {
  return BoxDecoration(
    color: _cardColor(dark),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.18 : 0.045),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
      if (glow != null && glowAlpha > 0)
        BoxShadow(color: glow.withValues(alpha: glowAlpha), blurRadius: 16),
    ],
  );
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  /// Endless idle loop. One lap = 8s; scenes only use whole multiples of it.
  late final AnimationController _loop;

  /// 0 -> 1 every time a page is shown (entrance choreography).
  late final AnimationController _enter;

  /// 0 -> 1 when leaving a page (elements get sucked into the shape).
  late final AnimationController _exit;

  /// Spring-driven page index. The single background shape reads this and
  /// morphs between page shapes (it can overshoot, which gives the squish).
  late final AnimationController _shape;

  int _page = 0;
  bool _busy = false;
  int _navCount = 0;
  final Set<int> _firedHaptics = {};

  static const _sceneHapticMarks = <List<double>>[
    [0.15, 0.35, 0.55, 0.75],
    [0.12, 0.34, 0.56, 0.78],
    [0.15, 0.40, 0.54, 0.68, 0.82],
    [0.15, 0.30, 0.45, 0.70, 0.85],
  ];

  static const _pages = [
    _OnboardingPageData(
      title: 'Find a PG that\nfeels like home.',
      subtitle:
          'Discover verified paying guest stays, rooms, and hostels tailored to your budget and lifestyle.',
    ),
    _OnboardingPageData(
      title: 'Search & filter\nin seconds.',
      subtitle:
          'Filter by rent, AC, food, sharing type, and distance from your college or workplace.',
    ),
    _OnboardingPageData(
      title: 'Verified stays,\nzero guesswork.',
      subtitle:
          'Every listing is checked for transparent pricing, real photos, and direct owner contact.',
    ),
    _OnboardingPageData(
      title: 'Compare, call\n& book directly.',
      subtitle: 'Compare PGs side-by-side and call owners with a single tap.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.logScreenView('OnboardingScreen');
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )
      ..addListener(_onEnterTick)
      ..forward();
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _shape = AnimationController.unbounded(vsync: this, value: 0);
  }

  @override
  void dispose() {
    _loop.dispose();
    _enter.dispose();
    _exit.dispose();
    _shape.dispose();
    super.dispose();
  }

  void _onEnterTick() {
    final marks = _sceneHapticMarks[_page];
    final v = _enter.value;
    for (var i = 0; i < marks.length; i++) {
      if (v >= marks[i] && _firedHaptics.add(i)) {
        if (i == marks.length - 1) {
          HapticFeedback.lightImpact();
        } else {
          HapticFeedback.selectionClick();
        }
      }
    }
  }

  Future<void> _goTo(int target) async {
    if (_busy || target == _page || target < 0 || target >= _pages.length) {
      return;
    }
    _busy = true;
    _navCount++;
    HapticFeedback.lightImpact();
    // Shape starts morphing immediately, while the old elements are sucked in.
    _shape.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 140, damping: 13),
        _shape.value,
        target.toDouble(),
        _shape.velocity,
      ),
    );
    await _exit.forward(from: 0);
    if (!mounted) return;
    _enter.value = 0;
    _exit.value = 0;
    _firedHaptics.clear();
    setState(() => _page = target);
    _enter.forward();
    _busy = false;
  }

  void _next() {
    if (_busy) return;
    if (_page < _pages.length - 1) {
      AnalyticsService.instance.logButtonTap('onboarding_next');
      _goTo(_page + 1);
    } else {
      HapticFeedback.mediumImpact();
      AnalyticsService.instance.logButtonTap('onboarding_get_started');
      _finish();
    }
  }

  void _back() {
    if (_busy || _page == 0) return;
    AnalyticsService.instance.logButtonTap('onboarding_back');
    _goTo(_page - 1);
  }

  void _finish() {
    final appState = context.read<AppStateProvider>();
    if (appState.onboardingCompleted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      appState.completeOnboarding();
    }
  }

  Widget _scene(double e, double x, double t, bool isDark) {
    switch (_page) {
      case 0:
        return _OrbitScene(e: e, x: x, t: t, isDark: isDark);
      case 1:
        return _SearchScene(e: e, x: x, t: t, isDark: isDark);
      case 2:
        return _VerifyScene(e: e, x: x, t: t, isDark: isDark);
      default:
        return _CompareScene(e: e, x: x, t: t, isDark: isDark);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = _pages[_page];
    final isLast = _page == _pages.length - 1;
    final backColor = isDark ? Colors.white : Colors.black;
    final mq = MediaQuery.of(context);

    return MediaQuery(
      // Keep huge system font sizes from breaking the layout.
      data: mq.copyWith(
        textScaler: mq.textScaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.15,
        ),
      ),
      child: Scaffold(
        body: AuroraBackground(
          child: SafeArea(
            child: Responsive.centeredContainer(
              context: context,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 12),
                child: LayoutBuilder(
                  builder: (context, cons) {
                    // 1.0 on a ~360x700 phone; shrinks on small phones and
                    // grows (capped) on big phones / tablets.
                    final ui = math
                        .min(cons.maxWidth / 340, cons.maxHeight / 640)
                        .clamp(0.8, 1.25)
                        .toDouble();
                    final btnH = (54 * ui).clamp(48.0, 60.0).toDouble();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Brand
                        SizedBox(
                          height: 40 * ui,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'PaynGuest',
                              style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                fontStyle: FontStyle.italic,
                                fontSize: 22 * ui,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : ThemeService.onPrimary,
                              ),
                            ),
                          ),
                        ),

                        // Motion stage: one morphing shape + page elements.
                        // A square that fills the free space (max 440).
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v < -250 && _page < _pages.length - 1) {
                                _next();
                              } else if (v > 250) {
                                _back();
                              }
                            },
                            child: LayoutBuilder(
                              builder: (context, sc) {
                                final side = math.max(
                                  120.0,
                                  math.min(
                                    math.min(sc.maxWidth, sc.maxHeight),
                                    440.0,
                                  ),
                                );
                                return Center(
                                  child: SizedBox(
                                    width: side,
                                    height: side,
                                    child: AnimatedBuilder(
                                      animation: Listenable.merge([
                                        _loop,
                                        _enter,
                                        _exit,
                                        _shape,
                                      ]),
                                      builder: (context, _) {
                                        final t = _loop.value * _tau;
                                        final shapePop = _navCount == 0
                                            ? _seg(
                                                _enter.value,
                                                0,
                                                0.45,
                                                _spring,
                                              )
                                            : 1.0;
                                        return FittedBox(
                                          fit: BoxFit.contain,
                                          child: SizedBox(
                                            width: 300,
                                            height: 300,
                                            child: Stack(
                                              alignment: Alignment.center,
                                              clipBehavior: Clip.none,
                                              children: [
                                                Positioned.fill(
                                                  child: CustomPaint(
                                                    painter: _ShapePainter(
                                                      s: _shape.value,
                                                      t: t,
                                                      pop: shapePop,
                                                      isDark: isDark,
                                                    ),
                                                  ),
                                                ),
                                                _scene(
                                                  _enter.value,
                                                  _exit.value,
                                                  t,
                                                  isDark,
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),

                        // Title (word-by-word) + subtitle (fade up)
                        ConstrainedBox(
                          constraints: BoxConstraints(minHeight: 146 * ui),
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_enter, _exit]),
                            builder: (context, _) {
                              return Opacity(
                                opacity:
                                    (1 - Curves.easeIn.transform(_exit.value))
                                        .clamp(0.0, 1.0),
                                child: _AnimatedCopy(
                                  data: data,
                                  e: _enter.value,
                                  isDark: isDark,
                                  ui: ui,
                                ),
                              );
                            },
                          ),
                        ),
                        SizedBox(height: 12 * ui),

                        // Dot indicator
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_pages.length, (i) {
                            final active = i == _page;
                            return GestureDetector(
                              onTap: () => _goTo(i),
                              behavior: HitTestBehavior.opaque,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                width: active ? 26 : 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? _accent(isDark)
                                      : (isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.2,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.14,
                                              )),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            );
                          }),
                        ),
                        SizedBox(height: 16 * ui),

                        // Bottom controls
                        Row(
                          children: [
                            AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.centerLeft,
                              child: _page > 0
                                  ? Row(
                                      children: [
                                        SizedBox(
                                          height: btnH,
                                          child: OutlinedButton(
                                            onPressed: _back,
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: backColor,
                                              side: BorderSide(
                                                color: isDark
                                                    ? Colors.white38
                                                    : Colors.black45,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 22,
                                                  ),
                                              shape: const StadiumBorder(),
                                            ),
                                            child: Text(
                                              'Back',
                                              style: TextStyle(
                                                color: backColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            Expanded(
                              child: SizedBox(
                                height: btnH,
                                child: ElevatedButton(
                                  onPressed: _next,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _accent(isDark),
                                    foregroundColor: _onAccent(isDark),
                                    elevation: 0,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    transitionBuilder: (child, anim) =>
                                        FadeTransition(
                                          opacity: anim,
                                          child: SlideTransition(
                                            position: Tween<Offset>(
                                              begin: const Offset(0, 0.4),
                                              end: Offset.zero,
                                            ).animate(anim),
                                            child: child,
                                          ),
                                        ),
                                    child: Row(
                                      key: ValueKey(isLast),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isLast ? 'Get Started' : 'Next',
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (!isLast) ...[
                                          const SizedBox(width: 8),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 19,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
}

// ---------------------------------------------------------------------------
// Copy: title words rise in one by one, subtitle types itself out
// ---------------------------------------------------------------------------

class _AnimatedCopy extends StatelessWidget {
  const _AnimatedCopy({
    required this.data,
    required this.e,
    required this.isDark,
    required this.ui,
  });

  final _OnboardingPageData data;
  final double e;
  final bool isDark;

  /// Device-size scale factor (1.0 = reference phone).
  final double ui;

  @override
  Widget build(BuildContext context) {
    final titleColor = isDark ? Colors.white : ThemeService.onPrimary;
    final subColor = isDark ? Colors.grey.shade300 : Colors.grey.shade700;
    final titleStyle = TextStyle(
      fontFamily: 'PlayfairDisplay',
      fontStyle: FontStyle.italic,
      fontSize: 30 * ui,
      fontWeight: FontWeight.w700,
      height: 1.15,
      color: titleColor,
    );
    final subStyle = TextStyle(
      fontSize: 14 * ui,
      height: 1.45,
      color: subColor,
    );

    final lines = <Widget>[];
    var k = 0;
    for (final line in data.title.split('\n')) {
      final words = <Widget>[];
      for (final w in line.split(' ')) {
        final p = _seg(e, k * 0.05, 0.24 + k * 0.05, _spring);
        k++;
        words.add(
          Opacity(
            opacity: p.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, (1 - p) * 24),
              child: Text(w, style: titleStyle),
            ),
          ),
        );
      }
      lines.add(
        Wrap(alignment: WrapAlignment.center, spacing: 8 * ui, children: words),
      );
    }

    // Subtitle fades up as a whole (no typing).
    final sp = _seg(e, 0.28, 0.62);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...lines,
        SizedBox(height: 10 * ui),
        Opacity(
          opacity: sp.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - sp) * 14),
            child: Text(
              data.subtitle,
              textAlign: TextAlign.center,
              style: subStyle,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// The single morphing shape
// ---------------------------------------------------------------------------

class _ShapePainter extends CustomPainter {
  _ShapePainter({
    required this.s,
    required this.t,
    required this.pop,
    required this.isDark,
  });

  /// Spring-driven page index (may overshoot).
  final double s;
  final double t;
  final double pop;
  final bool isDark;

  // width, height, corner radius, vertical shift
  static const _params = [
    (230.0, 230.0, 115.0, 0.0), // circle  - hub
    (290.0, 284.0, 34.0, 0.0), //  panel   - search list
    (214.0, 280.0, 38.0, 0.0), //  tall    - listing card
    (296.0, 276.0, 96.0, 0.0), //  squircle - compare
  ];

  static const _colors = [
    Color(0xFFFDE68A),
    Color(0xFFBFDBFE),
    Color(0xFFBBF7D0),
    Color(0xFFFBCFE8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final i = s.floor().clamp(0, _params.length - 2);
    final f = s - i; // unclamped: overshoot extrapolates the morph
    double l(double a, double b) => a + (b - a) * f;

    final a = _params[i];
    final b = _params[i + 1];
    final w = math.max(10.0, l(a.$1, b.$1));
    final h = math.max(10.0, l(a.$2, b.$2));
    final r = math.min(math.max(0.0, l(a.$3, b.$3)), math.min(w, h) / 2);
    final dy = l(a.$4, b.$4);

    // The shape is not used on the last page: it fades and shrinks away.
    final vis = (1 - (s - 2).clamp(0.0, 1.0)).toDouble();
    if (vis <= 0.01) return;
    final breathe = (1 + 0.012 * math.sin(t * 2)) * pop * (0.9 + 0.1 * vis);
    final center = size.center(Offset(0, dy));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.sin(t) * 0.012);
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: w * breathe,
        height: h * breathe,
      ),
      Radius.circular(r * breathe),
    );

    final cf = f.clamp(0.0, 1.0);
    final base = Color.lerp(_colors[i], _colors[i + 1], cf)!;
    final fill =
        (isDark
                ? base.withValues(alpha: 0.18)
                : Color.lerp(Colors.white, base, 0.6)!)
            .withValues(alpha: (isDark ? 0.18 : 1.0) * vis);

    if (!isDark) {
      canvas.drawRRect(
        rrect.shift(const Offset(0, 10)),
        Paint()
          ..color = base.withValues(alpha: 0.35 * vis)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = (isDark ? Colors.white : Colors.white).withValues(
          alpha: (isDark ? 0.10 : 0.8) * vis,
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShapePainter old) => true;
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - 1,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      _tau * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color;
}

// ---------------------------------------------------------------------------
// Images. Drop real photos at assets/onboarding/<kind>.jpg (room, meal, wifi,
// house, pin, ac, star, rupee) and declare the folder in pubspec.yaml; until
// then a built-in flat illustration is drawn instead.
// ---------------------------------------------------------------------------

class _Pic extends StatelessWidget {
  const _Pic(
    this.kind, {
    required this.w,
    required this.h,
    this.radius = 14,
    this.teal = false,
  });
  final String kind;
  final double w;
  final double h;
  final double radius;

  /// Teal-toned version (used on the last page).
  final bool teal;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: w,
        height: h,
        child: Image.asset(
          'assets/onboarding/$kind.jpg',
          fit: BoxFit.cover,
          color: teal ? const Color(0x590D9488) : null,
          colorBlendMode: BlendMode.srcATop,
          errorBuilder: (_, __, ___) => CustomPaint(
            size: Size(w, h),
            painter: _IllustrationPainter(kind, teal: teal),
          ),
        ),
      ),
    );
  }
}

/// Square photo "sticker" with a white frame.
class _Sticker extends StatelessWidget {
  const _Sticker({
    required this.kind,
    required this.size,
    required this.isDark,
  });
  final String kind;
  final double size;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: _cardColor(isDark),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _Pic(kind, w: size * 0.88, h: size * 0.88, radius: size * 0.26),
    );
  }
}

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.kind, {this.teal = false});
  final String kind;
  final bool teal;

  static const Map<String, List<Color>> _bg = {
    'room': [Color(0xFFFFE4C7), Color(0xFFFFC98B)],
    'meal': [Color(0xFFFFE08A), Color(0xFFFFB74D)],
    'wifi': [Color(0xFFBFE3FF), Color(0xFF7CB8FF)],
    'house': [Color(0xFFD9C8FF), Color(0xFFA78BFA)],
    'pin': [Color(0xFFCFF5DC), Color(0xFF86E0A5)],
    'ac': [Color(0xFFCFF3FF), Color(0xFF7DD3F0)],
    'star': [Color(0xFFFFF1B0), Color(0xFFFFD54F)],
    'rupee': [Color(0xFFFFD1E3), Color(0xFFF58FB5)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = teal
        ? const [Color(0xFFCCFBF1), Color(0xFF2DD4BF)]
        : (_bg[kind] ?? _bg['room']!);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );

    // Map roads span the full rect (so wide strips look right).
    if (kind == 'pin') {
      final road = Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..strokeWidth = size.shortestSide * 0.07
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(0, size.height * 0.72),
        Offset(size.width, size.height * 0.28),
        road,
      );
      canvas.drawLine(
        Offset(size.width * 0.3, 0),
        Offset(size.width * 0.5, size.height),
        road,
      );
      canvas.drawLine(
        Offset(size.width * 0.78, 0),
        Offset(size.width * 0.66, size.height),
        road,
      );
    }

    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate(size.width / 2 - 50 * s, size.height / 2 - 50 * s);
    canvas.scale(s);

    final white = Paint()..color = Colors.white;
    RRect rr(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

    switch (kind) {
      case 'room':
        canvas.drawRRect(rr(58, 14, 28, 30, 5), white);
        canvas.drawCircle(
          const Offset(72, 29),
          7,
          Paint()..color = const Color(0xFFFFB300),
        );
        canvas.drawRRect(
          rr(12, 58, 76, 20, 6),
          Paint()..color = const Color(0xFF7C4A2D),
        );
        canvas.drawRect(
          const Rect.fromLTWH(15, 78, 6, 9),
          Paint()..color = const Color(0xFF7C4A2D),
        );
        canvas.drawRect(
          const Rect.fromLTWH(79, 78, 6, 9),
          Paint()..color = const Color(0xFF7C4A2D),
        );
        canvas.drawRRect(rr(12, 50, 76, 16, 6), white);
        canvas.drawRRect(
          rr(18, 40, 24, 14, 7),
          Paint()..color = const Color(0xFFFCA5A5),
        );
        break;
      case 'meal':
        canvas.drawCircle(const Offset(50, 58), 32, white);
        canvas.drawCircle(
          const Offset(50, 58),
          23,
          Paint()..color = const Color(0xFFF97316),
        );
        final dot = Paint()..color = const Color(0xFFFDBA74);
        canvas.drawCircle(const Offset(42, 52), 5, dot);
        canvas.drawCircle(const Offset(58, 56), 6, dot);
        canvas.drawCircle(const Offset(48, 68), 5, dot);
        final steam = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.85);
        for (final dx in [-12.0, 0.0, 12.0]) {
          final p = Path()
            ..moveTo(50 + dx, 22)
            ..cubicTo(44 + dx, 16, 56 + dx, 10, 50 + dx, 4);
          canvas.drawPath(p, steam);
        }
        break;
      case 'wifi':
        final arc = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = Colors.white;
        for (final r in [16.0, 31.0, 46.0]) {
          canvas.drawArc(
            Rect.fromCircle(center: const Offset(50, 70), radius: r),
            -math.pi * 0.78,
            math.pi * 0.56,
            false,
            arc,
          );
        }
        canvas.drawCircle(const Offset(50, 70), 6, white);
        break;
      case 'house':
        final roof = Path()
          ..moveTo(14, 52)
          ..lineTo(50, 18)
          ..lineTo(86, 52)
          ..close();
        canvas.drawPath(roof, white);
        canvas.drawRRect(rr(24, 50, 52, 34, 4), white);
        canvas.drawRRect(
          rr(43, 60, 14, 24, 3),
          Paint()..color = const Color(0xFF7C3AED),
        );
        canvas.drawRRect(
          rr(30, 58, 10, 10, 2),
          Paint()..color = const Color(0xFFC4B5FD),
        );
        canvas.drawRRect(
          rr(60, 58, 10, 10, 2),
          Paint()..color = const Color(0xFFC4B5FD),
        );
        break;
      case 'pin':
        final red = Paint()..color = const Color(0xFFEF4444);
        canvas.drawCircle(const Offset(50, 40), 18, red);
        final tail = Path()
          ..moveTo(34, 50)
          ..lineTo(50, 82)
          ..lineTo(66, 50)
          ..close();
        canvas.drawPath(tail, red);
        canvas.drawCircle(const Offset(50, 40), 7, white);
        break;
      case 'ac':
        final line = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = Colors.white;
        for (var k = 0; k < 3; k++) {
          final a = k * math.pi / 3;
          final dx = math.cos(a) * 34;
          final dy = math.sin(a) * 34;
          canvas.drawLine(
            Offset(50 - dx, 50 - dy),
            Offset(50 + dx, 50 + dy),
            line,
          );
        }
        canvas.drawCircle(const Offset(50, 50), 7, white);
        break;
      case 'star':
        final star = Path();
        for (var k = 0; k < 10; k++) {
          final r = k.isEven ? 36.0 : 15.0;
          final a = -math.pi / 2 + k * math.pi / 5;
          final pt = Offset(50 + math.cos(a) * r, 54 + math.sin(a) * r);
          if (k == 0) {
            star.moveTo(pt.dx, pt.dy);
          } else {
            star.lineTo(pt.dx, pt.dy);
          }
        }
        star.close();
        canvas.drawPath(star, Paint()..color = const Color(0xFFF59E0B));
        break;
      case 'rupee':
        final tp = TextPainter(
          text: const TextSpan(
            text: '₹',
            style: TextStyle(
              fontSize: 70,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(50 - tp.width / 2, 50 - tp.height / 2));
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IllustrationPainter old) =>
      old.kind != kind || old.teal != teal;
}

// ---------------------------------------------------------------------------
// Scene 1: logo + orbiting photo stickers
// ---------------------------------------------------------------------------

class _OrbitScene extends StatelessWidget {
  const _OrbitScene({
    required this.e,
    required this.x,
    required this.t,
    required this.isDark,
  });
  final double e;
  final double x;
  final double t;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    // kind, size, start angle, radius, direction
    final tiles = <(String, double, double, double, double)>[
      ('room', 56, 0.0, 118.0, 1.0),
      ('meal', 46, 1.05, 118.0, 1.0),
      ('wifi', 52, 2.09, 118.0, 1.0),
      ('house', 46, 3.14, 118.0, 1.0),
      ('ac', 54, 4.19, 118.0, 1.0),
      ('rupee', 44, 5.24, 118.0, 1.0),
      ('pin', 42, 0.8, 74.0, -1.0),
      ('star', 40, 3.9, 74.0, -1.0),
    ];
    final ringColor = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.12,
    );

    final logoP = _pop(e, x, 0, 0.0, 0.5);
    final ringP = _pop(e, x, 1, 0.02, 0.5, Curves.easeOutCubic);
    final ph = (t / _tau * 2) % 1.0;

    Widget tile(int i) {
      final b = tiles[i];
      final p = _pop(e, x, i + 2, 0.12 + i * 0.05, 0.62 + i * 0.05);
      final ang = b.$3 + b.$5 * t;
      return _Fly(
        target: Offset(math.cos(ang) * b.$4, math.sin(ang) * b.$4),
        p: p,
        rot: 1.6,
        child: _Sticker(kind: b.$1, size: b.$2, isDark: isDark),
      );
    }

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        for (final r in [150.0, 236.0])
          CustomPaint(
            size: Size(r, r),
            painter: _RingPainter(
              progress: ringP.clamp(0.0, 1.0),
              color: ringColor,
            ),
          ),
        Opacity(
          opacity: ((1 - ph) * 0.3 * logoP).clamp(0.0, 1.0),
          child: Container(
            width: 86 + ph * 180,
            height: 86 + ph * 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _accent(isDark), width: 2),
            ),
          ),
        ),
        _Fly(
          target: Offset(0, math.sin(t * 2) * 3),
          p: logoP,
          rot: 0.6,
          child: Container(
            width: 88,
            height: 88,
            padding: const EdgeInsets.all(14),
            decoration: _cardDeco(isDark, radius: 28),
            child: Image.asset(
              'assets/logo/logo.png',
              errorBuilder: (_, __, ___) =>
                  Icon(Icons.home_rounded, color: _accent(isDark), size: 40),
            ),
          ),
        ),
        for (var i = 0; i < tiles.length; i++) tile(i),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Scene 2: search bar types, chips toggle, results filter live
// ---------------------------------------------------------------------------

class _SearchScene extends StatelessWidget {
  const _SearchScene({
    required this.e,
    required this.x,
    required this.t,
    required this.isDark,
  });
  final double e;
  final double x;
  final double t;
  final bool isDark;

  Widget _chip(String label, IconData icon, double o) {
    final bg = Color.lerp(_cardColor(isDark), _accent(isDark), o)!;
    final fg = Color.lerp(
      isDark ? Colors.grey.shade300 : Colors.grey.shade800,
      _onAccent(isDark),
      o,
    )!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phase = (t / _tau * 2) % 1.0;
    final live = _seg(e, 0.75, 0.95, Curves.linear);
    final fade = 1 - _seg(phase, 0.9, 0.98, Curves.easeIn);
    final on = [
      for (var i = 0; i < 3; i++)
        _seg(phase, 0.12 + i * 0.14, 0.22 + i * 0.14, Curves.easeOut) *
            fade *
            live,
    ];
    final filter = _seg(phase, 0.58, 0.72, Curves.easeInOutCubic) * fade * live;

    const query = 'PG near my college';
    final n = (_seg(e, 0.1, 0.48, Curves.linear) * query.length).floor();
    final typing = n < query.length && e > 0.08;

    const chipLabels = ['AC', 'Food', 'Under ₹8k'];
    const chipIcons = [
      Icons.ac_unit_rounded,
      Icons.restaurant_rounded,
      Icons.currency_rupee_rounded,
    ];
    const chipX = [-92.0, -16.0, 76.0];

    final cards = <(String, String, String, String)>[
      ('GreenView Boys PG', '₹7,500', '1.2 km • AC • Meals', 'room'),
      ('Sunrise Co-living', '₹12,000', '0.8 km • Non-AC', 'house'),
      ('Comfort Stay PG', '₹6,900', '2.1 km • AC • Meals', 'meal'),
    ];
    const cardY = [-17.0, 47.0, 111.0];

    final floaters = <(String, Offset, double)>[
      ('pin', const Offset(-140, -100), 38),
      ('wifi', const Offset(142, -62), 36),
      ('ac', const Offset(-142, 64), 36),
      ('star', const Offset(140, 104), 38),
    ];

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Search bar
        _Fly(
          target: const Offset(0, -110),
          p: _pop(e, x, 0, 0.0, 0.4),
          child: Container(
            width: 250,
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: _cardDeco(isDark, radius: 22),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: _accent(isDark), size: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${query.substring(0, n)}${typing ? '|' : ''}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Chips
        for (var i = 0; i < 3; i++)
          _Fly(
            target: Offset(chipX[i], -68),
            p: _pop(e, x, i + 1, 0.3 + i * 0.07, 0.62 + i * 0.07),
            child: Transform.scale(
              scale: 1 + 0.08 * math.sin(on[i] * math.pi),
              child: _chip(chipLabels[i], chipIcons[i], on[i]),
            ),
          ),
        // Result cards (card 2 is filtered away, card 3 slides up)
        for (var i = 0; i < 3; i++)
          _Fly(
            target: Offset(0, cardY[i] - (i == 2 ? 64 * filter : 0)),
            p:
                _pop(e, x, i + 4, 0.42 + i * 0.08, 0.78 + i * 0.08) *
                (i == 1 ? (1 - filter) : 1.0),
            child: _ResultCard(
              title: cards[i].$1,
              price: cards[i].$2,
              sub: cards[i].$3,
              kind: cards[i].$4,
              isDark: isDark,
              glow: i == 1 ? 0.0 : filter,
            ),
          ),
        // Floating photo stickers around the panel
        for (var i = 0; i < floaters.length; i++)
          _Fly(
            target: floaters[i].$2 + Offset(0, math.sin(t * 2 + i * 1.6) * 4),
            p: _pop(e, x, i + 7, 0.6 + i * 0.06, 0.95),
            rot: 1.2,
            child: _Sticker(
              kind: floaters[i].$1,
              size: floaters[i].$3,
              isDark: isDark,
            ),
          ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.title,
    required this.price,
    required this.sub,
    required this.kind,
    required this.isDark,
    required this.glow,
  });

  final String title;
  final String price;
  final String sub;
  final String kind;
  final bool isDark;
  final double glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: _cardDeco(
        isDark,
        radius: 16,
        glow: const Color(0xFF16A34A),
        glowAlpha: 0.28 * glow,
      ),
      child: Row(
        children: [
          _Pic(kind, w: 40, h: 40, radius: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            price,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: _accent(isDark),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scene 3: the shape becomes a listing card; laser scan, ticks, stamp
// ---------------------------------------------------------------------------

class _VerifyScene extends StatelessWidget {
  const _VerifyScene({
    required this.e,
    required this.x,
    required this.t,
    required this.isDark,
  });
  final double e;
  final double x;
  final double t;
  final bool isDark;

  static const _green = Color(0xFF16A34A);

  Widget _checkRow(String kind, String label, double tick) {
    return SizedBox(
      width: 170,
      height: 30,
      child: Row(
        children: [
          _Pic(kind, w: 26, h: 26, radius: 8),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          SizedBox(
            width: 22,
            height: 22,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.grey.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                Transform.scale(
                  scale: tick.clamp(0.0, 1.4),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: _green,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exitFade = (1 - _seg(x, 0, 0.4, Curves.linear)).clamp(0.0, 1.0);
    final scan = _seg(e, 0.28, 0.8, Curves.easeInOut);
    final laserAlpha =
        _seg(e, 0.24, 0.32, Curves.linear) *
        (1 - _seg(e, 0.8, 0.9, Curves.linear)) *
        exitFade;
    final shimmerPh = (t / _tau * 2) % 1.0;
    final shimmerVis = _seg(e, 0.95, 1.0, Curves.linear) * exitFade;

    const rows = [
      ('room', 'Real photos'),
      ('rupee', 'Clear pricing'),
      ('house', 'Owner verified'),
    ];
    const rowY = [30.0, 64.0, 98.0];

    final floaters = <(String, Offset, double)>[
      ('meal', const Offset(-134, -78), 38),
      ('wifi', const Offset(136, -24), 36),
      ('pin', const Offset(-136, 48), 36),
      ('star', const Offset(134, 104), 40),
    ];

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Hero photo
        _Fly(
          target: const Offset(0, -84),
          p: _pop(e, x, 0, 0.0, 0.4),
          child: _Pic('room', w: 172, h: 92, radius: 20),
        ),
        // Title
        _Fly(
          target: const Offset(0, -16),
          p: _pop(e, x, 1, 0.12, 0.48),
          child: SizedBox(
            width: 172,
            height: 36,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GreenView Boys PG',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  '₹7,500/mo • 1.2 km',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Checklist rows
        for (var i = 0; i < 3; i++)
          _Fly(
            target: Offset(0, rowY[i]),
            p: _pop(e, x, i + 2, 0.22 + i * 0.1, 0.55 + i * 0.1),
            child: _checkRow(
              rows[i].$1,
              rows[i].$2,
              _seg(e, 0.4 + i * 0.14, 0.56 + i * 0.14, _spring),
            ),
          ),
        // Idle shimmer over the card
        IgnorePointer(
          child: SizedBox(
            width: 214,
            height: 280,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(38),
              child: Opacity(
                opacity: shimmerVis.clamp(0.0, 1.0),
                child: Align(
                  alignment: Alignment(-2.2 + shimmerPh * 4.4, 0),
                  child: Container(
                    width: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: 0.5),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Laser
        IgnorePointer(
          child: SizedBox(
            width: 214,
            height: 280,
            child: Opacity(
              opacity: laserAlpha.clamp(0.0, 1.0),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: scan * 280 - 44,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            _green.withValues(alpha: 0),
                            _green.withValues(alpha: 0.18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: scan * 280 - 1.5,
                    left: -10,
                    right: -10,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: _green,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: _green.withValues(alpha: 0.55),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Verified stamp
        _Fly(
          target: const Offset(70, -132),
          p: _pop(e, x, 5, 0.78, 0.98),
          rot: 2.6,
          child: Transform.rotate(
            angle: -0.21,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: _green,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: _green.withValues(alpha: 0.4),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_rounded, color: Colors.white, size: 15),
                  SizedBox(width: 4),
                  Text(
                    'Verified PG',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Floating photo stickers
        for (var i = 0; i < floaters.length; i++)
          _Fly(
            target: floaters[i].$2 + Offset(0, math.sin(t * 2 + i * 1.6) * 4),
            p: _pop(e, x, i + 6, 0.55 + i * 0.07, 0.95),
            rot: -1.2,
            child: _Sticker(
              kind: floaters[i].$1,
              size: floaters[i].$3,
              isDark: isDark,
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Scene 4: compare two PGs, map strip, action pills
// ---------------------------------------------------------------------------

class _CompareScene extends StatelessWidget {
  const _CompareScene({
    required this.e,
    required this.x,
    required this.t,
    required this.isDark,
  });
  final double e;
  final double x;
  final double t;
  final bool isDark;

  Widget _bar(String label, double target, double fill, Color c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            children: [
              Container(height: 6, color: Colors.grey.withValues(alpha: 0.2)),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: (target * fill).clamp(0.0, 1.0),
                child: Container(height: 6, color: c),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cmpCard({
    required String kind,
    required String name,
    required String price,
    required double rent,
    required double dist,
    required Color color,
    required double fill,
    required double glow,
  }) {
    return Container(
      width: 130,
      padding: const EdgeInsets.all(10),
      decoration: _cardDeco(
        isDark,
        radius: 20,
        glow: const Color(0xFF14B8A6),
        glowAlpha: 0.3 * glow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Pic(kind, w: 110, h: 46, radius: 12, teal: true),
          const SizedBox(height: 7),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
          ),
          Text(
            price,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: _accent(isDark),
            ),
          ),
          const SizedBox(height: 6),
          _bar('Rent', rent, fill, color),
          const SizedBox(height: 6),
          _bar('Distance', dist, fill, color),
        ],
      ),
    );
  }

  Widget _pill(
    String label,
    IconData icon,
    Color color,
    double w,
    double rotate,
  ) {
    return Container(
      width: w,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: rotate,
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fill = _seg(e, 0.3, 0.65);
    final best = _seg(e, 0.72, 0.9, _spring);

    final ph = (t / _tau * 2) % 1.0;
    final callLive =
        _seg(e, 0.9, 1.0, Curves.linear) * (1 - _seg(x, 0, 0.3, Curves.linear));
    final wiggleEnv =
        _seg(ph, 0.0, 0.1, Curves.linear) *
        (1 - _seg(ph, 0.2, 0.3, Curves.linear));
    final wiggle = math.sin(t * 8) * 0.25 * wiggleEnv * callLive;

    Widget callPill() {
      return Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Opacity(
            opacity: ((1 - ph) * 0.35 * callLive).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 1 + ph * 0.5,
              child: Container(
                width: 126,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: const Color(0xFF16A34A),
                ),
              ),
            ),
          ),
          _pill(
            'Call Owner',
            Icons.call_rounded,
            const Color(0xFF16A34A),
            126,
            wiggle,
          ),
        ],
      );
    }

    final bob = math.sin(t * 2) * 3 * _seg(e, 0.92, 1.0, Curves.linear);

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Two PGs slide out from the centre
        _Fly(
          target: const Offset(-72, -34),
          p: _pop(e, x, 0, 0.0, 0.42),
          child: _cmpCard(
            kind: 'room',
            name: 'GreenView PG',
            price: '₹7,500',
            rent: 0.55,
            dist: 0.3,
            color: const Color(0xFF14B8A6),
            fill: fill,
            glow: best,
          ),
        ),
        _Fly(
          target: const Offset(72, -34),
          p: _pop(e, x, 1, 0.05, 0.47),
          child: _cmpCard(
            kind: 'house',
            name: 'Sunrise Stay',
            price: '₹11,000',
            rent: 0.85,
            dist: 0.65,
            color: const Color(0xFFF59E0B),
            fill: fill,
            glow: 0,
          ),
        ),
        // VS badge
        _Fly(
          target: const Offset(0, -34),
          p: _pop(e, x, 2, 0.3, 0.6),
          rot: 3.0,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _accent(isDark),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'VS',
                style: TextStyle(
                  color: _onAccent(isDark),
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
        // Best match tag
        _Fly(
          target: const Offset(-72, -116),
          p: _pop(e, x, 3, 0.72, 0.92),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF14B8A6),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Best match',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        // Actions
        _Fly(
          target: Offset(-66, 98 + bob),
          p: _pop(e, x, 4, 0.55, 0.93),
          child: callPill(),
        ),
        _Fly(
          target: Offset(78, 98 - bob),
          p: _pop(e, x, 5, 0.63, 1.0),
          child: _pill(
            'Save',
            Icons.favorite_rounded,
            const Color(0xFF8B5CF6),
            94,
            0,
          ),
        ),
      ],
    );
  }
}
