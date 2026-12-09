import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:provider/provider.dart';

import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/sqz_codec.dart';
import '../../widgets/main_cards.dart';

class PgMapScreen extends StatefulWidget {
  const PgMapScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<PgMapScreen> createState() => PgMapScreenState();
}

class PgMapScreenState extends State<PgMapScreen> {
  static const String _styleUrl =
      'https://tiles.openfreemap.org/styles/liberty';

  MapLibreMapController? _controller;
  final Map<String, PgModel> _symbolToPg = {};
  final TextEditingController _searchController = TextEditingController();
  bool _listenerAttached = false;
  String _mapQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchOnMap(String query) async {
    if (query.trim().isEmpty) return;
    HapticFeedback.selectionClick();
    final appState = context.read<AppStateProvider>();

    final matchingPg = appState.pgList
        .where(
          (pg) => pg.name.toLowerCase().contains(query.trim().toLowerCase()),
        )
        .firstOrNull;

    if (matchingPg != null) {
      await _controller?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(matchingPg.latitude, matchingPg.longitude),
            zoom: 16.0,
            tilt: 45.0,
          ),
        ),
      );
      if (mounted) _showPgPreview(context, matchingPg);
      return;
    }

    final ok = await appState.searchLocation(query);
    if (ok && appState.currentLat != null && appState.currentLng != null) {
      await _controller?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(appState.currentLat!, appState.currentLng!),
            zoom: 14.5,
            tilt: 45.0,
          ),
        ),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location or PG not found.')),
      );
    }
  }

  Future<ui.Image?> _decodePgImage(PgModel pg) async {
    if (pg.photos.isEmpty) return null;
    final src = pg.photos.first;
    Uint8List? bytes;
    try {
      if (SqzCodec.isSqz(src)) {
        bytes = SqzCodec.decode(src);
      } else if (src.startsWith('data:image')) {
        final commaIdx = src.indexOf(',');
        if (commaIdx != -1) {
          bytes = base64Decode(src.substring(commaIdx + 1));
        }
      } else if (src.startsWith('http')) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 6);
        try {
          final req = await client.getUrl(Uri.parse(src));
          final res = await req.close();
          if (res.statusCode == 200) {
            bytes = await consolidateHttpClientResponseBytes(res);
          }
        } finally {
          client.close();
        }
      }
      if (bytes == null || bytes.isEmpty) return null;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 140,
        targetHeight: 140,
      );
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> _buildPinBytes(
    PgModel pg,
    int idx, {
    bool isNearest = false,
  }) async {
    const double w = 180;
    const double h = 210;
    const double cardSize = 140;
    final photo = await _decodePgImage(pg);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, w, h));

    final tilt = idx.isEven ? -0.06 : 0.05;
    final cx = w / 2;
    const cy = 86.0;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(tilt);

    final outerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-cardSize / 2, -cardSize / 2, cardSize, cardSize),
      const Radius.circular(32),
    );

    // Drop shadow
    canvas.drawShadow(
      Path()..addRRect(outerRect),
      Colors.black.withValues(alpha: 0.45),
      10,
      true,
    );

    // White (or yellow for nearest PG) border card
    canvas.drawRRect(
      outerRect,
      Paint()..color = isNearest ? const Color(0xFFFDE68A) : Colors.white,
    );

    // Inner photo area
    const pad = 6.0;
    final innerRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(
        -cardSize / 2 + pad,
        -cardSize / 2 + pad,
        cardSize - pad * 2,
        cardSize - pad * 2,
      ),
      const Radius.circular(26),
    );

    canvas.save();
    canvas.clipRRect(innerRect);
    if (photo != null) {
      final srcRect = Rect.fromLTWH(
        0,
        0,
        photo.width.toDouble(),
        photo.height.toDouble(),
      );
      final dstRect = innerRect.outerRect;
      canvas.drawImageRect(photo, srcRect, dstRect, Paint());
    } else {
      canvas.drawRect(
        innerRect.outerRect,
        Paint()..color = const Color(0xFFFDE68A),
      );
    }

    // Rent badge in top-left
    final rentLabel =
        '₹${(pg.rentMin / 1000).toStringAsFixed(pg.rentMin % 1000 == 0 ? 0 : 1)}k';
    final tp = TextPainter(
      text: TextSpan(
        text: rentLabel,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        innerRect.left + 8,
        innerRect.top + 8,
        tp.width + 16,
        tp.height + 8,
      ),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()..color = Colors.black.withValues(alpha: 0.72),
    );
    tp.paint(canvas, Offset(badgeRect.left + 8, badgeRect.top + 4));

    canvas.restore();
    canvas.restore();

    // Blue anchor dot at bottom center
    const dotCenter = Offset(w / 2, h - 16);
    canvas.drawCircle(dotCenter, 12, Paint()..color = Colors.white);
    canvas.drawCircle(dotCenter, 8.5, Paint()..color = const Color(0xFF2563EB));

    final picture = recorder.endRecording();
    final img = await picture.toImage(w.toInt(), h.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (controller == null || !mounted) return;

    await controller.clearSymbols();
    _symbolToPg.clear();
    await controller.setSymbolIconAllowOverlap(true);
    await controller.setSymbolIconIgnorePlacement(true);

    final appState = context.read<AppStateProvider>();
    final pgs = appState.pgList;
    String? nearestId;
    if (appState.currentLat != null &&
        appState.currentLng != null &&
        pgs.isNotEmpty) {
      nearestId = pgs
          .reduce(
            (a, b) =>
                a.distanceKmFrom(appState.currentLat!, appState.currentLng!) <=
                    b.distanceKmFrom(appState.currentLat!, appState.currentLng!)
                ? a
                : b,
          )
          .id;
    }

    for (var i = 0; i < pgs.length; i++) {
      final pg = pgs[i];
      final iconId = 'pg_pin_${pg.id}';
      final bytes = await _buildPinBytes(pg, i, isNearest: pg.id == nearestId);
      if (!mounted) return;
      await controller.addImage(iconId, bytes);
      final symbol = await controller.addSymbol(
        SymbolOptions(
          geometry: LatLng(pg.latitude, pg.longitude),
          iconImage: iconId,
          iconSize: 0.95,
          iconAnchor: 'bottom',
        ),
      );
      _symbolToPg[symbol.id] = pg;
    }

    if (!_listenerAttached) {
      _listenerAttached = true;
      controller.onSymbolTapped.add((symbol) {
        final pg = _symbolToPg[symbol.id];
        if (pg != null && mounted) {
          _showPgPreview(context, pg);
        }
      });
    }
  }

  Future<void> recenter() => _recenter();

  Future<void> _recenter() async {
    HapticFeedback.selectionClick();
    await AnalyticsService.instance.logButtonTap('map_recenter');
    final appState = context.read<AppStateProvider>();

    if (appState.currentLat != null && appState.currentLng != null) {
      await _controller?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(appState.currentLat!, appState.currentLng!),
            zoom: 12.0,
            tilt: 25.0,
          ),
        ),
      );
    }

    await appState.detectCurrentLocation();
    if (!mounted) return;

    if (appState.currentLat != null && appState.currentLng != null) {
      await _controller?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(appState.currentLat!, appState.currentLng!),
            zoom: 12.0,
            tilt: 25.0,
          ),
        ),
      );
    }
  }

  void _showPgPreview(BuildContext context, PgModel pg) {
    HapticFeedback.selectionClick();
    AnalyticsService.instance.logButtonTap(
      'map_marker_tap',
      parameters: {'pg_id': pg.id, 'pg_name': pg.name},
    );

    final allPgs = context.read<AppStateProvider>().pgList;
    final related = allPgs
        .where((p) => p.id != pg.id)
        .toList()
      ..sort(
        (a, b) => a
            .distanceKmFrom(pg.latitude, pg.longitude)
            .compareTo(b.distanceKmFrom(pg.latitude, pg.longitude)),
      );
    final relatedList = related.take(10).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            MainCard(pg: pg, isCompact: false, heroTag: 'map_${pg.id}'),
            if (relatedList.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Related & Nearby PGs',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: relatedList.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 295,
                ),
                itemBuilder: (_, i) => MainCard(
                  pg: relatedList[i],
                  isCompact: true,
                  heroTag: 'map_rel_${relatedList[i].id}',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    final centerLat = appState.currentLat ?? 13.0827;
    final centerLng = appState.currentLng ?? 80.2707;

    return Scaffold(
      body: Stack(
        children: [
          MapLibreMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(centerLat, centerLng),
              zoom: 12.0,
              tilt: 25.0,
            ),
            minMaxZoomPreference: const MinMaxZoomPreference(1.0, 19.0),
            styleString: _styleUrl,
            myLocationEnabled: true,
            onMapCreated: (controller) => _controller = controller,
            onStyleLoadedCallback: _onStyleLoaded,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (widget.showAppBar) ...[
                        ClipOval(
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Material(
                              color: Colors.white.withValues(alpha: 0.85),
                              shape: const CircleBorder(),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.black87,
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (_mapQuery.isNotEmpty)
                          Builder(
                            builder: (context) {
                              final q = _mapQuery.toLowerCase();
                              final matches = appState.pgList
                                  .where(
                                    (pg) =>
                                        pg.name.toLowerCase().contains(q) ||
                                        pg.address.toLowerCase().contains(q) ||
                                        pg.city.toLowerCase().contains(q),
                                  )
                                  .take(4)
                                  .toList();
                              if (matches.isEmpty)
                                return const SizedBox.shrink();
                              return Container(
                                margin: const EdgeInsets.only(top: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.1,
                                      ),
                                      blurRadius: 14,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: matches.map((pg) {
                                    return ListTile(
                                      dense: true,
                                      leading: const Icon(
                                        Icons.location_on_rounded,
                                        color: Color(0xFF2563EB),
                                        size: 20,
                                      ),
                                      title: Text(
                                        pg.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${pg.city} • ${pg.rentRangeLabel}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      onTap: () async {
                                        FocusScope.of(context).unfocus();
                                        setState(() => _mapQuery = '');
                                        await _controller?.animateCamera(
                                          CameraUpdate.newCameraPosition(
                                            CameraPosition(
                                              target: LatLng(
                                                pg.latitude,
                                                pg.longitude,
                                              ),
                                              zoom: 15.0,
                                              tilt: 25.0,
                                            ),
                                          ),
                                        );
                                        if (context.mounted) {
                                          _showPgPreview(context, pg);
                                        }
                                      },
                                    );
                                  }).toList(),
                                ),
                              );
                            },
                          ),
                      ],
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                            child: Container(
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.6),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchController,
                                textInputAction: TextInputAction.search,
                                onChanged: (val) =>
                                    setState(() => _mapQuery = val.trim()),
                                onSubmitted: _searchOnMap,
                                style: const TextStyle(color: Colors.black87),
                                decoration: InputDecoration(
                                  hintText: 'Search PG, area, or city...',
                                  hintStyle: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 13.5,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 11,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    color: Colors.black54,
                                    size: 20,
                                  ),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_mapQuery.isNotEmpty)
                                        IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.black54,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _mapQuery = '');
                                          },
                                        ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.my_location_rounded,
                                          color: Colors.black87,
                                          size: 20,
                                        ),
                                        tooltip: 'Recenter',
                                        onPressed: _recenter,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_mapQuery.isNotEmpty)
                    Builder(
                      builder: (context) {
                        final q = _mapQuery.toLowerCase();
                        final matches = appState.pgList
                            .where(
                              (pg) =>
                                  pg.name.toLowerCase().contains(q) ||
                                  pg.address.toLowerCase().contains(q) ||
                                  pg.city.toLowerCase().contains(q),
                            )
                            .take(4)
                            .toList();
                        if (matches.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(18),
                            elevation: 4,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: matches.map((pg) {
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.location_on_rounded,
                                    color: Color(0xFF2563EB),
                                    size: 20,
                                  ),
                                  title: Text(
                                    pg.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${pg.city} • ${pg.rentRangeLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  onTap: () async {
                                    FocusScope.of(context).unfocus();
                                    setState(() => _mapQuery = '');
                                    await _controller?.animateCamera(
                                      CameraUpdate.newCameraPosition(
                                        CameraPosition(
                                          target: LatLng(
                                            pg.latitude,
                                            pg.longitude,
                                          ),
                                          zoom: 15.0,
                                          tilt: 25.0,
                                        ),
                                      ),
                                    );
                                  },
                                );
                              }).toList(),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
