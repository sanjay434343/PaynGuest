import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/responsive.dart';
import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../widgets/main_cards.dart';
import '../../widgets/pg_photo_view.dart';

class PgDetailsScreen extends StatefulWidget {
  const PgDetailsScreen({super.key, required this.pg, this.heroTag});

  final PgModel pg;
  final String? heroTag;

  @override
  State<PgDetailsScreen> createState() => _PgDetailsScreenState();
}

class _PgDetailsScreenState extends State<PgDetailsScreen> {
  final PageController _pageController = PageController();
  int _activePhotoIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pg = widget.pg;
    final appState = context.watch<AppStateProvider>();
    final isFav = appState.userProfile?.favouritePgIds.contains(pg.id) ?? false;
    final isCompared = appState.comparePgIds.contains(pg.id);
    final pad = Responsive.horizontalPadding(context);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Responsive.centeredContainer(
          context: context,
          maxWidth: 720,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: pad, vertical: 12),
            children: [
              // Custom Top Bar: Back | Property Details | Favourite
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _CircleIconBtn(
                    icon: Icons.chevron_left_rounded,
                    backgroundColor: const Color(0xFF0F172A),
                    iconColor: Colors.white,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Text(
                    'Property Details',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  _CircleIconBtn(
                    icon: isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.06),
                    iconColor: isFav ? Colors.redAccent : null,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      appState.toggleFavourite(pg.id);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Hero Image with Address Pill & Warm Amber Call/Message Buttons
              Hero(
                tag: widget.heroTag ?? 'pg_details_${pg.id}',
                createRectTween: (begin, end) =>
                    MaterialRectCenterArcTween(begin: begin, end: end),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        pg.photos.isNotEmpty
                            ? PageView.builder(
                                controller: _pageController,
                                itemCount: pg.photos.length,
                                onPageChanged: (i) =>
                                    setState(() => _activePhotoIndex = i),
                                itemBuilder: (_, i) => PgPhotoView(
                                  source: pg.photos[i],
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Container(
                                color: cs.primary.withValues(alpha: 0.12),
                                child: Center(
                                  child: Icon(
                                    Icons.apartment_rounded,
                                    size: 72,
                                    color: cs.primary,
                                  ),
                                ),
                              ),
                        Positioned(
                          left: 12,
                          bottom: 12,
                          right: 110,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                pg.address,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CircleIconBtn(
                                icon: Icons.mail_outline_rounded,
                                backgroundColor: const Color(0xFFFDE68A),
                                iconColor: const Color(0xFF0F172A),
                                onTap: () async {
                                  final uri = Uri(
                                    scheme: 'sms',
                                    path: pg.contact,
                                  );
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri);
                                  }
                                },
                              ),
                              const SizedBox(width: 8),
                              _CircleIconBtn(
                                icon: Icons.call_rounded,
                                backgroundColor: const Color(0xFFFDE68A),
                                iconColor: const Color(0xFF0F172A),
                                onTap: () async {
                                  await AnalyticsService.instance.logButtonTap(
                                    'call_pg_owner',
                                    parameters: {'pg_id': pg.id},
                                  );
                                  final uri = Uri(
                                    scheme: 'tel',
                                    path: pg.contact,
                                  );
                                  if (await canLaunchUrl(uri)) {
                                    await launchUrl(uri);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (pg.photos.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: pg.photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final isSelected = i == _activePhotoIndex;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _pageController.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? cs.primary
                                  : Colors.transparent,
                              width: 2.2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: PgPhotoView(
                              source: pg.photos[i],
                              width: 68,
                              height: 62,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 18),

              // Bold Title + Rent
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      pg.name,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '₹${pg.rentMin}/m',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: 26,
                      color: isDark ? Colors.white : Colors.black,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Description
              Text(
                'Description',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                '${pg.name} in ${pg.address} offers ${pg.isAc ? "AC" : "Non-AC"} rooms '
                'with ${pg.sharingTypes.join("/")} sharing options, '
                '${pg.hasFood ? "homely food included" : "flexible meal options"}, '
                'and ${pg.features.join(", ")}. Rent ranges from ${pg.rentRangeLabel}.',
                style: TextStyle(color: Colors.grey.shade600, height: 1.5),
              ),
              const SizedBox(height: 18),

              // Available & Not Available Sections
              Builder(
                builder: (context) {
                  const standardAmenities = [
                    'WiFi',
                    'Washing Machine',
                    'Parking',
                    'Power Backup',
                    'CCTV',
                    'Laundry',
                    'Gym',
                  ];
                  final lowerFeatures = pg.features
                      .map((f) => f.toLowerCase())
                      .toSet();

                  final available = <String>[
                    pg.gender,
                    'Sharing: ${pg.sharingTypes.join(", ")}',
                    if (pg.isAc) 'AC',
                    if (pg.hasFood) 'Food',
                    ...pg.features,
                  ];

                  final notAvailable = <String>[
                    if (!pg.isAc) 'AC',
                    if (!pg.hasFood) 'Food',
                    ...standardAmenities.where(
                      (a) => !lowerFeatures.contains(a.toLowerCase()),
                    ),
                  ];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Available',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: available
                            .map(
                              (item) => _DetailChip(
                                label: item,
                                isDark: isDark,
                                icon: Icons.check_circle_rounded,
                                iconColor: Colors.green.shade600,
                              ),
                            )
                            .toList(),
                      ),
                      if (notAvailable.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Not Available',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: notAvailable
                              .map(
                                (item) => _DetailChip(
                                  label: item,
                                  isDark: isDark,
                                  icon: Icons.cancel_outlined,
                                  iconColor: Colors.redAccent,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),

              // Exact Location Map
              Text(
                'Exact Location',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 190,
                  child: Stack(
                    children: [
                      MapLibreMap(
                        initialCameraPosition: CameraPosition(
                          target: LatLng(pg.latitude, pg.longitude),
                          zoom: 14.5,
                        ),
                        styleString:
                            'https://tiles.openfreemap.org/styles/liberty',
                        scrollGesturesEnabled: false,
                        zoomGesturesEnabled: false,
                        rotateGesturesEnabled: false,
                        tiltGesturesEnabled: false,
                      ),
                      IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              color: cs.tertiary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 6),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              AppOutlinedButton(
                label: 'Compare PGs',
                icon: Icons.compare_arrows_rounded,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  MainCard.openComparePickerSheet(context, appState, pg);
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color? iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
    required this.label,
    required this.isDark,
    this.icon,
    this.iconColor,
  });

  final String label;
  final bool isDark;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
