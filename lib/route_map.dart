import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'dart:convert';

import 'geoapify_config.dart';
import 'place.dart';
import 'geoapify_route.dart';

const blue = Color(0xff1677ff);
const navy = Color(0xff082b55);
const routePurple = Color(0xff4b20f5);

/// A real Geoapify street map for the Home screen, initially framed by
/// Geoapify's Laguna geocoding result. If that request fails, the documented
/// fallback center in geoapify_config.dart keeps the map in Laguna.
class LagunaHomeMap extends StatefulWidget {
  const LagunaHomeMap({
    super.key,
    required this.height,
    this.currentLocation,
    this.destination,
    this.onUseCurrentLocation,
  });

  final double height;
  final Place? currentLocation;
  final Place? destination;
  final VoidCallback? onUseCurrentLocation;

  @override
  State<LagunaHomeMap> createState() => _LagunaHomeMapState();
}

class _LagunaHomeMapState extends State<LagunaHomeMap> {
  final MapController controller = MapController();
  bool mapReady = false;
  bool loadingLaguna = true;
  bool tileError = false;
  String? mapMessage;
  LatLngBounds? lagunaBounds;
  LatLng? lagunaCenter;

  @override
  void initState() {
    super.initState();
    _loadLagunaBounds();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LagunaHomeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocation != widget.currentLocation &&
        widget.currentLocation != null) {
      final position = _point(widget.currentLocation!);
      if (position != null && mapReady) controller.move(position, 14);
    }
  }

  Future<void> _loadLagunaBounds() async {
    if (geoapifyApiKey.isEmpty) {
      if (mounted) {
        setState(() {
          loadingLaguna = false;
          mapMessage =
              'Geoapify key is missing; showing Laguna overview fallback.';
        });
      }
      return;
    }
    try {
      final uri = Uri.https('api.geoapify.com', '/v1/geocode/search', {
        'text': 'Laguna, Calabarzon, Philippines',
        'format': 'json',
        'limit': '1',
        'filter': 'countrycode:ph',
        'apiKey': geoapifyApiKey,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception(response.statusCode == 429
            ? 'Geoapify quota reached. Showing Laguna overview fallback.'
            : 'Laguna map lookup failed (HTTP ${response.statusCode}). Showing fallback.');
      }
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final results = decoded['results'] as List<dynamic>? ?? const [];
      if (results.isEmpty || results.first is! Map<String, dynamic>) {
        throw Exception(
            'Laguna map lookup returned no result. Showing fallback.');
      }
      final result = results.first as Map<String, dynamic>;
      final center = LatLng(
        double.parse(result['lat'].toString()),
        double.parse(result['lon'].toString()),
      );
      final bounds = _parseBounds(result['bbox']);
      if (mounted) {
        setState(() {
          lagunaBounds = bounds;
          lagunaCenter = center;
          loadingLaguna = false;
          mapMessage = bounds == null
              ? 'Laguna location found; its bounding box was unavailable.'
              : null;
        });
        if (mapReady) _frameLaguna(center, bounds);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loadingLaguna = false;
        mapMessage =
            'Could not look up Laguna. Showing the Laguna overview fallback.';
      });
    }
  }

  LatLngBounds? _parseBounds(dynamic value) {
    double? number(dynamic item) => double.tryParse(item?.toString() ?? '');
    if (value is Map<String, dynamic>) {
      final west = number(value['lon1']);
      final south = number(value['lat1']);
      final east = number(value['lon2']);
      final north = number(value['lat2']);
      if (west != null && south != null && east != null && north != null) {
        return LatLngBounds(LatLng(south, west), LatLng(north, east));
      }
    }
    if (value is List && value.length >= 4) {
      final west = number(value[0]);
      final south = number(value[1]);
      final east = number(value[2]);
      final north = number(value[3]);
      if (west != null && south != null && east != null && north != null) {
        return LatLngBounds(LatLng(south, west), LatLng(north, east));
      }
    }
    return null;
  }

  void _frameLaguna(LatLng center, LatLngBounds? bounds) {
    if (!mapReady) return;
    if (bounds != null) {
      controller.fitCamera(CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(26),
      ));
    } else {
      controller.move(lagunaCenter ?? center, 9.2);
    }
  }

  LatLng? _point(Place place) {
    final lat = double.tryParse(place.lat);
    final lon = double.tryParse(place.lon);
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    return LatLng(lat, lon);
  }

  @override
  Widget build(BuildContext context) {
    const fallbackCenter = LatLng(
      lagunaMapCenterLatitude,
      lagunaMapCenterLongitude,
    );
    final current =
        widget.currentLocation == null ? null : _point(widget.currentLocation!);
    final destination =
        widget.destination == null ? null : _point(widget.destination!);
    return Container(
      height: widget.height,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 4),
      ),
      child: Stack(children: [
        FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: fallbackCenter,
            initialZoom: 9.2,
            interactionOptions:
                const InteractionOptions(flags: InteractiveFlag.all),
            onMapReady: () {
              mapReady = true;
              if (!loadingLaguna && mapMessage == null) {
                _frameLaguna(lagunaCenter ?? fallbackCenter, lagunaBounds);
              }
              if (current != null) controller.move(current, 14);
            },
          ),
          children: [
            TileLayer(
              // Use the configured provider instead of the public OSM tile
              // server, which is intended for limited community use.
              urlTemplate: geoapifyTileTemplate,
              // Flutter web may report DOM AbortError when obsolete tile
              // requests are discarded during map navigation. Return a
              // transparent tile for those transient network failures.
              tileProvider: NetworkTileProvider(silenceExceptions: true),
              userAgentPackageName: 'com.jeepfare.app',
              maxZoom: 20,
              errorTileCallback: (_, __, ___) {
                if (mounted && !tileError) setState(() => tileError = true);
              },
            ),
            MarkerLayer(markers: [
              if (current != null)
                Marker(
                    point: current,
                    width: 38,
                    height: 38,
                    child: const Icon(Icons.my_location,
                        color: Color(0xff1683ff), size: 30)),
              if (destination != null)
                Marker(
                    point: destination,
                    width: 38,
                    height: 42,
                    child:
                        const Icon(Icons.location_on, color: navy, size: 38)),
            ]),
          ],
        ),
        if (loadingLaguna)
          const Positioned(
              top: 10, left: 10, child: _MapNotice('Finding Laguna map view…')),
        if (mapMessage != null)
          Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Row(children: [
                    Expanded(
                        child: Text(mapMessage!,
                            style: const TextStyle(color: navy, fontSize: 10))),
                    TextButton(
                        onPressed: () {
                          setState(() {
                            loadingLaguna = true;
                            mapMessage = null;
                          });
                          _loadLagunaBounds();
                        },
                        child: const Text('Retry')),
                  ]),
                ),
              )),
        if (tileError)
          const Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: _MapNotice(
                  'Map tiles failed to load. Check your internet connection.')),
        Positioned(
            right: 8,
            bottom: 8,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton.filledTonal(
                tooltip: current == null
                    ? 'Use current location'
                    : 'Recenter to current location',
                onPressed: current == null
                    ? widget.onUseCurrentLocation
                    : () => controller.move(current, 14),
                icon: const Icon(Icons.my_location, color: blue, size: 18),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(6))),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                      'Geoapify \u00B7 \u00A9 OpenStreetMap contributors',
                      style: TextStyle(fontSize: 8, color: navy)),
                ),
              ),
            ])),
      ]),
    );
  }
}

