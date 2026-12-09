import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../providers/app_state_provider.dart';
import '../../services/theme_service.dart';
import '../../widgets/aurora_background.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  String? _selectedSource;

  static const List<_ReferralOption> _sources = [
    _ReferralOption(
      label: 'Friends or Family',
      subtitle: 'Recommended by someone you know',
      gradient: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
      kind: _LogoKind.friends,
    ),
    _ReferralOption(
      label: 'Instagram / Social Media',
      subtitle: 'Reels, posts, or creator mentions',
      gradient: [Color(0xFFFDF2F8), Color(0xFFF5F3FF)],
      kind: _LogoKind.social,
    ),
    _ReferralOption(
      label: 'Google Search',
      subtitle: 'Found us while searching online',
      gradient: [Color(0xFFEFF6FF), Color(0xFFECFDF5)],
      kind: _LogoKind.google,
    ),
    _ReferralOption(
      label: 'College / Workplace',
      subtitle: 'Campus groups or colleagues',
      gradient: [Color(0xFFF0FDFA), Color(0xFFE0F2FE)],
      kind: _LogoKind.college,
    ),
    _ReferralOption(
      label: 'Play Store / App Store',
      subtitle: 'Browsing app store listings',
      gradient: [Color(0xFFECFDF5), Color(0xFFEFF6FF)],
      kind: _LogoKind.store,
    ),
    _ReferralOption(
      label: 'Other',
      subtitle: 'Somewhere else',
      gradient: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
      kind: _LogoKind.other,
    ),
  ];

  Widget _brandIcon(String url, IconData fallbackIcon, Color fallbackColor) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(7),
      child: Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) =>
            Icon(fallbackIcon, color: fallbackColor, size: 22),
      ),
    );
  }

  Widget _buildLogo(_LogoKind kind) {
    switch (kind) {
      case _LogoKind.google:
        return _brandIcon(
          'https://img.icons8.com/color/96/google-logo.png',
          Icons.search_rounded,
          const Color(0xFF4285F4),
        );
      case _LogoKind.social:
        return _brandIcon(
          'https://img.icons8.com/fluency/96/instagram-new.png',
          Icons.camera_alt_rounded,
          const Color(0xFFD62976),
        );
      case _LogoKind.friends:
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFDE68A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.people_alt_rounded,
            color: Color(0xFF0F172A),
            size: 21,
          ),
        );
      case _LogoKind.college:
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFCCFBF1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.school_rounded,
            color: Color(0xFF0F766E),
            size: 21,
          ),
        );
      case _LogoKind.store:
        return _brandIcon(
          'https://img.icons8.com/fluency/96/google-play.png',
          Icons.shop_rounded,
          const Color(0xFF047857),
        );
      case _LogoKind.other:
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.more_horiz_rounded,
            color: Color(0xFF334155),
            size: 21,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.horizontalPadding(context);
    final scale = Responsive.scale(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: AuroraBackground(
        child: SafeArea(
          child: Responsive.centeredContainer(
            context: context,
            maxWidth: 560,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: pad, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    'How did you know\nabout PaynGuest?',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 26 * scale,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Help us understand how you discovered our app.',
                    style: TextStyle(
                      color: isDark
                          ? Colors.grey.shade400
                          : Colors.grey.shade600,
                      fontSize: 14 * scale,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Expanded(
                    child: ListView.separated(
                      itemCount: _sources.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = _sources[index];
                        final selected = _selectedSource == item.label;
                        return InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() => _selectedSource = item.label);
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              gradient: isDark
                                  ? null
                                  : LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: item.gradient,
                                    ),
                              color: isDark
                                  ? (selected
                                        ? ThemeService.primary.withValues(
                                            alpha: 0.16,
                                          )
                                        : const Color(0xFF1E293B))
                                  : null,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? (isDark
                                          ? ThemeService.primary
                                          : const Color(0xFF0F172A))
                                    : (isDark
                                          ? Colors.white.withValues(alpha: 0.1)
                                          : const Color(0xFFE2E8F0)),
                                width: selected ? 2.0 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildLogo(item.kind),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.label,
                                        style: TextStyle(
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          fontSize: 15 * scale,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.subtitle,
                                        style: TextStyle(
                                          fontSize: 12 * scale,
                                          color: isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: selected
                                      ? (isDark
                                            ? ThemeService.primary
                                            : const Color(0xFF0F172A))
                                      : Colors.grey.shade400,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppPrimaryButton(
                    label: 'Continue',
                    onPressed: _selectedSource == null
                        ? null
                        : () {
                            HapticFeedback.mediumImpact();
                            context.read<AppStateProvider>().setReferralSource(
                              _selectedSource!,
                            );
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _LogoKind { friends, social, google, college, store, other }

class _ReferralOption {
  const _ReferralOption({
    required this.label,
    required this.subtitle,
    required this.gradient,
    required this.kind,
  });

  final String label;
  final String subtitle;
  final List<Color> gradient;
  final _LogoKind kind;
}
