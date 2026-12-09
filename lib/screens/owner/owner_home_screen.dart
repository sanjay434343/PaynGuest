import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/main_cards.dart';
import '../../widgets/pg_photo_view.dart';
import '../../widgets/profile_tab.dart';
import '../../widgets/typing_quote_text.dart';
import 'owner_pg_form_screen.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key});

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  int _currentIndex = 0;
  bool _isSeedingMock = false;
  bool _isResettingLikes = false;
  String _ownerSearch = '';
  bool _showScrollTop = false;
  final ScrollController _homeScrollCtrl = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _homeScrollCtrl.addListener(_onHomeScroll);
  }

  void _onHomeScroll() {
    if (!_homeScrollCtrl.hasClients) return;
    final show = _homeScrollCtrl.offset > 220;
    if (show != _showScrollTop) {
      setState(() => _showScrollTop = show);
    }
  }

  @override
  void dispose() {
    _homeScrollCtrl.removeListener(_onHomeScroll);
    _homeScrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _seedMockPgs(
    BuildContext context,
    AppStateProvider appState,
  ) async {
    if (_isSeedingMock) return;
    setState(() => _isSeedingMock = true);
    try {
      final count = await appState.seedMockOwnerPgs(count: 100);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $count mock PGs to Firestore')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to add mock PGs: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSeedingMock = false);
    }
  }

  Future<void> _openPgEditor(BuildContext context, PgModel? existing) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OwnerPgFormScreen(existing: existing),
      ),
    );
  }

  Future<void> _confirmDeletePg(
    BuildContext context,
    AppStateProvider appState,
    PgModel item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete PG?'),
        content: Text(
          'Are you sure you want to delete "${item.name}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await appState.deleteOwnerPg(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final name = appState.userProfile?.name ?? 'PG Owner';
    final pgs = appState.ownerPgs;
    final totalFavourites = pgs.fold<int>(
      0,
      (sum, item) => sum + item.favouriteCount,
    );
    final pad = Responsive.horizontalPadding(context);
    final cs = Theme.of(context).colorScheme;
    final titles = ['PG Owner Dashboard', 'Favourites Count', 'Profile'];

    return Scaffold(
      extendBody: true,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: (_currentIndex == 0 && pgs.isNotEmpty)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton.extended(
                onPressed: () => _openPgEditor(context, null),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add PG'),
              ),
            )
          : null,
      body: AuroraBackground(
        child: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _currentIndex,
            children: [
              // 0. OWNER HOME
              Responsive.centeredContainer(
                context: context,
                maxWidth: 720,
                child: Stack(
                  children: [
                    ListView(
                      controller: _homeScrollCtrl,
                      padding: EdgeInsets.symmetric(
                        horizontal: pad,
                        vertical: 16,
                      ),
                      children: [
                        // Top bar: Profile | Title | Notification Bell
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Builder(
                              builder: (context) {
                                final photoUrl =
                                    FirebaseAuth.instance.currentUser?.photoURL;
                                final hasPhoto =
                                    photoUrl != null && photoUrl.isNotEmpty;
                                return GestureDetector(
                                  onTap: () => _goToProfile(context),
                                  child: CircleAvatar(
                                    radius: 20,
                                    backgroundColor:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.05),
                                    backgroundImage: hasPhoto
                                        ? CachedNetworkImageProvider(photoUrl)
                                        : null,
                                    child: hasPhoto
                                        ? null
                                        : const Icon(
                                            Icons.person_outline_rounded,
                                            size: 20,
                                          ),
                                  ),
                                );
                              },
                            ),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white.withValues(alpha: 0.22)
                                        : Colors.black.withValues(alpha: 0.16),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      size: 16,
                                      color: ThemeService.onPrimary,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        appState.isLoadingLocation
                                            ? 'Locating...'
                                            : appState.currentLocationName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Playfair + DancingScript #FDE68A Name + TypingQuoteText
                        Builder(
                          builder: (context) {
                            final playfairStyle = Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  fontFamily: 'PlayfairDisplay',
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 28,
                                  height: 1.15,
                                  letterSpacing: 0.0,
                                );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    style: playfairStyle,
                                    children: [
                                      const TextSpan(text: 'Hey '),
                                      WidgetSpan(
                                        alignment:
                                            PlaceholderAlignment.baseline,
                                        baseline: TextBaseline.alphabetic,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ThemeService.primary,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            '$name,',
                                            style: const TextStyle(
                                              fontFamily: 'DancingScript',
                                              fontStyle: FontStyle.normal,
                                              fontSize: 32,
                                              fontWeight: FontWeight.w700,
                                              color: ThemeService.onPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                TypingQuoteText(
                                  initialText: 'Welcome here',
                                  quoteText: appState.dailyMotivationalQuote,
                                  style: playfairStyle,
                                  quoteStyle: playfairStyle,
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 24),

                        if (pgs.isEmpty)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.add_home_work_outlined,
                                    size: 52,
                                    color: cs.primary,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'You have not listed your PG yet.',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  AppPrimaryButton(
                                    label: 'Add PG Details',
                                    icon: Icons.add_rounded,
                                    onPressed: () =>
                                        _openPgEditor(context, null),
                                  ),
                                  const SizedBox(height: 10),
                                  if (false)
                                    OutlinedButton.icon(
                                      onPressed: _isSeedingMock
                                          ? null
                                          : () =>
                                                _seedMockPgs(context, appState),
                                      icon: _isSeedingMock
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.auto_awesome_rounded,
                                            ),
                                      label: Text(
                                        _isSeedingMock
                                            ? 'Adding 100 Mock PGs...'
                                            : 'Tap to Add 100 Mock PGs',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          )
                        else ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => setState(
                                () => _ownerSearch = v.trim().toLowerCase(),
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Search your PGs by name, city, or rent...',
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                ),
                                suffixIcon: _ownerSearch.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() => _ownerSearch = '');
                                        },
                                      )
                                    : null,
                                filled: true,
                                fillColor:
                                    Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(999),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          if (false)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: OutlinedButton.icon(
                                onPressed: _isSeedingMock
                                    ? null
                                    : () => _seedMockPgs(context, appState),
                                icon: _isSeedingMock
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.auto_awesome_rounded),
                                label: Text(
                                  _isSeedingMock
                                      ? 'Adding 100 Mock PGs...'
                                      : 'Tap to Add 100 Mock PGs to Firestore',
                                ),
                              ),
                            ),
                          for (final item in pgs.where((pg) {
                            if (_ownerSearch.isEmpty) return true;
                            return pg.name.toLowerCase().contains(
                                  _ownerSearch,
                                ) ||
                                pg.city.toLowerCase().contains(_ownerSearch) ||
                                pg.address.toLowerCase().contains(
                                  _ownerSearch,
                                ) ||
                                pg.rentMin.toString().contains(_ownerSearch) ||
                                pg.features.any(
                                  (f) => f.toLowerCase().contains(_ownerSearch),
                                );
                          })) ...[
                            MainCard(
                              pg: item,
                              isCompact: false,
                              heroTag: 'owner_${item.id}',
                              showCompare: false,
                              onEdit: () => _openPgEditor(context, item),
                              onDelete: () =>
                                  _confirmDeletePg(context, appState, item),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ],
                        const SizedBox(height: 100),
                      ],
                    ),
                    if (_showScrollTop)
                      Positioned(
                        right: 16,
                        bottom: 92,
                        child: Material(
                          color: ThemeService.primary,
                          shape: const CircleBorder(),
                          elevation: 4,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              _homeScrollCtrl.animateTo(
                                0,
                                duration: const Duration(milliseconds: 380),
                                curve: Curves.easeOutCubic,
                              );
                            },
                            child: const SizedBox(
                              width: 46,
                              height: 46,
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                color: ThemeService.onPrimary,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 1. OWNER FAVOURITES (COUNT & PER-PG RANKING - PRIVACY RULE)
              Responsive.centeredContainer(
                context: context,
                maxWidth: 720,
                child: Builder(
                  builder: (context) {
                    final rankedPgs = [...pgs]
                      ..sort(
                        (a, b) => b.favouriteCount.compareTo(a.favouriteCount),
                      );
                    final topLikes = rankedPgs.isNotEmpty
                        ? rankedPgs.first.favouriteCount
                        : 0;

                    return RefreshIndicator(
                      onRefresh: () async {
                        final uid =
                            FirebaseAuth.instance.currentUser?.uid ??
                            appState.userProfile?.uid;
                        if (uid != null) {
                          await appState.loadOwnerPg(uid);
                        }
                      },
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(pad, 20, pad, 110),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(
                                      alpha: 0.12,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 30,
                                    color: Colors.redAccent.shade200,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$totalFavourites Total Likes',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: cs.primary,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        rankedPgs.isEmpty
                                            ? 'No PGs listed yet.'
                                            : topLikes > 0
                                            ? 'Top PG: ${rankedPgs.first.name} ($topLikes)'
                                            : 'No likes yet — real likes from users will appear here.',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'User details stay private — only like counts are shown.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (totalFavourites > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: OutlinedButton.icon(
                              onPressed: _isResettingLikes
                                  ? null
                                  : () async {
                                      setState(() => _isResettingLikes = true);
                                      try {
                                        await appState.resetAllOwnerLikes();
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'All like counts reset to 0',
                                              ),
                                            ),
                                          );
                                        }
                                      } finally {
                                        if (mounted) {
                                          setState(
                                            () => _isResettingLikes = false,
                                          );
                                        }
                                      }
                                    },
                              icon: _isResettingLikes
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.cleaning_services_rounded),
                              label: Text(
                                _isResettingLikes
                                    ? 'Resetting...'
                                    : 'Reset All Likes to 0',
                              ),
                            ),
                          ),
                        if (rankedPgs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.favorite_border_rounded,
                                    size: 80,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Add a PG to start tracking likes.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              'Most Liked PGs',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          for (var i = 0; i < rankedPgs.length; i++) ...[
                            Builder(
                              builder: (context) {
                                final item = rankedPgs[i];
                                final ratio = topLikes > 0
                                    ? item.favouriteCount / topLikes
                                    : 0.0;
                                final isTop = i == 0 && item.favouriteCount > 0;
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 30,
                                              height: 30,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: isTop
                                                    ? ThemeService.primary
                                                    : cs.surfaceContainerHighest,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '#${i + 1}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: isTop
                                                      ? ThemeService.onPrimary
                                                      : null,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: SizedBox(
                                                width: 48,
                                                height: 48,
                                                child: item.photos.isNotEmpty
                                                    ? PgPhotoView(
                                                        source:
                                                            item.photos.first,
                                                        fit: BoxFit.cover,
                                                      )
                                                    : Container(
                                                        color: cs
                                                            .surfaceContainerHighest,
                                                        child: const Icon(
                                                          Icons
                                                              .home_work_rounded,
                                                        ),
                                                      ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          item.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize: 14.5,
                                                              ),
                                                        ),
                                                      ),
                                                      if (isTop)
                                                        Container(
                                                          margin:
                                                              const EdgeInsets.only(
                                                                left: 6,
                                                              ),
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 8,
                                                                vertical: 2,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: ThemeService
                                                                .primary,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  999,
                                                                ),
                                                          ),
                                                          child: const Text(
                                                            'Top',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: ThemeService
                                                                  .onPrimary,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${item.city} • ${item.rentRangeLabel}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          Colors.grey.shade600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.favorite_rounded,
                                                  size: 18,
                                                  color: item.favouriteCount > 0
                                                      ? Colors
                                                            .redAccent
                                                            .shade200
                                                      : Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${item.favouriteCount}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: ratio,
                                            minHeight: 5,
                                            color: isTop
                                                ? Colors.redAccent.shade200
                                                : cs.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ],
                    ),
                    );
                  },
                ),
              ),

              // 2. PROFILE
              const ProfileTab(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          setState(() => _currentIndex = idx);
          AnalyticsService.instance.logButtonTap(
            'owner_tab_selected',
            parameters: {'tab': titles[idx]},
          );
        },
        items: AppBottomNavBar.ownerItems,
      ),
    );
  }

  void _goToProfile(BuildContext context) {
    setState(() => _currentIndex = 2);
  }
}

class _OwnerHeaderCircleButton extends StatelessWidget {
  const _OwnerHeaderCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.05),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20)),
      ),
    );
  }
}
