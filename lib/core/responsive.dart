import 'package:flutter/material.dart';

/// Responsive breakpoints and sizing helpers for small phones, regular phones,
/// large phones, and tablets.
class Responsive {
  Responsive._();

  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;
  static double height(BuildContext context) =>
      MediaQuery.sizeOf(context).height;

  static bool isSmallPhone(BuildContext context) => width(context) < 360;
  static bool isPhone(BuildContext context) => width(context) < 600;
  static bool isTablet(BuildContext context) => width(context) >= 600;

  /// Horizontal page padding adapted to screen width.
  static double horizontalPadding(BuildContext context) {
    final w = width(context);
    if (w < 360) return 16;
    if (w < 600) return 24;
    if (w < 900) return 40;
    return 64;
  }

  /// Scale factor for typography & spacing on small phones vs tablets.
  static double scale(BuildContext context) {
    final w = width(context);
    if (w < 360) return 0.90;
    if (w >= 600) return 1.08;
    return 1.0;
  }

  /// Wraps [child] in a centered max-width container so forms and cards
  /// look balanced on tablets and large screens.
  static Widget centeredContainer({
    required BuildContext context,
    required Widget child,
    double maxWidth = 520,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Consistent full-width primary button with aligned text and responsive height.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scale = Responsive.scale(context);
    return SizedBox(
      width: double.infinity,
      height: (52 * scale).clamp(48.0, 58.0),
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: TextStyle(
            fontSize: (16 * scale).clamp(14.0, 18.0),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Consistent full-width outlined button with aligned text and responsive height.
class AppOutlinedButton extends StatelessWidget {
  const AppOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scale = Responsive.scale(context);
    return SizedBox(
      width: double.infinity,
      height: (52 * scale).clamp(48.0, 58.0),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: TextStyle(
            fontSize: (16 * scale).clamp(14.0, 18.0),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

