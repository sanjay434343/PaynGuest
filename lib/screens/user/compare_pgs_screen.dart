import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/pg_model.dart';
import '../../services/app_router.dart';
import '../../services/theme_service.dart';
import '../../widgets/pg_photo_view.dart';

/// Everything fits on one screen. The cheapest PG is a solid colour column.
class ComparePgsScreen extends StatelessWidget {
  const ComparePgsScreen({super.key, required this.pgs});

  final List<PgModel> pgs;

  static const _labels = [
    'Food',
    'Laundry',
    'AC',
    'Sharing',
    'For',
    'Area',
    'Extras',
  ];

  Set<String> _extras(PgModel pg) => pg.features
      .map((f) => f.trim())
      .where(
        (f) =>
            f.isNotEmpty &&
            !RegExp(
              r'laundry|washing|food|^ac$',
              caseSensitive: false,
            ).hasMatch(f),
      )
      .toSet();

  @override
  Widget build(BuildContext context) {
    if (pgs.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Select PGs to compare them here.')),
      );
    }

    final minRent = pgs.map((p) => p.rentMin).reduce(math.min);
    final shared = pgs.map(_extras).reduce((a, b) => a.intersection(b));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Compare',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 64,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          const Spacer(flex: 8),
                          for (final l in _labels)
                            _cell(
                              Text(
                                l,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              flex: 2,
                              align: Alignment.centerLeft,
                            ),
                        ],
                      ),
                    ),
                    for (final pg in pgs)
                      Expanded(
                        child: _column(
                          context,
                          pg,
                          minRent,
                          _extras(pg).difference(shared),
                        ),
                      ),
                  ],
                ),
              ),
              if (shared.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'All include ${shared.join(', ')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _column(
    BuildContext context,
    PgModel pg,
    num minRent,
    Set<String> extras,
  ) {
    final cs = Theme.of(context).colorScheme;
    final best = pg.rentMin == minRent;
    final ink = best ? ThemeService.onPrimary : cs.onSurface;
    final fallback = ColoredBox(
      color: cs.surfaceContainerHighest,
      child: Icon(Icons.apartment_rounded, color: cs.onSurfaceVariant),
    );

    Widget text(String s, {double size = 13, FontWeight? weight}) => Text(
      s,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: ink,
        fontSize: size,
        fontWeight: weight ?? FontWeight.w600,
      ),
    );

    Widget mark(bool v) => Icon(
      v ? Icons.check_rounded : Icons.remove_rounded,
      semanticLabel: v ? 'Yes' : 'No',
      size: 28,
      color: v ? ink : ink.withValues(alpha: 0.3),
    );

    final values = <Widget>[
      mark(pg.hasFood),
      mark(
        pg.features.any(
          (f) => RegExp(r'laundry|washing', caseSensitive: false).hasMatch(f),
        ),
      ),
      mark(pg.isAc),
      text(pg.sharingTypes.join(' / ')),
      text(pg.gender),
      text(pg.city.isNotEmpty ? pg.city : pg.address),
      text(extras.isEmpty ? '–' : extras.join('\n'), size: 11.5),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: best ? ThemeService.primary : null,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Expanded(
            flex: 8,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push(AppRoutes.pgDetails, extra: pg),
              child: Column(
                children: [
                  Expanded(
                    flex: 4,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox.expand(
                        child: pg.photos.isEmpty
                            ? fallback
                            : CachedNetworkImage(
                                imageUrl: pg.photos.first,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => fallback,
                              ),
                      ),
                    ),
                  ),
                  _cell(text(pg.name, weight: FontWeight.w700), flex: 2),
                  _cell(
                    text('₹${pg.rentMin}', size: 26, weight: FontWeight.w900),
                    flex: 1,
                  ),
                  _cell(
                    text(
                      best ? 'Cheapest' : '+₹${pg.rentMin - minRent}',
                      size: 11,
                    ),
                    flex: 1,
                  ),
                ],
              ),
            ),
          ),
          for (final v in values) _cell(v, flex: 2),
        ],
      ),
    );
  }

  /// Wraps text, then shrinks it if needed, so nothing ever overflows.
  Widget _cell(
    Widget child, {
    required int flex,
    Alignment align = Alignment.center,
  }) => Expanded(
    flex: flex,
    child: LayoutBuilder(
      builder: (_, c) => Align(
        alignment: align,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: c.maxWidth),
            child: child,
          ),
        ),
      ),
    ),
  );
}
