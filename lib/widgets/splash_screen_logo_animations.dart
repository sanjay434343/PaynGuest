import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// PG logo splash: G drops in whole, P lands on it and breaks off its corner.
class SplashScreenLogoAnimations extends StatefulWidget {
  const SplashScreenLogoAnimations({
    super.key,
    this.color = const Color(0xFFFDD665),
    this.backgroundColor,
    this.logoScale = 0.55,
  });

  final Color color;
  final Color? backgroundColor;
  final double logoScale;

  @override
  State<SplashScreenLogoAnimations> createState() =>
      _SplashScreenLogoAnimationsState();
}

class _SplashScreenLogoAnimationsState extends State<SplashScreenLogoAnimations>
    with SingleTickerProviderStateMixin {
  static const double _duration = 4.0;
  late final AnimationController _c;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _c =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 2800),
          )
          ..addListener(_haptics)
          ..forward();
  }

  void _haptics() {
    final t = _c.value * _duration;
    if (_last < 0.93 && t >= 0.93) HapticFeedback.lightImpact();
    if (_last < _hit && t >= _hit) HapticFeedback.heavyImpact();
    _last = t;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _PgPainter(_c, widget.color, widget.logoScale),
    );
  }
}

const double _hit = 2.3;
const double _g = 3200;

Path _parse(String d) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final part in d.split('Z')) {
    if (part.isEmpty) continue;
    path.addPolygon([
      for (final p in part.substring(1).split('L'))
        Offset(double.parse(p.split(' ')[0]), double.parse(p.split(' ')[1])),
    ], true);
  }
  return path;
}

