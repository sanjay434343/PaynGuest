import 'dart:ui';
import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:sprung/sprung.dart';
import '../services/theme_service.dart';

class AppNavItem {
  const AppNavItem({required this.icon, required this.label});

  final List<List<dynamic>> icon;
  final String label;
}

/// Floating frosted-glass bottom navigation bar with a smoothly sliding
/// active pill indicator and an optional animated top action row
/// (left circular button, center segmented pill, right eye toggle button).
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.items,
    this.showTopRow = false,
    this.leftIcon = HugeIcons.strokeRoundedCompass,
    this.onLeftTap,
    this.centerOptions = const [],
    this.selectedCenterIndex = 0,
    this.onCenterSelected,
    this.moreExpanded = false,
    this.onMoreTap,
    this.onCenterAiTap,
    this.centerAiPageBuilder,
    this.mainBarProgress = 1.0,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AppNavItem> items;

  final bool showTopRow;
  final List<List<dynamic>> leftIcon;
  final VoidCallback? onLeftTap;
  final List<String> centerOptions;
  final int selectedCenterIndex;
  final ValueChanged<int>? onCenterSelected;
  final bool moreExpanded;
  final VoidCallback? onMoreTap;
  final VoidCallback? onCenterAiTap;
  final WidgetBuilder? centerAiPageBuilder;
  final double mainBarProgress;

  static const List<AppNavItem> userItems = [
    AppNavItem(icon: HugeIcons.strokeRoundedHome01, label: 'Home'),
    AppNavItem(icon: HugeIcons.strokeRoundedBuilding03, label: 'PaynGuest'),
    AppNavItem(icon: HugeIcons.strokeRoundedMapsLocation01, label: 'Map'),
    AppNavItem(icon: HugeIcons.strokeRoundedFavourite, label: 'Favourites'),
  ];

  static const List<AppNavItem> ownerItems = [
    AppNavItem(icon: HugeIcons.strokeRoundedDashboardSquare01, label: 'Home'),
    AppNavItem(icon: HugeIcons.strokeRoundedFavourite, label: 'Favourites'),
    AppNavItem(icon: HugeIcons.strokeRoundedUser, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    final glassBg = isDark
        ? const Color(0xFF1E293B).withValues(alpha: 0.82)
        : Colors.white.withValues(alpha: 0.85);
    final borderCol = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final pillColor = ThemeService.primary;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated floating top row: [Left Circle] [Center Pill] [Eye Circle]
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Sprung.underDamped,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: showTopRow
                  ? Padding(
                      key: const ValueKey('top_row_visible'),
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _GlassCircleButton(
                            icon: leftIcon,
                            glassBg: glassBg,
                            borderCol: borderCol,
                            onTap: onLeftTap,
                          ),
                          const SizedBox(width: 10),
                          if (centerOptions.isNotEmpty)
                            Flexible(
                              child: _GlassSegmentedPill(
                                options: centerOptions,
                                selectedIndex: selectedCenterIndex,
                                onSelected: onCenterSelected,
                                glassBg: glassBg,
                                borderCol: borderCol,
                                activeColor: isDark
                                    ? cs.primary.withValues(alpha: 0.25)
                                    : Colors.black.withValues(alpha: 0.07),
                              ),
                            ),
                          const SizedBox(width: 10),
                          _GlassCircleButton(
                            icon: moreExpanded
                                ? HugeIcons.strokeRoundedCancel01
                                : HugeIcons.strokeRoundedMoreHorizontal,
                            glassBg: glassBg,
                            borderCol: borderCol,
                            isActive: moreExpanded,
                            onTap: onMoreTap,
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('top_row_empty')),
            ),

            // Floating curved pill Navigation Bar with live scroll-driven heightFactor
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: mainBarProgress.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 220),
              curve: Sprung.criticallyDamped,
              builder: (context, progress, child) {
                final clamped = progress.clamp(0.0, 1.0);
                if (clamped <= 0.01) return const SizedBox.shrink();
                return ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: clamped,
                    child: Opacity(opacity: clamped, child: child),
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    height: 62,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: glassBg,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: borderCol, width: 1.1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final count = items.length;
                        final hasCenterAi =
                            (onCenterAiTap != null ||
                                centerAiPageBuilder != null) &&
                            count == 4;
                        final slotCount = hasCenterAi ? count + 1 : count;
                        final slotWidth = constraints.maxWidth / slotCount;
                        final selectedSlot = hasCenterAi && selectedIndex >= 2
                            ? selectedIndex + 1
                            : selectedIndex;

                        return Stack(
                          children: [
                            // Smoothly sliding active pill
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              left: selectedSlot * slotWidth + 2,
                              top: 0,
                              bottom: 0,
                              width: slotWidth - 4,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: pillColor,
                                  borderRadius: BorderRadius.circular(26),
                                ),
                              ),
                            ),

                            // Icons row
                            Row(
                              children: [
                                for (var i = 0; i < count; i++) ...[
                                  if (hasCenterAi && i == 2)
                                    Expanded(
                                      child: Tooltip(
                                        message: 'AI Chat',
                                        child: Center(
                                          child: centerAiPageBuilder != null
                                              ? OpenContainer(
                                                  transitionDuration:
                                                      const Duration(
                                                        milliseconds: 420,
                                                      ),
                                                  closedElevation: 4,
                                                  openElevation: 0,
                                                  closedShape:
                                                      const CircleBorder(),
                                                  closedColor:
                                                      ThemeService.primary,
                                                  openColor: Theme.of(
                                                    context,
                                                  ).scaffoldBackgroundColor,
                                                  closedBuilder:
                                                      (
                                                        ctx,
                                                        openContainer,
                                                      ) => InkWell(
                                                        onTap: () {
                                                          HapticFeedback.selectionClick();
                                                          openContainer();
                                                        },
                                                        customBorder:
                                                            const CircleBorder(),
                                                        child: const SizedBox(
                                                          width: 44,
                                                          height: 44,
                                                          child: Center(
                                                            child: HugeIcon(
                                                              icon: HugeIcons
                                                                  .strokeRoundedSparkles,
                                                              size: 22,
                                                              strokeWidth: 2.0,
                                                              color: ThemeService
                                                                  .onPrimary,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                  openBuilder: (ctx, _) =>
                                                      centerAiPageBuilder!(ctx),
                                                )
                                              : GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () {
                                                    HapticFeedback.selectionClick();
                                                    onCenterAiTap!();
                                                  },
                                                  child: Container(
                                                    width: 44,
                                                    height: 44,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          ThemeService.primary,
                                                      shape: BoxShape.circle,
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: ThemeService
                                                              .primary
                                                              .withValues(
                                                                alpha: 0.45,
                                                              ),
                                                          blurRadius: 10,
                                                          offset: const Offset(
                                                            0,
                                                            3,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    child: const Center(
                                                      child: HugeIcon(
                                                        icon: HugeIcons
                                                            .strokeRoundedSparkles,
                                                        size: 22,
                                                        strokeWidth: 2.0,
                                                        color: ThemeService
                                                            .onPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  Builder(
                                    builder: (context) {
                                      final item = items[i];
                                      final selected = i == selectedIndex;
                                      return Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            onDestinationSelected(i);
                                          },
                                          child: Tooltip(
                                            message: item.label,
                                            child: Center(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  AnimatedScale(
                                                    duration: const Duration(
                                                      milliseconds: 240,
                                                    ),
                                                    curve: Curves.easeOutCubic,
                                                    scale: selected
                                                        ? 0.83
                                                        : 1.0,
                                                    child: HugeIcon(
                                                      icon: item.icon,
                                                      size: 24,
                                                      strokeWidth: selected
                                                          ? 2.0
                                                          : 1.7,
                                                      color: selected
                                                          ? ThemeService
                                                                .onPrimary
                                                          : (isDark
                                                                ? Colors
                                                                      .grey
                                                                      .shade400
                                                                : Colors
                                                                      .grey
                                                                      .shade700),
                                                    ),
                                                  ),
                                                  AnimatedSize(
                                                    duration: const Duration(
                                                      milliseconds: 260,
                                                    ),
                                                    curve: Curves.easeOutCubic,
                                                    child: selected
                                                        ? TweenAnimationBuilder<
                                                            double
                                                          >(
                                                            key: ValueKey(
                                                              'nav_lbl_${item.label}',
                                                            ),
                                                            tween: Tween(
                                                              begin: 0.0,
                                                              end: 1.0,
                                                            ),
                                                            duration:
                                                                const Duration(
                                                                  milliseconds:
                                                                      340,
                                                                ),
                                                            curve: const Interval(
                                                              0.35,
                                                              1.0,
                                                              curve: Curves
                                                                  .easeOutCubic,
                                                            ),
                                                            builder:
                                                                (
                                                                  _,
                                                                  val,
                                                                  child,
                                                                ) => Opacity(
                                                                  opacity: val,
                                                                  child: Transform.translate(
                                                                    offset: Offset(
                                                                      0,
                                                                      (1 - val) *
                                                                          4,
                                                                    ),
                                                                    child:
                                                                        child,
                                                                  ),
                                                                ),
                                                            child: Padding(
                                                              padding:
                                                                  const EdgeInsets.only(
                                                                    top: 2,
                                                                  ),
                                                              child: Text(
                                                                item.label,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: const TextStyle(
                                                                  color: ThemeService
                                                                      .onPrimary,
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  height: 1.1,
                                                                ),
                                                              ),
                                                            ),
                                                          )
                                                        : const SizedBox.shrink(),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.glassBg,
    required this.borderCol,
    this.isActive = false,
    this.onTap,
  });

  final List<List<dynamic>> icon;
  final Color glassBg;
  final Color borderCol;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: isActive ? cs.primary : glassBg,
          shape: CircleBorder(side: BorderSide(color: borderCol, width: 1.1)),
          child: InkWell(
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: HugeIcon(
                  icon: icon,
                  size: 21,
                  strokeWidth: 1.8,
                  color: isActive
                      ? ThemeService.onPrimary
                      : (isDark ? Colors.white : const Color(0xFF0F172A)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassSegmentedPill extends StatelessWidget {
  const _GlassSegmentedPill({
    required this.options,
    required this.selectedIndex,
    required this.onSelected,
    required this.glassBg,
    required this.borderCol,
    required this.activeColor,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int>? onSelected;
  final Color glassBg;
  final Color borderCol;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            color: glassBg,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: borderCol, width: 1.1),
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 900),
            curve: Sprung.criticallyDamped,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(options.length, (i) {
                  final selected = i == selectedIndex;
                  final label = options[i];
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelected?.call(i);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? activeColor : Colors.transparent,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: ClipRect(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(label),
                          tween: Tween(begin: 1.0, end: 0.0),
                          duration: const Duration(milliseconds: 260),
                          curve: Sprung.criticallyDamped,
                          builder: (context, value, child) {
                            return Transform.translate(
                              offset: Offset(0, value * 16),
                              child: Opacity(
                                opacity: (1.0 - value).clamp(0.0, 1.0),
                                child: child,
                              ),
                            );
                          },
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
