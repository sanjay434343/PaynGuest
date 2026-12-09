import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

class WelcomePhysicsStage extends StatefulWidget {
  const WelcomePhysicsStage({super.key, this.collapsed = false});

  final bool collapsed;

  @override
  State<WelcomePhysicsStage> createState() => WelcomePhysicsStageState();
}

class WelcomePhysicsStageState extends State<WelcomePhysicsStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  double _elapsed = 0;

  late final List<_SpringItem> _items;
  Size _stageSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _items = [
      _SpringItem(id: 'room', fx: 0.23, fy: 0.17, baseDeg: -7, delay: 0.25),
      _SpringItem(id: 'meal', fx: 0.77, fy: 0.14, baseDeg: 8, delay: 0.36),
      _SpringItem(id: 'study', fx: 0.77, fy: 0.77, baseDeg: 6, delay: 0.47),
      _SpringItem(id: 'chip1', fx: 0.27, fy: 0.79, baseDeg: -5, delay: 0.58),
      _SpringItem(id: 'chip2', fx: 0.77, fy: 0.33, baseDeg: 4, delay: 0.69),
      _SpringItem(id: 'chip3', fx: 0.15, fy: 0.55, baseDeg: 5, delay: 0.80),
      _SpringItem(id: 'logo', fx: 0.50, fy: 0.53, baseDeg: 0, delay: 0.0),
    ];

    _ticker = createTicker(_onTick)..start();
  }

  void replay() {
    _elapsed = 0;
    for (final item in _items) {
      item.x = _stageSize.width * 0.5;
      item.y = _stageSize.height * 0.53;
      item.vx = 0;
      item.vy = 0;
      item.scale = 0;
      item.vs = 0;
      item.isDragging = false;
    }
  }

  void _onTick(Duration now) {
    if (_stageSize == Size.zero) {
      _lastTick = now;
      return;
    }
    final rawDt = _lastTick == Duration.zero
        ? 0.016
        : (now - _lastTick).inMicroseconds / 1e6;
    _lastTick = now;
    final dt = math.min(0.032, math.max(0.001, rawDt));
    _elapsed += dt;

    final w = _stageSize.width;
    final h = _stageSize.height;

    for (var i = 0; i < _items.length; i++) {
      final o = _items[i];
      final isLogo = o.id == 'logo';
      final collapseToLogo = widget.collapsed && !isLogo;
      final on = _elapsed > o.delay;
      final bob = collapseToLogo ? 0.0 : math.sin(_elapsed * 1.4 + i * 1.7) * 7.0;
      final hx = collapseToLogo ? w * 0.5 : o.fx * w;
      final hy = collapseToLogo ? h * 0.53 : o.fy * h + bob;
      final targetScale = collapseToLogo ? 0.0 : 1.0;

      final posStiffness = collapseToLogo ? 180.0 : 90.0;
      final scaleStiffness = collapseToLogo ? 240.0 : 170.0;

      if (on && !o.isDragging) {
        o.vx += ((hx - o.x) * posStiffness - o.vx * 11) * dt;
        o.vy += ((hy - o.y) * posStiffness - o.vy * 11) * dt;
        o.x += o.vx * dt;
        o.y += o.vy * dt;
      }
      if (on) {
        o.vs += ((targetScale - o.scale) * scaleStiffness - o.vs * 13) * dt;
        o.scale += o.vs * dt;
      }
      o.tiltDeg = o.baseDeg +
          (o.vx * 0.03).clamp(-18.0, 18.0) +
          math.sin(_elapsed + i) * 1.5;
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Widget _buildItemWidget(_SpringItem item) {
    switch (item.id) {
      case 'room':
        return _FloatingCard(
          width: 148,
          label: 'PGs near you',
          child: AspectRatio(
            aspectRatio: 150 / 120,
            child: CustomPaint(painter: _MapPainter(_elapsed)),
          ),
        );
      case 'meal':
        return SizedBox(
          width: 100,
          height: 100,
          child: CustomPaint(painter: _CallPainter(_elapsed)),
        );
      case 'study':
        return _FloatingCard(
          width: 118,
          label: 'Book your room',
          child: AspectRatio(
            aspectRatio: 150 / 120,
            child: CustomPaint(painter: _RoomPainter()),
          ),
        );
      case 'chip1':
        return const _FloatingChip(
          label: '✓ Booking confirmed',
          dark: true,
        );
      case 'chip2':
        return const _FloatingChip(
          label: 'Call the owner',
          dark: false,
        );
      case 'chip3':
        return const _FloatingChip(
          label: '📍 1.2 km away',
          dark: false,
        );
      case 'logo':
      default:
        return Image.asset(
          'assets/logo/logo.png',
          width: 130,
          height: 130,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final newSize = Size(constraints.maxWidth, constraints.maxHeight);
        if (_stageSize == Size.zero && newSize != Size.zero) {
          _stageSize = newSize;
          for (final item in _items) {
            item.x = newSize.width * 0.5;
            item.y = newSize.height * 0.53;
          }
        } else {
          _stageSize = newSize;
        }

        return Stack(
          clipBehavior: Clip.none,
          children: _items.map((item) {
            final s = math.max(0.0, item.scale);
            return Positioned(
              left: item.x,
              top: item.y,
              child: FractionalTranslation(
                translation: const Offset(-0.5, -0.5),
                child: Transform.rotate(
                  angle: item.tiltDeg * math.pi / 180,
                  child: Transform.scale(
                    scale: s,
                    child: GestureDetector(
                      onPanStart: (_) {
                        HapticFeedback.selectionClick();
                        item.isDragging = true;
                        item.vs += 2;
                      },
                      onPanUpdate: (details) {
                        item.vx = details.delta.dx * 40;
                        item.vy = details.delta.dy * 40;
                        item.x += details.delta.dx;
                        item.y += details.delta.dy;
                      },
                      onPanEnd: (_) {
                        HapticFeedback.lightImpact();
                        item.isDragging = false;
                      },
                      onPanCancel: () => item.isDragging = false,
                      child: _buildItemWidget(item),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _SpringItem {
  _SpringItem({
    required this.id,
    required this.fx,
    required this.fy,
    required this.baseDeg,
    required this.delay,
  });

  final String id;
  final double fx;
  final double fy;
  final double baseDeg;
  final double delay;

  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double scale = 0;
  double vs = 0;
  double tiltDeg = 0;
  bool isDragging = false;
}

class _FloatingCard extends StatelessWidget {
  const _FloatingCard({
    required this.width,
    required this.label,
    required this.child,
  });

  final double width;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B5510).withValues(alpha: 0.33),
            blurRadius: 34,
            offset: const Offset(0, 18),
            spreadRadius: -14,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: child,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 7, 6, 3),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF101A36),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingChip extends StatelessWidget {
  const _FloatingChip({required this.label, required this.dark});

  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101A36) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101A36).withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: -8,
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: dark ? Colors.white : const Color(0xFF101A36),
        ),
      ),
    );
  }
}

class _RoomPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 150;
    final sy = size.height / 120;
    canvas.scale(sx, sy);

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 150, 120),
      Paint()..color = const Color(0xFFDDEBF2),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 86, 150, 34),
      Paint()..color = const Color(0xFFC99B6A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(92, 14, 42, 42),
        const Radius.circular(21),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(118, 30),
      8,
      Paint()..color = const Color(0xFFFDD665),
    );
    final winLine = Paint()
      ..color = const Color(0xFFDDEBF2)
      ..strokeWidth = 3;
    canvas.drawLine(const Offset(113, 14), const Offset(113, 56), winLine);
    canvas.drawLine(const Offset(92, 36), const Offset(134, 36), winLine);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 48, 12, 52),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF101A36),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 72, 112, 24),
        const Radius.circular(7),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 62, 30, 16),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFF4F6F8),
    );
    final blanket = Path()
      ..moveTo(62, 70)
      ..lineTo(124, 70)
      ..quadraticBezierTo(132, 70, 132, 78)
      ..lineTo(132, 96)
      ..lineTo(62, 96)
      ..close();
    canvas.drawPath(blanket, Paint()..color = const Color(0xFFFDD665));

    final leg = Paint()
      ..color = const Color(0xFF101A36)
      ..strokeWidth = 5;
    canvas.drawLine(const Offset(22, 96), const Offset(22, 106), leg);
    canvas.drawLine(const Offset(126, 96), const Offset(126, 106), leg);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.elapsed);
  final double elapsed;

  void _drawPin(Canvas canvas, double x, double y, Color color) {
    final path = Path()
      ..moveTo(x, y)
      ..cubicTo(x - 5, y - 7, x - 10, y - 11, x - 10, y - 17)
      ..arcToPoint(
        Offset(x + 10, y - 17),
        radius: const Radius.circular(10),
        clockwise: true,
      )
      ..cubicTo(x + 10, y - 11, x + 5, y - 7, x, y)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawCircle(Offset(x, y - 17), 4, Paint()..color = Colors.white);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 150;
    final sy = size.height / 120;
    canvas.scale(sx, sy);

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 150, 120),
      Paint()..color = const Color(0xFFE8EFE3),
    );
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 11
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(-5, 78), const Offset(155, 52), road);
    canvas.drawLine(const Offset(48, -5), const Offset(70, 125), road);
    canvas.drawLine(const Offset(112, -5), const Offset(100, 125), road);

    // Pulsing user location ring
    final p = (elapsed / 1.8) % 1.0;
    final pulseR = 8.0 + (32.0 - 8.0) * p;
    canvas.drawCircle(
      const Offset(64, 76),
      pulseR,
      Paint()..color = const Color(0xFF4285D9).withValues(alpha: (1.0 - p) * 0.45),
    );
    canvas.drawCircle(
      const Offset(64, 76),
      7,
      Paint()..color = const Color(0xFF2F6FD0),
    );
    canvas.drawCircle(
      const Offset(64, 76),
      7,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );

    _drawPin(canvas, 30, 48, const Color(0xFF101A36));
    _drawPin(canvas, 125, 40, const Color(0xFF101A36));
    _drawPin(canvas, 88, 98, const Color(0xFFE0A800));
  }

  @override
  bool shouldRepaint(covariant _MapPainter oldDelegate) => true;
}

class _CallPainter extends CustomPainter {
  _CallPainter(this.elapsed);
  final double elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.scale(s, s);

    // Pulsing green ring
    final p = (elapsed / 1.4) % 1.0;
    final pulseR = 32.0 + (49.0 - 32.0) * p;
    canvas.drawCircle(
      const Offset(50, 50),
      pulseR,
      Paint()
        ..color = const Color(0xFF25A65A).withValues(alpha: (1.0 - p) * 0.8)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );

    canvas.drawCircle(
      const Offset(50, 50),
      33,
      Paint()..color = const Color(0xFF25A65A),
    );

    // Phone handset
    final phone = Path()
      ..moveTo(39, 35)
      ..lineTo(47, 33)
      ..lineTo(52, 45)
      ..lineTo(46, 49)
      ..quadraticBezierTo(50, 58, 59, 62)
      ..lineTo(63, 56)
      ..lineTo(75, 61)
      ..lineTo(73, 69)
      ..quadraticBezierTo(71, 73, 66, 73)
      ..cubicTo(49, 71, 34, 55, 35, 40)
      ..quadraticBezierTo(35, 36, 39, 35)
      ..close();
    canvas.drawPath(phone, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CallPainter oldDelegate) => true;
}

