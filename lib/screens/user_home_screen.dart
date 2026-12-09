import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:paynguest/screens/user/pg_map_screen.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../core/responsive.dart';
import '../models/pg_model.dart';
import '../providers/app_state_provider.dart';
import '../services/analytics_service.dart';
import '../services/app_router.dart';
import '../services/theme_service.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/aurora_background.dart';
import '../widgets/main_cards.dart';
import '../widgets/pg_card.dart';
import '../widgets/profile_tab.dart';
import '../widgets/typing_quote_text.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  static const PgModel _skeletonPg = PgModel(
    id: 'skeleton',
    ownerId: 'skeleton',
    name: 'Loading Paying Guest',
    contact: '9876543210',
    address: 'Loading address...',
    city: 'City',
    latitude: 10.6589,
    longitude: 77.0087,
    rentMin: 7500,
    rentMax: 10000,
    gender: 'Unisex',
    sharingTypes: [2, 3],
    isAc: true,
    hasFood: true,
    features: ['WiFi', 'Parking'],
    photos: [],
  );

  int _currentIndex = 0;
  double _mainBarProgress = 1.0;
  Timer? _navRestoreTimer;
  Timer? _skeletonTimer;
  bool _showInitialSkeleton = true;
  final GlobalKey<PgMapScreenState> _mapKey = GlobalKey<PgMapScreenState>();
  int _homeModeIndex = 0; // 0 = Nearby, 1 = All
  bool _moreFiltersExpanded = false; // 3-dot button toggle
  int _moreFilterIndex = 0; // 0=All, 1=AC, 2=Non-AC, 3=With Food, 4=No Food
  String _searchQuery = '';
  String _genderFilter = 'All';
  bool? _acFilter;
  bool? _foodFilter;
  int? _sharingFilter;
  RangeValues _rentRange = const RangeValues(3000, 20000);

  void _goToTab(int idx) {
    setState(() => _currentIndex = idx);
  }

  @override
  void initState() {
    super.initState();
    _skeletonTimer = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(() => _showInitialSkeleton = false);
    });
  }

  @override
  void dispose() {
    _skeletonTimer?.cancel();
    _navRestoreTimer?.cancel();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification &&
        notification.scrollDelta != null) {
      final delta = notification.scrollDelta!;
      if (delta.abs() > 0.5) {
        final next = (_mainBarProgress - (delta / 140.0)).clamp(0.0, 1.0);
        if ((next - _mainBarProgress).abs() > 0.01) {
          setState(() => _mainBarProgress = next);
        }
        _navRestoreTimer?.cancel();
        _navRestoreTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) setState(() => _mainBarProgress = 1.0);
        });
      }
    }
    return false;
  }

  Future<void> _showAdvancedFilters(BuildContext context) async {
    int? tempSharing = _sharingFilter;
    RangeValues tempRent = _rentRange;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'More Filters',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              const Text(
                'Sharing Type',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Any'),
                    selected: tempSharing == null,
                    onSelected: (_) => setModalState(() => tempSharing = null),
                  ),
                  for (final s in [1, 2, 3, 4])
                    ChoiceChip(
                      label: Text('$s Sharing'),
                      selected: tempSharing == s,
                      onSelected: (_) => setModalState(() => tempSharing = s),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Rent Range: ₹${tempRent.start.round()} – ₹${tempRent.end.round()}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              RangeSlider(
                values: tempRent,
                min: 3000,
                max: 20000,
                divisions: 17,
                labels: RangeLabels(
                  '₹${tempRent.start.round()}',
                  '₹${tempRent.end.round()}',
                ),
                onChanged: (v) => setModalState(() => tempRent = v),
              ),
              const SizedBox(height: 12),
              AppPrimaryButton(
                label: 'Apply Filters',
                onPressed: () {
                  setState(() {
                    _sharingFilter = tempSharing;
                    _rentRange = tempRent;
                  });
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChangeLocationDialog(BuildContext context) async {
    final controller = TextEditingController();
    final appState = context.read<AppStateProvider>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Location'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Enter area or city (e.g., Velachery, Chennai)',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await appState.searchLocation(controller.text);
              if (ctx.mounted) Navigator.pop(ctx);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not find that location. Try another.'),
                  ),
                );
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  void _showCompareSheet(BuildContext context, List<PgModel> pgs) {
    AnalyticsService.instance.logButtonTap(
      'open_compare_page',
      parameters: {'count': pgs.length},
    );
    context.push(AppRoutes.comparePgs, extra: pgs);
  }

  void _unusedLegacyCompareSheet(BuildContext context, List<PgModel> pgs) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Compare PGs (${pgs.length})',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    const DataColumn(label: Text('Feature')),
                    ...pgs.map(
                      (p) => DataColumn(
                        label: Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                  rows: [
                    DataRow(
                      cells: [
                        const DataCell(Text('Rent')),
                        ...pgs.map((p) => DataCell(Text(p.rentRangeLabel))),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Sharing type')),
                        ...pgs.map(
                          (p) => DataCell(
                            Text(
                              p.sharingTypes.isEmpty
                                  ? 'N/A'
                                  : p.sharingTypes
                                        .map((s) => '$s Sharing')
                                        .join(', '),
                            ),
                          ),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('AC / Non-AC')),
                        ...pgs.map(
                          (p) => DataCell(Text(p.isAc ? 'AC' : 'Non-AC')),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Food / No food')),
                        ...pgs.map(
                          (p) => DataCell(Text(p.hasFood ? 'Food' : 'No Food')),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Features')),
                        ...pgs.map(
                          (p) => DataCell(
                            Text(
                              p.features.isEmpty
                                  ? 'None'
                                  : p.features.join(', '),
                            ),
                          ),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Location')),
                        ...pgs.map(
                          (p) => DataCell(
                            Text(p.address.isNotEmpty ? p.address : p.city),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final name = appState.userProfile?.name ?? 'User';
    final pad = Responsive.horizontalPadding(context);
    final cs = Theme.of(context).colorScheme;

    final titles = [
      'PaynGuest - Home',
      'All PGs',
      'Nearby PGs Map',
      'Favourites',
    ];

    return Scaffold(
      extendBody: true,
      body: AuroraBackground(
        child: SafeArea(
          bottom: false,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.03),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey('user_tab_$_currentIndex'),
                child: IndexedStack(
                  index: _currentIndex,
                  children: [
                    // 0. HOME TAB
                    Responsive.centeredContainer(
                      context: context,
                      maxWidth: 720,
                      child: RefreshIndicator(
                        onRefresh: () => appState.loadPgsPage(refresh: true),
                        child: ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pad,
                            vertical: 16,
                          ),
                          children: [
                            // Top bar: Menu | Center Location Dropdown | Notification Bell
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _HeaderCircleButton(
                                      icon: Icons.person_outline_rounded,
                                      onTap: () {
                                        AnalyticsService.instance.logButtonTap(
                                          'user_home_open_profile',
                                        );
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => Scaffold(
                                              appBar: AppBar(),
                                              body: const SafeArea(
                                                child: ProfileTab(),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    _HeaderCircleButton(
                                      icon: Icons.manage_accounts_outlined,
                                      onTap: () {
                                        AnalyticsService.instance.logButtonTap(
                                          'user_home_open_all_setup',
                                        );
                                        context.push(AppRoutes.allSetup);
                                      },
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () =>
                                      _showChangeLocationDialog(context),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          appState.isLoadingLocation
                                              ? 'Locating...'
                                              : appState.currentLocationName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _HeaderCircleButton(
                                  icon: Icons.notifications_none_rounded,
                                  onTap: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('No new notifications'),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // 2-line Greeting with typing -> backspace -> daily quote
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
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: ThemeService.primary,
                                                borderRadius:
                                                    BorderRadius.circular(10),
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
                                      quoteText:
                                          appState.dailyMotivationalQuote,
                                      style: playfairStyle,
                                      quoteStyle: playfairStyle,
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 24),

                            Text(
                              _homeModeIndex == 0
                                  ? 'Near me'
                                  : 'All PaynGuests',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),

                            if (appState.isLoadingPgs &&
                                appState.pgList.isEmpty)
                              Skeletonizer(
                                enabled: true,
                                child: Column(
                                  children: List.generate(
                                    2,
                                    (_) => MainCard(
                                      pg: _skeletonPg,
                                      isCompact: appState.cardColumns == 2,
                                    ),
                                  ),
                                ),
                              )
                            else if ((_homeModeIndex == 0
                                    ? appState.nearbyPgs
                                    : appState.pgList)
                                .isEmpty)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.location_off_outlined,
                                        size: 44,
                                        color: Colors.grey.shade500,
                                      ),
                                      const SizedBox(height: 10),
                                      const Text(
                                        'No Paying Guest hostels available in this location.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: () =>
                                            _showChangeLocationDialog(context),
                                        child: const Text(
                                          'Try Another Location',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Builder(
                                builder: (context) {
                                  final showSkeleton =
                                      _showInitialSkeleton ||
                                      (appState.isLoadingPgs &&
                                          appState.pgList.isEmpty);
                                  final items = showSkeleton
                                      ? List.filled(3, _skeletonPg)
                                      : (_homeModeIndex == 0
                                            ? appState.nearbyPgs
                                            : appState.pgList);
                                  if (appState.cardColumns == 1) {
                                    return Skeletonizer(
                                      enabled: showSkeleton,
                                      child: Column(
                                        children: items
                                            .map(
                                              (pg) => MainCard(
                                                pg: pg,
                                                isCompact: false,
                                                heroTag: showSkeleton
                                                    ? null
                                                    : 'home_${pg.id}',
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    );
                                  }
                                  return Skeletonizer(
                                    enabled: showSkeleton,
                                    child: GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: items.length,
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                            crossAxisSpacing: 12,
                                            mainAxisSpacing: 12,
                                            mainAxisExtent: 295,
                                          ),
                                      itemBuilder: (_, i) => MainCard(
                                        pg: items[i],
                                        isCompact: true,
                                        heroTag: showSkeleton
                                            ? null
                                            : 'home_${items[i].id}',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            const SizedBox(height: 120),
                          ],
                        ),
                      ),
                    ),

                    // 1. ALL PG TAB
                    Responsive.centeredContainer(
                      context: context,
                      maxWidth: 720,
                      child: Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(pad, 14, pad, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'All PaynGuests',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  decoration: InputDecoration(
                                    hintText:
                                        'Search Paying Guest by name or area...',
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: 'Sharing & Rent Filters',
                                      icon: const Icon(Icons.tune_rounded),
                                      onPressed: () =>
                                          _showAdvancedFilters(context),
                                    ),
                                  ),
                                  onChanged: (val) {
                                    setState(() => _searchQuery = val.trim());
                                    AnalyticsService.instance.logEvent(
                                      'pg_search',
                                      parameters: {'query': val.trim()},
                                    );
                                  },
                                ),
                                const SizedBox(height: 10),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (final g in [
                                        'All',
                                        'Boys',
                                        'Girls',
                                        'Unisex',
                                      ])
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          child: ChoiceChip(
                                            label: Text(g),
                                            selected: _genderFilter == g,
                                            onSelected: (_) => setState(
                                              () => _genderFilter = g,
                                            ),
                                          ),
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: FilterChip(
                                          label: const Text('AC'),
                                          selected: _acFilter == true,
                                          onSelected: (v) => setState(
                                            () => _acFilter = v ? true : null,
                                          ),
                                        ),
                                      ),
                                      FilterChip(
                                        label: const Text('With Food'),
                                        selected: _foodFilter == true,
                                        onSelected: (v) => setState(
                                          () => _foodFilter = v ? true : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final filtered = appState.pgList.where((pg) {
                                  if (_searchQuery.isNotEmpty) {
                                    final q = _searchQuery.toLowerCase();
                                    if (!pg.name.toLowerCase().contains(q) &&
                                        !pg.address.toLowerCase().contains(q)) {
                                      return false;
                                    }
                                  }
                                  if (_genderFilter != 'All' &&
                                      pg.gender != _genderFilter) {
                                    return false;
                                  }
                                  if (_acFilter != null &&
                                      pg.isAc != _acFilter) {
                                    return false;
                                  }
                                  if (_foodFilter != null &&
                                      pg.hasFood != _foodFilter) {
                                    return false;
                                  }
                                  if (_sharingFilter != null &&
                                      !pg.sharingTypes.contains(
                                        _sharingFilter,
                                      )) {
                                    return false;
                                  }
                                  if (pg.rentMax < _rentRange.start ||
                                      pg.rentMin > _rentRange.end) {
                                    return false;
                                  }
                                  return true;
                                }).toList();

                                if (appState.isLoadingPgs && filtered.isEmpty) {
                                  return Skeletonizer(
                                    enabled: true,
                                    child: ListView.builder(
                                      padding: EdgeInsets.fromLTRB(
                                        pad,
                                        8,
                                        pad,
                                        120,
                                      ),
                                      itemCount: 3,
                                      itemBuilder: (_, _) => MainCard(
                                        pg: _skeletonPg,
                                        isCompact: appState.cardColumns == 2,
                                      ),
                                    ),
                                  );
                                }

                                if (filtered.isEmpty) {
                                  return const Center(
                                    child: Text('No PGs match your filters.'),
                                  );
                                }

                                if (appState.cardColumns == 1) {
                                  return ListView.builder(
                                    padding: EdgeInsets.fromLTRB(
                                      pad,
                                      8,
                                      pad,
                                      120,
                                    ),
                                    itemCount: filtered.length,
                                    itemBuilder: (ctx, i) => MainCard(
                                      pg: filtered[i],
                                      isCompact: false,
                                      heroTag: 'all_${filtered[i].id}',
                                    ),
                                  );
                                }

                                return GridView.builder(
                                  padding: EdgeInsets.fromLTRB(
                                    pad,
                                    8,
                                    pad,
                                    120,
                                  ),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                        mainAxisExtent: 295,
                                      ),
                                  itemCount: filtered.length,
                                  itemBuilder: (ctx, i) => MainCard(
                                    pg: filtered[i],
                                    isCompact: true,
                                    heroTag: 'all_${filtered[i].id}',
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2. MAP TAB (CENTER)
                    PgMapScreen(key: _mapKey, showAppBar: false),

                    // 3. FAVOURITES TAB
                    Responsive.centeredContainer(
                      context: context,
                      maxWidth: 720,
                      child: Builder(
                        builder: (context) {
                          final allFavs = appState.favouritePgs;
                          final favs =
                              _homeModeIndex == 0 &&
                                  appState.currentLat != null &&
                                  appState.currentLng != null
                              ? allFavs
                                    .where(
                                      (pg) =>
                                          pg.distanceKmFrom(
                                            appState.currentLat!,
                                            appState.currentLng!,
                                          ) <=
                                          15.0,
                                    )
                                    .toList()
                              : allFavs;
                          final compared = appState.pgList
                              .where(
                                (p) => appState.comparePgIds.contains(p.id),
                              )
                              .toList();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.fromLTRB(pad, 14, pad, 4),
                                child: Text(
                                  'Favourites',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                              if (compared.length >= 2)
                                Padding(
                                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 4),
                                  child: AppPrimaryButton(
                                    label:
                                        'Compare Selected (${compared.length})',
                                    icon: Icons.compare_arrows_rounded,
                                    onPressed: () =>
                                        _showCompareSheet(context, compared),
                                  ),
                                ),
                              Expanded(
                                child: favs.isEmpty
                                    ? const Center(
                                        child: Text(
                                          'No favourite PGs yet.\nTap the heart icon on any PG to save it.',
                                          textAlign: TextAlign.center,
                                        ),
                                      )
                                    : (appState.cardColumns == 1
                                          ? ListView.builder(
                                              padding: EdgeInsets.fromLTRB(
                                                pad,
                                                12,
                                                pad,
                                                120,
                                              ),
                                              itemCount: favs.length,
                                              itemBuilder: (_, i) => MainCard(
                                                pg: favs[i],
                                                isCompact: false,
                                                heroTag: 'fav_${favs[i].id}',
                                              ),
                                            )
                                          : GridView.builder(
                                              padding: EdgeInsets.fromLTRB(
                                                pad,
                                                12,
                                                pad,
                                                120,
                                              ),
                                              gridDelegate:
                                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                                    crossAxisCount: 2,
                                                    crossAxisSpacing: 12,
                                                    mainAxisSpacing: 12,
                                                    mainAxisExtent: 295,
                                                  ),
                                              itemCount: favs.length,
                                              itemBuilder: (_, i) => MainCard(
                                                pg: favs[i],
                                                isCompact: true,
                                                heroTag: 'fav_${favs[i].id}',
                                              ),
                                            )),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        selectedIndex: _currentIndex,
        mainBarProgress: _mainBarProgress,
        onDestinationSelected: (idx) {
          _goToTab(idx);
          AnalyticsService.instance.logButtonTap(
            'user_tab_selected',
            parameters: {'tab': titles[idx]},
          );
        },
        items: AppBottomNavBar.userItems,
        showTopRow: true,
        leftIcon: _currentIndex == 2
            ? HugeIcons.strokeRoundedLocation01
            : HugeIcons.strokeRoundedCompass,
        onLeftTap: () {
          if (_currentIndex == 2) {
            _mapKey.currentState?.recenter();
            AnalyticsService.instance.logButtonTap('floating_map_recenter');
          } else {
            AnalyticsService.instance.logButtonTap('floating_map_shortcut');
            _goToTab(2);
          }
        },
        centerOptions: _moreFiltersExpanded
            ? const ['All', 'AC', 'Non-AC', 'With Food', 'No Food']
            : ((_currentIndex == 0 || _currentIndex == 3)
                  ? const ['Nearby', 'All']
                  : const ['All', 'Boys', 'Girls', 'Unisex']),
        selectedCenterIndex: _moreFiltersExpanded
            ? _moreFilterIndex
            : ((_currentIndex == 0 || _currentIndex == 3)
                  ? _homeModeIndex
                  : ['All', 'Boys', 'Girls', 'Unisex'].indexOf(_genderFilter)),
        onCenterSelected: (idx) {
          if (_moreFiltersExpanded) {
            setState(() {
              _moreFilterIndex = idx;
              _acFilter = idx == 1 ? true : (idx == 2 ? false : null);
              _foodFilter = idx == 3 ? true : (idx == 4 ? false : null);
            });
          } else if (_currentIndex == 0 || _currentIndex == 3) {
            setState(() => _homeModeIndex = idx);
          } else {
            const genders = ['All', 'Boys', 'Girls', 'Unisex'];
            setState(() => _genderFilter = genders[idx]);
          }
          AnalyticsService.instance.logButtonTap('floating_pill_selected');
        },
        moreExpanded: _moreFiltersExpanded,
        onMoreTap: () {
          setState(() => _moreFiltersExpanded = !_moreFiltersExpanded);
          AnalyticsService.instance.logButtonTap(
            'floating_more_filters_toggle',
            parameters: {'expanded': _moreFiltersExpanded.toString()},
          );
        },
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({required this.icon, required this.onTap});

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
