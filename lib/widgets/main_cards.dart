import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/pg_model.dart';
import '../providers/app_state_provider.dart';
import '../screens/user/pg_details_screen.dart';
import '../services/analytics_service.dart';
import '../services/app_router.dart';
import 'pg_photo_view.dart';

class MainCard extends StatelessWidget {
  const MainCard({
    super.key,
    required this.pg,
    this.isCompact = false,
    this.heroTag,
    this.showCompare = true,
    this.onEdit,
    this.onDelete,
  });

  final PgModel pg;
  final bool isCompact;
  final String? heroTag;
  final bool showCompare;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  void _openDetails(BuildContext context) {
    HapticFeedback.selectionClick();
    AnalyticsService.instance.logButtonTap(
      'open_pg_details',
      parameters: {'pg_id': pg.id, 'pg_name': pg.name},
    );
    context.push(AppRoutes.pgDetails, extra: {'pg': pg, 'heroTag': heroTag});
  }

  static void openComparePickerSheet(
    BuildContext context,
    AppStateProvider appState,
    PgModel pg,
  ) {
    final selectedIds = <String>{pg.id};
    int sheetTab = 0; // 0 = All, 1 = Near, 2 = Liked
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final canCompare = selectedIds.length >= 2;
          final favIds = appState.userProfile?.favouritePgIds ?? const [];
          final List<PgModel> baseList = sheetTab == 0
              ? appState.pgList
              : (sheetTab == 1
                    ? appState.nearbyPgs
                    : appState.pgList
                          .where((p) => favIds.contains(p.id))
                          .toList());
          final selectedPgs = appState.pgList
              .where((p) => selectedIds.contains(p.id))
              .toList();
          final list = baseList
              .where((p) => !selectedIds.contains(p.id))
              .toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Compare (${selectedIds.length})',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (selectedPgs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 48,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: selectedPgs.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final sel = selectedPgs[i];
                          return Container(
                            padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFDE68A),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: sel.photos.isNotEmpty
                                        ? PgPhotoView(
                                            source: sel.photos.first,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(
                                            color: Colors.black12,
                                            child: const Icon(
                                              Icons.apartment_rounded,
                                              size: 18,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 100,
                                      ),
                                      child: Text(
                                        sel.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '₹${sel.rentMin}/m',
                                      style: const TextStyle(
                                        color: Color(0xFF334155),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => setModalState(
                                    () => selectedIds.remove(sel.id),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final entry in const [
                        (0, 'All'),
                        (1, 'Near'),
                        (2, 'Liked'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.$2),
                            selected: sheetTab == entry.$1,
                            onSelected: (_) =>
                                setModalState(() => sheetTab = entry.$1),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('No PGs in this tab.'))
                        : (appState.cardColumns == 1
                              ? ListView.builder(
                                  controller: scrollCtrl,
                                  itemCount: list.length,
                                  itemBuilder: (_, i) {
                                    final item = list[i];
                                    final isSel = selectedIds.contains(item.id);
                                    return _SelectableCardWrapper(
                                      selected: isSel,
                                      onTap: () {
                                        if (isSel) {
                                          setModalState(
                                            () => selectedIds.remove(item.id),
                                          );
                                        } else if (selectedIds.length >= 5) {
                                          ScaffoldMessenger.of(
                                            ctx,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'You can compare up to 5 PGs at a time.',
                                              ),
                                            ),
                                          );
                                        } else {
                                          setModalState(
                                            () => selectedIds.add(item.id),
                                          );
                                        }
                                      },
                                      child: IgnorePointer(
                                        child: MainCard(
                                          pg: item,
                                          isCompact: false,
                                        ),
                                      ),
                                    );
                                  },
                                )
                              : GridView.builder(
                                  controller: scrollCtrl,
                                  itemCount: list.length,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                        mainAxisExtent: 295,
                                      ),
                                  itemBuilder: (_, i) {
                                    final item = list[i];
                                    final isSel = selectedIds.contains(item.id);
                                    return _SelectableCardWrapper(
                                      selected: isSel,
                                      onTap: () {
                                        if (isSel) {
                                          setModalState(
                                            () => selectedIds.remove(item.id),
                                          );
                                        } else if (selectedIds.length >= 5) {
                                          ScaffoldMessenger.of(
                                            ctx,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'You can compare up to 5 PGs at a time.',
                                              ),
                                            ),
                                          );
                                        } else {
                                          setModalState(
                                            () => selectedIds.add(item.id),
                                          );
                                        }
                                      },
                                      child: IgnorePointer(
                                        child: MainCard(
                                          pg: item,
                                          isCompact: true,
                                        ),
                                      ),
                                    );
                                  },
                                )),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: !canCompare
                          ? null
                          : () {
                              final chosen = appState.pgList
                                  .where((p) => selectedIds.contains(p.id))
                                  .toList();
                              Navigator.pop(ctx);
                              appState.clearCompare();
                              context.push(AppRoutes.comparePgs, extra: chosen);
                            },
                      child: Text(
                        canCompare
                            ? 'Compare ${selectedIds.length} PGs'
                            : 'Select at least 2 PGs',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCompareModal(BuildContext context, List<PgModel> pgs) {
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
                        const DataCell(Text('Gender')),
                        ...pgs.map((p) => DataCell(Text(p.gender))),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Room')),
                        ...pgs.map(
                          (p) => DataCell(Text(p.isAc ? 'AC' : 'Non-AC')),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Food')),
                        ...pgs.map(
                          (p) => DataCell(
                            Text(p.hasFood ? 'With Food' : 'No Food'),
                          ),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Sharing')),
                        ...pgs.map(
                          (p) => DataCell(Text(p.sharingTypes.join(', '))),
                        ),
                      ],
                    ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Location')),
                        ...pgs.map((p) => DataCell(Text(p.address))),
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
    final isFav = appState.userProfile?.favouritePgIds.contains(pg.id) ?? false;
    final isCompared = appState.comparePgIds.contains(pg.id);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final cardSurface = isDark ? const Color(0xFF1E293B) : Colors.white;

    return TweenAnimationBuilder<double>(
      key: ValueKey('card_anim_${pg.id}_$isCompact'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1.0 - value) * 18.0),
            child: Transform.scale(scale: 0.96 + (value * 0.04), child: child),
          ),
        );
      },
      child: Container(
        margin: isCompact ? EdgeInsets.zero : const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: cardSurface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: OpenContainer(
          key: pg.id == 'skeleton'
              ? null
              : ValueKey('open_${heroTag ?? pg.id}_$isCompact'),
          transitionDuration: const Duration(milliseconds: 420),
          transitionType: ContainerTransitionType.fadeThrough,
          closedElevation: 0,
          openElevation: 0,
          closedColor: Colors.transparent,
          openColor: Theme.of(context).scaffoldBackgroundColor,
          closedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          openBuilder: (context, _) =>
              PgDetailsScreen(pg: pg, heroTag: heroTag),
          closedBuilder: (context, openContainer) => Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () {
                HapticFeedback.selectionClick();
                AnalyticsService.instance.logButtonTap(
                  'open_pg_details',
                  parameters: {'pg_id': pg.id, 'pg_name': pg.name},
                );
                openContainer();
              },
              child: Padding(
                padding: EdgeInsets.all(isCompact ? 10 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Header: Home Icon + Name & Address + Compare + Heart
                    Row(
                      children: [
                        Container(
                          width: isCompact ? 30 : 38,
                          height: isCompact ? 30 : 38,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.05),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.home_rounded,
                            size: isCompact ? 16 : 20,
                          ),
                        ),
                        SizedBox(width: isCompact ? 8 : 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pg.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isCompact ? 13 : 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                pg.city.isNotEmpty ? pg.city : pg.address,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isCompact ? 10.5 : 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onEdit != null) ...[
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Edit PG',
                            icon: Icon(
                              Icons.edit_rounded,
                              size: isCompact ? 18 : 20,
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              onEdit!();
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (onDelete != null) ...[
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Delete PG',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: isCompact ? 18 : 20,
                              color: Colors.redAccent,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              onDelete!();
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (showCompare) ...[
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Compare',
                            icon: Icon(
                              Icons.compare_arrows_rounded,
                              size: isCompact ? 18 : 21,
                              color: Colors.grey.shade500,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              MainCard.openComparePickerSheet(
                                context,
                                appState,
                                pg,
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: isCompact ? 19 : 22,
                            color: isFav
                                ? Colors.redAccent
                                : Colors.grey.shade500,
                          ),
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            appState.toggleFavourite(pg.id);
                          },
                        ),
                      ],
                    ),
                    SizedBox(height: isCompact ? 8 : 12),

                    // Feature Chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _SpecPill(label: '₹${pg.rentMin}/m', isDark: isDark),
                        _SpecPill(
                          label: '${pg.sharingTypes.join("/")} Share',
                          isDark: isDark,
                        ),
                        _SpecPill(
                          label: pg.isAc ? 'AC' : 'Non-AC',
                          isDark: isDark,
                        ),
                        if (!isCompact)
                          _SpecPill(
                            label: pg.hasFood ? 'Food' : 'No Food',
                            isDark: isDark,
                          ),
                      ],
                    ),
                    SizedBox(height: isCompact ? 10 : 12),

                    // Bottom Rounded Image + Warm Amber "Details >" Pill
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: isCompact ? 1.25 : 1.35,
                            child: heroTag != null
                                ? Hero(
                                    tag: heroTag!,
                                    createRectTween: (begin, end) =>
                                        MaterialRectCenterArcTween(
                                          begin: begin,
                                          end: end,
                                        ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: pg.photos.isNotEmpty
                                          ? PgPhotoView(
                                              source: pg.photos.first,
                                              fit: BoxFit.cover,
                                              placeholder: _ImageFallback(
                                                cs: cs,
                                              ),
                                              errorWidget: _ImageFallback(
                                                cs: cs,
                                              ),
                                            )
                                          : _ImageFallback(cs: cs),
                                    ),
                                  )
                                : (pg.photos.isNotEmpty
                                      ? PgPhotoView(
                                          source: pg.photos.first,
                                          fit: BoxFit.cover,
                                          placeholder: _ImageFallback(cs: cs),
                                          errorWidget: _ImageFallback(cs: cs),
                                        )
                                      : _ImageFallback(cs: cs)),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isCompact ? 10 : 14,
                                vertical: isCompact ? 6 : 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFDE68A),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Details',
                                    style: TextStyle(
                                      color: const Color(0xFF0F172A),
                                      fontSize: isCompact ? 11 : 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    width: isCompact ? 16 : 20,
                                    height: isCompact ? 16 : 20,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF0F172A),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      size: isCompact ? 12 : 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectableCardWrapper extends StatelessWidget {
  const _SelectableCardWrapper({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected ? const Color(0xFFFDE68A) : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: child,
          ),
          if (selected)
            const Positioned(
              top: 10,
              left: 10,
              child: CircleAvatar(
                radius: 12,
                backgroundColor: Color(0xFFFDE68A),
                child: Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SpecPill extends StatelessWidget {
  const _SpecPill({required this.label, required this.isDark});

  final String label;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.28)
              : Colors.black.withValues(alpha: 0.22),
          width: 1.0,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({required this.cs});

  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primary.withValues(alpha: 0.22),
            cs.secondary.withValues(alpha: 0.18),
          ],
        ),
      ),
      child: Center(
        child: Icon(Icons.apartment_rounded, size: 52, color: cs.primary),
      ),
    );
  }
}
