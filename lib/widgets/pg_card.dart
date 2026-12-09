import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/pg_model.dart';
import '../providers/app_state_provider.dart';
import '../services/analytics_service.dart';
import '../services/app_router.dart';

class PgCard extends StatelessWidget {
  const PgCard({super.key, required this.pg, this.showCompareToggle = true});

  final PgModel pg;
  final bool showCompareToggle;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final isFav = appState.userProfile?.favouritePgIds.contains(pg.id) ?? false;
    final isCompared = appState.comparePgIds.contains(pg.id);
    final cs = Theme.of(context).colorScheme;

    String? distanceText;
    if (appState.currentLat != null && appState.currentLng != null) {
      final km = pg.distanceKmFrom(appState.currentLat!, appState.currentLng!);
      distanceText = '${km.toStringAsFixed(1)} km away';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AnalyticsService.instance.logButtonTap(
            'open_pg_details',
            parameters: {'pg_id': pg.id, 'pg_name': pg.name},
          );
          context.push(AppRoutes.pgDetails, extra: pg);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 155,
                  width: double.infinity,
                  child: pg.photos.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: pg.photos.first,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => Container(
                            color: cs.primaryContainer.withValues(alpha: 0.35),
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (_, _, _) => _PlaceholderBanner(pg: pg),
                        )
                      : _PlaceholderBanner(pg: pg),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      pg.gender,
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    child: IconButton(
                      icon: Icon(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border,
                        color: isFav ? Colors.redAccent : Colors.white,
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        appState.toggleFavourite(pg.id);
                      },
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          pg.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (distanceText != null)
                        Text(
                          distanceText,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          pg.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        pg.rentRangeLabel,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      _Badge(label: pg.isAc ? 'AC' : 'Non-AC'),
                      const SizedBox(width: 6),
                      _Badge(label: pg.hasFood ? 'Food' : 'No Food'),
                    ],
                  ),
                  if (showCompareToggle) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilterChip(
                        selected: isCompared,
                        label: Text(
                          isCompared ? 'Added to Compare' : 'Compare',
                        ),
                        avatar: Icon(
                          isCompared
                              ? Icons.check_rounded
                              : Icons.compare_arrows_rounded,
                          size: 16,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          appState.toggleCompare(pg.id);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderBanner extends StatelessWidget {
  const _PlaceholderBanner({required this.pg});

  final PgModel pg;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.primary.withValues(alpha: 0.25),
            cs.secondary.withValues(alpha: 0.2),
          ],
        ),
      ),
      child: Center(
        child: Icon(Icons.apartment_rounded, size: 52, color: cs.primary),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