class _MapNotice extends StatelessWidget {
  const _MapNotice(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(text, style: const TextStyle(color: navy, fontSize: 10)),
        ),
      );
}

class RouteMapWidget extends StatefulWidget {
  const RouteMapWidget({
    super.key,
    required this.origin,
    required this.destination,
    required this.route,
    required this.loading,
    this.alternatives = const [],
    this.selectedRouteIndex = 0,
    this.currentLocation,
    this.progressPosition,
    this.remainingDistanceKm,
    this.remainingMinutes,
    this.isTracking = false,
    this.onRecenter,
  });

  final Place origin;
  final Place destination;
  final GeoapifyRoute? route;
  final bool loading;
  final List<GeoapifyRoute> alternatives;
  final int selectedRouteIndex;
  final Place? currentLocation;
  final LatLng? progressPosition;
  final double? remainingDistanceKm;
  final int? remainingMinutes;
  final bool isTracking;
  final VoidCallback? onRecenter;
  @override
  State<RouteMapWidget> createState() => _RouteMapWidgetState();
}

class _RouteMapWidgetState extends State<RouteMapWidget> {
  final MapController mapController = MapController();
  bool tileError = false;

  @override
  void dispose() {
    mapController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RouteMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route != widget.route && widget.route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final points = widget.route!.points;
        if (points.length >= 2) {
          mapController.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.fromLTRB(40, 32, 40, 52),
          ));
        }
      });
    }
    if (oldWidget.currentLocation != widget.currentLocation &&
        widget.currentLocation != null &&
        widget.onRecenter == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final point = _point(widget.currentLocation!);
        if (point != null) {
          mapController.move(point, 15);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final start = _point(widget.origin);
    final end = _point(widget.destination);
    if (start == null || end == null) {
      return _message(
          'Map coordinates are unavailable for the selected places.');
    }

    // Fit both selected Laguna endpoints while waiting for real Geoapify
    // geometry; the endpoint pair is never drawn as a substitute route.
    final points = widget.route?.points ?? [start, end];
    final bounds = LatLngBounds.fromPoints(points);

    return Container(
      height: 235,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCameraFit: CameraFit.bounds(
                bounds: bounds,
                padding: const EdgeInsets.fromLTRB(40, 32, 40, 52),
              ),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: geoapifyTileTemplate,
                tileProvider: NetworkTileProvider(silenceExceptions: true),
                userAgentPackageName: 'com.jeepfare.app',
                maxZoom: 20,
                errorTileCallback: (_, __, ___) {
                  if (mounted && !tileError) setState(() => tileError = true);
                },
              ),
              if (widget.route != null)
                PolylineLayer(polylines: [
                  for (var index = 0;
                      index < widget.alternatives.length;
                      index++)
                    if (index != widget.selectedRouteIndex)
                      Polyline(
                        points: widget.alternatives[index].points,
                        color: const Color(0xff8491a6),
                        strokeWidth: 5,
                        strokeCap: StrokeCap.round,
                        strokeJoin: StrokeJoin.round,
                      ),
                  Polyline(
                    points: widget.route!.points,
                    color: routePurple,
                    strokeWidth: 8,
                    borderColor: Colors.white,
                    borderStrokeWidth: 2.5,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                  ),
                ]),
              MarkerLayer(markers: [
                Marker(
                  point: start,
                  width: 38,
                  height: 42,
                  child: const Icon(Icons.trip_origin, color: blue, size: 32),
                ),
                Marker(
                  point: end,
                  width: 38,
                  height: 42,
                  child: const Icon(Icons.location_on, color: navy, size: 38),
                ),
                if (widget.currentLocation != null &&
                    _point(widget.currentLocation!) != null)
                  Marker(
                    point: widget.progressPosition ??
                        _point(widget.currentLocation!)!,
                    width: 34,
                    height: 34,
                    child: const Icon(Icons.my_location,
                        color: Color(0xff1683ff), size: 29),
                  ),
              ]),
            ],
          ),
          if (widget.loading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x66ffffff),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          if (widget.isTracking && widget.remainingDistanceKm != null)
            Positioned(
              top: 10,
              left: 10,
              child: Material(
                color: Colors.white,
                elevation: 3,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.navigation, color: blue, size: 16),
                    const SizedBox(width: 7),
                    Text(
                      widget.remainingMinutes == null
                          ? '${widget.remainingDistanceKm!.toStringAsFixed(1)} km left · calculating time'
                          : '${widget.remainingDistanceKm!.toStringAsFixed(1)} km · ${widget.remainingMinutes} min left',
                      style: const TextStyle(color: navy, fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ]),
                ),
              ),
            ),
          if (tileError)
            const Positioned(
              left: 12,
              top: 12,
              right: 12,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(10)),
                child: Padding(
                  padding: EdgeInsets.all(10),
                  child: Text(
                    'Geoapify map tiles could not load. Check the API key, tile access, and connection.',
                    style: TextStyle(color: navy, fontSize: 11),
                  ),
                ),
              ),
            ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.currentLocation != null)
                IconButton(
                  tooltip: 'Recenter to my location',
                  onPressed: () {
                    final current = widget.currentLocation == null
                        ? null
                        : _point(widget.currentLocation!);
                    if (current != null) {
                      mapController.move(current, 15);
                    } else {
                      mapController.fitCamera(CameraFit.bounds(
                        bounds: bounds,
                        padding: const EdgeInsets.all(42),
                      ));
                    }
                  },
                  icon: const Icon(Icons.my_location, color: blue),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(6))),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                      'Geoapify \u00B7 \u00A9 OpenStreetMap contributors',
                      style: TextStyle(fontSize: 8, color: navy)),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  LatLng? _point(Place place) {
    final lat = double.tryParse(place.lat);
    final lon = double.tryParse(place.lon);
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    return LatLng(lat, lon);
  }

  Widget _message(String message) => Container(
        height: 190,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xffeef3f8),
          borderRadius: BorderRadius.circular(22),
        ),
        padding: const EdgeInsets.all(20),
        child: Text(message, textAlign: TextAlign.center),
      );
}
