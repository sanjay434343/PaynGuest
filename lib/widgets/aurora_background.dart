import 'package:flutter/material.dart';
import '../services/theme_service.dart';

/// Seamless, very light yellow aurora gradient sweeping from top-right to left
/// and fading completely into the scaffold background with zero hard edge.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTransparent =
        Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.0);

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: const Alignment(-0.3, 0.45),
                  colors: [
                    ThemeService.primary.withValues(alpha: isDark ? 0.22 : 0.45),
                    ThemeService.primary.withValues(alpha: isDark ? 0.10 : 0.18),
                    bgTransparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