final Path _p = _parse(
  'M597.0 522.0L586.5 518.2L576.8 516.0L561.5 514.2L550.8 514.2L536.0 515.8L520.5 518.2L505.5 522.5L488.8 528.8L473.0 537.2L462.2 544.8L452.0 553.2L439.5 566.0L429.8 579.2L421.2 593.8L415.5 606.2L412.0 616.5L407.5 633.0L405.5 646.0L404.5 658.2L404.5 679.5L405.5 695.2L407.8 712.2L412.5 733.8L414.8 741.0L416.0 746.5L424.2 768.2L427.2 774.5L431.8 782.5L439.5 793.2L444.8 798.2L454.5 804.5L457.8 806.0L463.2 807.8L469.5 808.8L480.5 808.5L484.5 807.8L491.2 805.5L494.2 804.0L500.0 800.2L505.2 795.2L509.0 790.5L513.2 782.0L514.5 777.8L515.2 772.8L515.5 765.2L514.8 758.5L512.5 749.5L509.8 741.5L503.0 727.5L500.0 720.5L498.2 715.2L497.8 710.2L499.0 707.0L500.8 705.2L504.0 704.0L507.8 704.0L519.2 707.2L526.5 708.8L535.5 709.8L547.2 709.8L556.0 708.8L562.0 707.5L570.2 705.2L579.0 702.2L586.2 698.5L595.5 693.0L605.2 685.8L610.2 681.5L614.2 677.5L616.2 674.8L620.2 670.8L623.5 666.8L630.2 656.5L634.8 648.5L640.2 636.2L644.2 623.2L645.2 618.8L646.8 606.0L646.8 594.0L646.0 586.2L644.2 577.5L641.5 569.0L638.5 562.0L634.2 554.0L628.8 545.8L620.8 537.5L612.8 530.8L607.8 527.5ZM555.0 582.0L558.0 583.5L560.8 585.5L565.2 590.2L568.0 595.5L570.5 604.2L570.5 611.5L569.5 617.5L567.8 623.0L564.0 630.5L561.0 634.2L556.8 638.5L548.8 644.2L545.2 646.0L540.8 647.5L535.0 648.5L527.2 648.5L520.2 646.8L515.2 644.2L512.2 642.0L507.8 637.5L506.8 636.0L504.2 630.2L503.0 623.5L503.0 616.2L504.0 610.5L505.8 605.5L509.5 598.0L511.5 595.0L516.0 590.5L520.2 587.0L525.0 583.8L532.2 580.8L537.2 579.5L543.8 579.2L549.8 580.2Z',
);
final Path _cut = _parse(
  'M722.5 580.5L715.0 578.2L707.2 577.2L699.8 577.2L691.8 578.2L683.2 580.2L672.2 584.0L658.8 590.8L658.2 591.2L658.0 592.5L658.2 606.2L657.2 616.8L656.0 624.0L652.2 637.0L649.2 643.2L646.8 650.2L645.0 653.8L636.2 668.0L627.2 679.8L613.5 693.5L606.2 699.2L600.0 703.5L587.2 710.8L577.8 714.8L562.8 719.2L550.5 721.0L535.0 721.2L534.2 722.2L532.5 730.5L531.2 744.0L531.2 748.0L532.5 760.2L535.8 776.0L538.8 784.2L545.0 797.8L554.5 811.8L561.8 820.0L568.5 826.8L575.8 832.8L584.0 838.5L596.5 845.8L605.0 849.5L618.2 854.0L622.5 854.8L624.5 855.5L638.8 857.8L657.8 858.0L664.2 857.5L676.5 855.8L689.2 852.5L709.8 845.2L724.8 837.2L736.0 829.5L743.2 823.5L755.2 811.0L764.5 798.0L769.2 789.0L770.0 786.8L773.5 779.8L775.2 775.0L777.5 766.0L779.0 757.0L779.8 743.8L779.5 734.8L777.0 720.8L774.8 713.5L770.5 704.8L764.2 696.2L758.8 690.8L755.2 688.2L749.0 685.0L743.2 682.8L739.0 681.8L731.8 681.0L718.5 681.2L699.8 684.2L687.8 687.8L683.0 688.8L670.5 694.0L665.5 696.8L658.2 702.5L654.0 706.8L651.2 710.8L649.2 715.0L647.8 720.5L647.2 724.0L647.5 731.8L649.0 737.0L651.2 741.2L655.0 745.0L657.8 747.0L663.0 749.2L667.0 750.0L676.2 750.0L682.8 748.5L692.8 744.8L699.8 742.8L703.2 743.2L705.5 745.2L706.5 747.8L706.5 750.2L705.8 753.5L703.5 757.8L695.8 765.5L687.0 771.0L676.5 775.0L666.0 776.5L657.2 776.5L652.8 776.0L646.8 774.8L642.2 773.2L637.8 771.0L631.8 767.2L624.5 760.2L618.8 751.5L617.5 748.8L615.8 742.8L615.0 738.8L614.8 727.8L615.5 720.8L618.0 712.5L623.0 702.5L628.5 694.8L632.0 690.5L636.2 686.2L643.2 681.0L652.0 675.2L658.5 672.0L661.2 671.2L668.8 668.0L681.5 665.2L691.0 664.2L699.0 664.0L708.8 664.8L715.5 666.0L722.0 666.0L727.5 664.8L732.5 662.5L735.8 660.2L740.8 655.8L744.0 652.0L747.2 645.8L749.8 639.8L751.5 632.8L752.2 626.5L752.2 621.0L751.5 613.5L750.8 610.5L746.5 600.5L743.5 595.8L741.2 593.0L733.2 586.2L728.0 583.0Z',
);
final Path _full = _parse(
  'M722.50 580.50L731.00 584.75L741.25 593.00L746.50 600.50L750.75 610.50L752.25 621.00L752.25 626.50L751.50 632.75L749.75 639.75L744.00 652.00L742.75 653.75L735.75 660.25L732.50 662.50L727.50 664.75L722.00 666.00L715.50 666.00L708.75 664.75L699.00 664.00L681.50 665.25L668.75 668.00L658.50 672.00L652.00 675.25L643.25 681.00L636.25 686.25L628.50 694.75L623.00 702.50L618.00 712.50L615.50 720.75L614.75 727.75L614.75 735.00L615.75 742.75L618.00 750.00L624.50 760.25L631.75 767.25L642.25 773.25L652.75 776.00L666.00 776.50L676.50 775.00L687.00 771.00L695.75 765.50L703.50 757.75L705.25 754.75L706.50 750.25L706.50 747.75L705.50 745.25L703.25 743.25L699.75 742.75L682.75 748.50L676.25 750.00L667.00 750.00L663.00 749.25L657.75 747.00L651.25 741.25L649.00 737.00L647.50 731.75L647.25 724.00L647.75 720.50L649.25 715.00L651.25 710.75L654.00 706.75L658.25 702.50L665.50 696.75L670.50 694.00L683.00 688.75L699.75 684.25L718.50 681.25L731.75 681.00L743.25 682.75L749.00 685.00L755.25 688.25L758.75 690.75L764.25 696.25L770.50 704.75L774.75 713.50L777.00 720.75L779.50 734.75L779.75 743.75L779.00 757.00L777.50 766.00L775.25 775.00L769.25 789.00L764.50 798.00L755.25 811.00L743.25 823.50L736.00 829.50L724.75 837.25L709.75 845.25L689.25 852.50L677.75 855.50L664.25 857.50L657.75 858.00L638.75 857.75L624.50 855.50L618.25 854.00L605.00 849.50L596.50 845.75L586.25 840.00L575.75 832.75L568.50 826.75L555.75 813.25L545.00 797.75L538.75 784.25L535.75 776.00L532.75 762.00L531.75 753.50L530.66 738.22L531.11 724.72L532.21 715.90L535.00 702.97L539.08 690.43L544.35 678.33L550.72 666.71L558.09 655.61L566.39 645.08L575.50 635.15L585.35 625.87L595.83 617.28L606.85 609.42L622.24 600.16L638.21 592.38L650.44 587.57L662.79 583.69L675.15 580.79L699.75 577.25L710.00 577.50L715.00 578.25Z',
);
final _sparks = [
  (
    'M736.2 473.0L733.2 472.2L728.0 472.2L722.2 474.0L719.0 476.2L715.2 480.0L713.0 484.0L711.8 487.8L711.0 492.5L710.0 495.5L710.0 496.8L707.0 509.0L704.8 522.0L704.5 528.0L705.5 531.5L707.0 534.2L709.5 536.8L713.8 539.0L715.8 539.5L719.2 539.5L721.0 539.0L725.0 537.0L728.5 533.5L732.8 525.0L738.0 511.5L742.8 501.8L744.8 496.8L746.5 489.8L746.5 484.5L745.8 481.8L744.0 478.8L741.2 475.8L739.5 474.5Z',
    Offset(704.5, 539.8),
  ),
  (
    'M806.0 513.0L801.2 508.8L798.0 507.2L794.8 506.5L788.5 506.8L784.2 508.5L780.2 511.0L770.0 520.8L751.2 540.5L749.2 544.2L748.2 548.0L748.5 552.0L749.2 554.2L751.0 557.0L754.0 559.5L757.0 560.8L760.0 561.2L764.0 561.2L766.5 560.5L773.2 556.8L802.0 537.0L806.0 533.2L807.0 531.8L808.5 528.5L809.2 525.2L809.2 520.8L808.8 518.5Z',
    Offset(748.2, 561.5),
  ),
  (
    'M824.8 580.8L823.5 578.2L821.8 576.2L819.2 574.5L816.0 573.0L813.8 572.5L809.2 572.5L804.8 573.5L798.0 575.8L790.5 577.5L781.5 580.5L779.2 581.8L777.0 584.0L775.5 586.5L774.8 588.8L775.0 594.2L776.5 597.8L779.2 600.8L781.0 601.8L783.5 602.5L794.5 602.2L814.8 600.0L819.8 597.8L822.0 595.8L823.8 593.5L825.0 591.0L825.8 588.0L825.8 584.8Z',
    Offset(774.8, 602.8),
  ),
].map((e) => (_parse(e.$1), e.$2)).toList();
final _shards = [
  (
    'M613.0 605.2L602.5 612.0L589.2 622.2L574.2 636.2L593.8 655.2L614.2 650.2L623.0 621.0Z',
    Offset(601.4, 632.1),
  ),
  (
    'M590.8 674.2L589.2 674.2L565.0 684.0L571.5 718.0L579.2 716.0L592.8 710.0L605.8 702.0L611.0 697.8L610.8 696.0Z',
    Offset(585.2, 695.5),
  ),
  (
    'M622.0 621.2L613.5 650.5L636.2 668.0L638.0 668.5L648.0 651.8L653.5 638.5L656.2 628.0Z',
    Offset(634.1, 642.2),
  ),
  (
    'M575.0 635.5L567.0 644.0L557.8 655.8L550.2 666.8L545.8 675.0L564.5 684.8L566.5 684.8L590.8 675.0L594.8 654.5Z',
    Offset(572.0, 662.9),
  ),
  (
    'M565.8 684.0L546.5 674.0L540.5 686.0L535.8 699.0L532.5 712.2L531.2 722.8L554.5 722.0L564.2 720.5L572.2 718.0Z',
    Offset(551.4, 702.3),
  ),
  (
    'M669.0 582.5L666.5 582.5L655.8 585.5L637.8 592.2L621.0 600.5L612.2 606.2L622.2 622.0L656.2 628.8L659.2 611.5L659.5 592.8L669.0 587.5Z',
    Offset(641.5, 607.0),
  ),
  (
    'M614.2 649.5L594.0 654.5L590.0 673.0L590.0 675.2L610.2 697.5L611.5 697.5L615.0 694.8L628.5 681.2L638.0 668.8L637.5 667.2Z',
    Offset(611.7, 671.3),
  ),
].map((e) => (_parse(e.$1), e.$2)).toList();

