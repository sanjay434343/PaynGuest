import 'dart:async';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/responsive.dart';
import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/app_router.dart';
import '../../services/theme_service.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/main_cards.dart';
import '../../widgets/pg_card.dart';
import '../../widgets/profile_tab.dart';
import '../../widgets/typing_quote_text.dart';
import 'ai_chat_screen.dart';
import 'pg_map_screen.dart';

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
  final ScrollController _homeScrollCtrl = ScrollController();
  bool _showScrollTop = false;
  int _homeModeIndex = 0; // 0 = Nearby, 1 = All
  bool _moreFiltersExpanded = false; // 3-dot button toggle
  int _moreFilterIndex = 0; // 0=All, 1=AC, 2=Non-AC, 3=With Food, 4=No Food
  String _searchQuery = '';
  String _genderFilter = 'All';
  bool? _acFilter;
  bool? _foodFilter;
  bool _nearbyFilter = false;
  int? _sharingFilter;
  RangeValues _rentRange = const RangeValues(3000, 20000);

  bool _matchesSearchQuery(PgModel pg, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    final tokens = q
        .split(RegExp(r'\s+'))
        .where((t) =>
            t.isNotEmpty &&
            t != 'under' &&
            t != 'below' &&
            t != 'max' &&
            t != 'rs' &&
            t != 'inr' &&
            t != 'pg' &&
            t != 'in' &&
            t != 'with' &&
            t != 'near' &&
            t != 'nearby')
        .toList();

    if (tokens.isEmpty) return true;

    final searchableText = [
      pg.name,
      pg.address,
      pg.city,
      pg.gender,
      pg.contact,
      pg.rentMin.toString(),
      pg.rentMax.toString(),
      pg.isAc ? 'ac' : 'non-ac nonac',
      pg.hasFood ? 'food meal meals' : 'nofood',
      ...pg.features,
      ...pg.sharingTypes.map((s) => '$s ${s}sharing sharing'),
    ].join(' ').toLowerCase();

    for (final token in tokens) {
      if (token == 'ac') {
        if (!pg.isAc) return false;
        continue;
      }
      if (token == 'non-ac' || token == 'nonac') {
        if (pg.isAc) return false;
        continue;
      }
      final numVal = int.tryParse(token);
      if (numVal != null) {
        if (numVal >= 500) {
          final inBudget = pg.rentMin <= numVal;
          final exactText = pg.rentMin.toString().contains(token) ||
              pg.rentMax.toString().contains(token);
          if (!inBudget && !exactText) return false;
          continue;
        } else if (numVal >= 1 && numVal <= 6) {
          if (!pg.sharingTypes.contains(numVal)) return false;
          continue;
        }
      }
      if (!searchableText.contains(token)) {
        return false;
      }
    }
    return true;
  }

  void _goToTab(int idx) {
    setState(() => _currentIndex = idx);
  }

  @override
  void initState() {
    super.initState();
    _homeScrollCtrl.addListener(_onHomeScroll);
    _skeletonTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showInitialSkeleton = false);
    });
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
                style: Theme.of(ctx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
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
    MapLibreMapController? mapCtrl;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Choose Location',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    await appState.detectCurrentLocation();
                    if (mapCtrl != null &&
                        appState.currentLat != null &&
                        appState.currentLng != null) {
                      await mapCtrl!.animateCamera(
                        CameraUpdate.newLatLngZoom(
                          LatLng(appState.currentLat!, appState.currentLng!),
                          14.0,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Use GPS'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (val) async {
                final ok = await appState.searchLocation(val);
                if (ok &&
                    mapCtrl != null &&
                    appState.currentLat != null &&
                    appState.currentLng != null) {
                  await mapCtrl!.animateCamera(
                    CameraUpdate.newLatLngZoom(
                      LatLng(appState.currentLat!, appState.currentLng!),
                      14.0,
                    ),
                  );
                } else if (!ok && ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Could not find that location.'),
                    ),
                  );
                }
              },
              decoration: InputDecoration(
                hintText: 'Search area or city (e.g., Velachery, Chennai)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: () async {
                    final ok = await appState.searchLocation(controller.text);
                    if (ok &&
                        mapCtrl != null &&
                        appState.currentLat != null &&
                        appState.currentLng != null) {
                      await mapCtrl!.animateCamera(
                        CameraUpdate.newLatLngZoom(
                          LatLng(appState.currentLat!, appState.currentLng!),
                          14.0,
                        ),
                      );
                    }
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 240,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    MapLibreMap(
                      styleString:
                          'https://tiles.openfreemap.org/styles/liberty',
                      initialCameraPosition: CameraPosition(
                        target: LatLng(
                          appState.currentLat ?? 13.0827,
                          appState.currentLng ?? 80.2707,
                        ),
                        zoom: 13.5,
                      ),
                      onMapCreated: (c) => mapCtrl = c,
                    ),
                    const IgnorePointer(
                      child: Icon(
                        Icons.location_on_rounded,
                        size: 36,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: FilledButton.styleFrom(
                backgroundColor: ThemeService.primary,
                foregroundColor: ThemeService.onPrimary,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text(
                'Confirm Location',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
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
                          (p) => DataCell(
                            Text(p.hasFood ? 'Food' : 'No Food'),
                          ),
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
      floatingActionButton: (_currentIndex == 0 && _showScrollTop)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 74),
              child: FloatingActionButton.small(
                onPressed: () {
                  _homeScrollCtrl.animateTo(
                    0,
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                  );
                },
                backgroundColor: ThemeService.primary,
                foregroundColor: ThemeService.onPrimary,
                shape: const CircleBorder(),
                child: const Icon(Icons.arrow_upward_rounded),
              ),
            )
          : null,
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
                        controller: _homeScrollCtrl,
                        padding: EdgeInsets.symmetric(
                          horizontal: pad,
                          vertical: 16,
                        ),
                        children: [
                          // Top bar: Profile | Center Location Dropdown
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
                                    child: CircleAvatar(
                                      radius: 20,
                                      backgroundColor:
                                          Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white
                                                  .withValues(alpha: 0.08)
                                              : Colors.black
                                                  .withValues(alpha: 0.05),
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
                                child: InkWell(
                                  onTap: () => _showChangeLocationDialog(context),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.white
                                                .withValues(alpha: 0.22)
                                            : Colors.black
                                                .withValues(alpha: 0.16),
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
                                        const SizedBox(width: 3),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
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
                                            padding: const EdgeInsets.symmetric(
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
                                    quoteText: appState.dailyMotivationalQuote,
                                    style: playfairStyle,
                                    quoteStyle: playfairStyle,
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),

                          Text(
                            _homeModeIndex == 0 ? 'Near me' : 'All PaynGuests',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),

                          if (appState.isLoadingPgs && appState.pgList.isEmpty)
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
                                      child: const Text('Try Another Location'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Builder(
                              builder: (context) {
                                final showSkeleton = _showInitialSkeleton ||
                                    (appState.isLoadingPgs &&
                                        appState.pgList.isEmpty);
                                final baseItems = _homeModeIndex == 0
                                    ? appState.nearbyPgs
                                    : appState.pgList;
                                final filteredHome = baseItems.where((pg) {
                                  switch (_moreFilterIndex) {
                                    case 1:
                                      return pg.isAc;
                                    case 2:
                                      return !pg.isAc;
                                    case 3:
                                      return pg.hasFood;
                                    case 4:
                                      return !pg.hasFood;
                                    default:
                                      return true;
                                  }
                                }).toList();
                                final items = showSkeleton
                                    ? List.filled(3, _skeletonPg)
                                    : filteredHome;
                                if (!showSkeleton && items.isEmpty) {
                                  return const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 32),
                                    child: Center(
                                      child: Text(
                                        'No PGs match this filter.',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  );
                                }
                                if (appState.cardColumns == 1) {
                                  return Skeletonizer(
                                    key: ValueKey('home_col_$showSkeleton'),
                                    enabled: showSkeleton,
                                    child: Column(
                                      children: List.generate(items.length, (i) {
                                        final pg = items[i];
                                        final isNearest = !showSkeleton &&
                                            _homeModeIndex == 0 &&
                                            i == 0;
                                        final card = MainCard(
                                          pg: pg,
                                          isCompact: false,
                                          heroTag: showSkeleton
                                              ? null
                                              : 'home_${pg.id}',
                                        );
                                        if (showSkeleton) return card;
                                        return _StaggeredCardReveal(
                                          index: i,
                                          child: isNearest
                                              ? Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        left: 4,
                                                        bottom: 6,
                                                      ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 4,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: ThemeService
                                                              .primary,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            999,
                                                          ),
                                                        ),
                                                        child: const Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              Icons
                                                                  .near_me_rounded,
                                                              size: 13,
                                                              color: ThemeService
                                                                  .onPrimary,
                                                            ),
                                                            SizedBox(width: 4),
                                                            Text(
                                                              'Nearest PG to you',
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color:
                                                                    ThemeService
                                                                        .onPrimary,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    card,
                                                  ],
                                                )
                                              : card,
                                        );
                                      }),
                                    ),
                                  );
                                }
                                return Skeletonizer(
                                  key: ValueKey('home_grid_$showSkeleton'),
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
                                    itemBuilder: (_, i) {
                                      final card = MainCard(
                                        pg: items[i],
                                        isCompact: true,
                                        heroTag: showSkeleton
                                            ? null
                                            : 'home_${items[i].id}',
                                      );
                                      if (showSkeleton) return card;
                                      return _StaggeredCardReveal(
                                        index: i,
                                        child: card,
                                      );
                                    },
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
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(pad, 110, pad, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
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
                                          onSelected: (_) =>
                                              setState(() => _genderFilter = g),
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: FilterChip(
                                        label: const Text('Nearby'),
                                        selected: _nearbyFilter,
                                        onSelected: (v) async {
                                          setState(() => _nearbyFilter = v);
                                          if (v &&
                                              (appState.currentLat == null ||
                                                  appState.currentLng == null)) {
                                            await appState.detectCurrentLocation();
                                          }
                                        },
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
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
                                if (!_matchesSearchQuery(pg, _searchQuery)) {
                                  return false;
                                }
                                if (_genderFilter != 'All' &&
                                    pg.gender != _genderFilter) {
                                  return false;
                                }
                                if (_acFilter != null && pg.isAc != _acFilter) {
                                  return false;
                                }
                                if (_foodFilter != null &&
                                    pg.hasFood != _foodFilter) {
                                  return false;
                                }
                                if (_sharingFilter != null &&
                                    !pg.sharingTypes.contains(_sharingFilter)) {
                                  return false;
                                }
                                if (pg.rentMax < _rentRange.start ||
                                    pg.rentMin > _rentRange.end) {
                                  return false;
                                }
                                return true;
                              }).toList();

                              final qLower = _searchQuery.toLowerCase();
                              final sortByDistance = _nearbyFilter ||
                                  qLower.contains('near') ||
                                  qLower.contains('nearby');
                              if (sortByDistance &&
                                  appState.currentLat != null &&
                                  appState.currentLng != null) {
                                final lat = appState.currentLat!;
                                final lng = appState.currentLng!;
                                filtered.sort(
                                  (a, b) => a
                                      .distanceKmFrom(lat, lng)
                                      .compareTo(b.distanceKmFrom(lat, lng)),
                                );
                              }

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
                                return Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.search_off_rounded,
                                        size: 80,
                                        color: Colors.grey.shade400,
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'No PGs match your filters.',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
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
                                padding: EdgeInsets.fromLTRB(pad, 8, pad, 120),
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
                        Positioned(
                          top: 10,
                          left: pad,
                          right: pad,
                          child: Text(
                            'PaynGuest',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Positioned(
                          top: 48,
                          left: pad,
                          right: pad,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(
                                sigmaX: 14,
                                sigmaY: 14,
                              ),
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFF1E293B)
                                          .withValues(alpha: 0.85)
                                      : Colors.white.withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : Colors.black.withValues(alpha: 0.08),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText:
                                        'Search name, city, price, AC, WiFi...',
                                    hintStyle: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 13.5,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: 'Sharing & Rent Filters',
                                      icon: const Icon(
                                        Icons.tune_rounded,
                                        size: 20,
                                      ),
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
                              ),
                            ),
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
                            .where((p) => appState.comparePgIds.contains(p.id))
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(pad, 14, pad, 4),
                              child: Text(
                                'Favourites',
                                style: Theme.of(context).textTheme.headlineSmall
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
                                  ? Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.favorite_border_rounded,
                                              size: 84,
                                              color: Colors.grey.shade400,
                                            ),
                                            const SizedBox(height: 14),
                                            const Text(
                                              'No favourite PGs yet.\nTap the heart icon on any PG to save it.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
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
        centerAiPageBuilder: (_) => const AiChatScreen(),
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

class _StaggeredCardReveal extends StatelessWidget {
  const _StaggeredCardReveal({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delayMs = (index * 55).clamp(0, 330);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 18),
            child: child,
          ),
        );
      },
      child: child,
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