class _PgPainter extends CustomPainter {
  _PgPainter(this.anim, this.color, this.logoScale) : super(repaint: anim);

  final Animation<double> anim;
  final Color color;
  final double logoScale;

  double _u(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);

  double _spring(double t, double at, double k) =>
      t < at ? 0 : k * math.exp(-(t - at) * 10) * math.sin((t - at) * 24);

  double _back(double x) =>
      1 + 2.7 * math.pow(x - 1, 3) + 1.7 * math.pow(x - 1, 2);

  /// Free fall from height h, then bounces with restitution e.
  double _drop(double t, double h, double e) {
    final fall = math.sqrt(2 * h / _g);
    if (t < fall) return -h + 0.5 * _g * t * t;
    t -= fall;
    var v = _g * fall * e;
    while (v > 60) {
      final d = 2 * v / _g;
      if (t < d) return -v * t + 0.5 * _g * t * t;
      t -= d;
      v *= e;
    }
    return 0;
  }

  void _tf(
    Canvas c,
    double x,
    double y,
    double deg,
    double sx,
    double sy,
    double px,
    double py,
  ) {
    c.translate(px + x, py + y);
    c.rotate(deg * math.pi / 180);
    c.scale(sx, sy);
    c.translate(-px, -py);
  }

  void _outlined(Canvas c, Path path, double width, double alpha) {
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..blendMode = BlendMode
            .dstOut // see-through gap
        ..color = Colors.black.withValues(alpha: alpha),
    );
    c.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * 4.0;
    final fill = Paint()..color = color;
    final scale = math.min(size.width, size.height * 0.88) * logoScale / 421;

    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-615, -665);
    canvas.saveLayer(null, Paint()); // keeps the gap cut inside the logo

    // G
    final gk =
        _spring(t, 0.93, 0.18) +
        _spring(t, 1.43, 0.07) +
        _spring(t, _hit, 0.17);
    canvas.save();
    _tf(
      canvas,
      0,
      _drop(math.max(0.0, t - 0.1), 1100, 0.3),
      _spring(t, _hit, 7),
      1 + gk,
      1 - gk,
      655,
      858,
    );
    canvas.drawPath(_cut, fill);
    if (t < _hit) canvas.drawPath(_full, fill);
    canvas.restore();

    // P
    if (t >= 1.6) {
      final q = _u(t, 1.6, _hit);
      final rb = _u(t, _hit, _hit + 0.3);
      final pk = _spring(t, _hit, 0.2) + _spring(t, _hit + 0.3, 0.1);
      canvas.save();
      _tf(
        canvas,
        -130 * (1 - q),
        -1100 * (1 - q * q) - 220 * rb * (1 - rb),
        -30 * (1 - q) - 8 * math.sin(math.pi * rb),
        1 + pk,
        1 - pk,
        505,
        808,
      );
      _outlined(canvas, _p, 16, 1);
      canvas.restore();
    }

    if (t < _hit) {
      canvas.restore();
      return;
    }

    // Broken pieces
    final alpha = 1 - _u(t, 3.3, 3.9);
    if (alpha > 0) {
      for (var i = 0; i < _shards.length; i++) {
        final (path, o) = _shards[i];
        var x = o.dx, y = o.dy, r = 0.0;
        var vx = -150.0 - (i * 97) % 260;
        var vy = -250.0 - (i * 173) % 520;
        var w = (i.isOdd ? 1 : -1) * (200.0 + (i * 83) % 300);
        for (var s = _hit; s < t; s += 1 / 240) {
          vy += _g / 240;
          x += vx / 240;
          y += vy / 240;
          r += w / 240;
          if (y > 845 && vy > 0) {
            y = 845;
            vy *= -0.4;
            vx *= 0.7;
            w *= 0.6;
          }
        }
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(r * math.pi / 180);
        canvas.translate(-o.dx, -o.dy);
        _outlined(canvas, path, 5, alpha);
        canvas.restore();
      }
    }

    // Impact sparks
    for (var i = 0; i < _sparks.length; i++) {
      final (path, o) = _sparks[i];
      final k = _back(_u(t, _hit + i * 0.05, _hit + 0.3 + i * 0.05));
      if (k <= 0.01) continue;
      canvas.save();
      _tf(canvas, 0, 0, 0, k, k, o.dx, o.dy);
      canvas.drawPath(path, fill);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PgPainter old) =>
      old.color != color || old.logoScale != logoScale;
}
