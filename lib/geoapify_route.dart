import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'geoapify_config.dart';
import 'place.dart';

enum RouteKind { transit, roadPreview }

class RouteInstruction {
  const RouteInstruction({required this.text, required this.distanceMeters});

  final String text;
  final double distanceMeters;
}

class GeoapifyRoute {
  const GeoapifyRoute({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.kind,
    required this.legs,
    required this.instructions,
    this.alternatives = const [],
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final RouteKind kind;
  final int legs;
  final List<RouteInstruction> instructions;

  /// Every usable GeoJSON route feature returned for the same request.
  /// Normally this contains one route; it remains available for route choice
  /// when the provider returns alternatives.
  final List<GeoapifyRoute> alternatives;

  String get label => kind == RouteKind.transit
      ? 'Public transport estimate · not a verified jeepney route'
      : 'Road route preview';
}

class GeoapifyRouteService {
  const GeoapifyRouteService._();

  static Future<GeoapifyRoute> fetch(Place origin, Place destination) async {
    _requireApiKey();
    _validate(origin);
    _validate(destination);

    Object? transitFailure;
    try {
      final transit = await _request(origin, destination, 'transit');
      if (transit != null) return transit;
      transitFailure = 'No transit route was returned for these locations.';
    } catch (error) {
      transitFailure = error;
    }

    try {
      final road = await _request(origin, destination, 'drive');
      if (road != null) return road;
      throw Exception('No road route geometry was returned.');
    } catch (error) {
      if (error is GeoapifyRequestException) rethrow;
      throw Exception(
          'No transit route was available (${_message(transitFailure)}), and a road preview could not be loaded: ${_message(error)}');
    }
  }

  static Future<GeoapifyRoute?> _request(
      Place origin, Place destination, String mode) async {
    final uri = Uri.https('api.geoapify.com', '/v1/routing', {
      'waypoints':
          '${origin.lat},${origin.lon}|${destination.lat},${destination.lon}',
      'mode': mode,
      'format': 'geojson',
      'apiKey': geoapifyApiKey,
    });

    late final http.Response response;
    try {
      response = await http.get(uri, headers: const {
        'Accept': 'application/geo+json, application/json',
      }).timeout(const Duration(seconds: 25));
    } on Exception catch (error) {
      if (error.toString().contains('TimeoutException')) {
        throw const GeoapifyRequestException(
            'Geoapify routing timed out. Please try again.');
      }
      throw const GeoapifyRequestException(
          'Could not connect to Geoapify routing. Check your connection.');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const GeoapifyRequestException(
          'Geoapify rejected the API key. Check key restrictions and enabled APIs.');
    }
    if (response.statusCode == 429) {
      throw const GeoapifyRequestException(
          'Geoapify quota reached. Please wait before trying again.');
    }
    if (response.statusCode != 200) {
      if (mode == 'transit' &&
          (response.statusCode == 400 || response.statusCode == 404)) {
        return null;
      }
      throw Exception('Geoapify routing returned HTTP ${response.statusCode}.');
    }

    final Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw Exception('Geoapify returned an unreadable routing response.');
    }
    final features = body['features'] as List<dynamic>? ?? const [];
    if (features.isEmpty) return null;
    final routes = <GeoapifyRoute>[];
    for (final rawFeature in features) {
      if (rawFeature is! Map<String, dynamic>) continue;
      final parsed = _parseFeature(rawFeature, mode);
      if (parsed != null) routes.add(parsed);
    }
    if (routes.isEmpty) return null;
    final primary = routes.first;
    return GeoapifyRoute(
      points: primary.points,
      distanceKm: primary.distanceKm,
      durationMinutes: primary.durationMinutes,
      kind: primary.kind,
      legs: primary.legs,
      instructions: primary.instructions,
      alternatives: List.unmodifiable(routes),
    );
  }

  static GeoapifyRoute? _parseFeature(
      Map<String, dynamic> feature, String mode) {
    final properties = feature['properties'] as Map<String, dynamic>? ?? {};
    final geometry = feature['geometry'] as Map<String, dynamic>?;
    if (geometry?['type'] != 'LineString' &&
        geometry?['type'] != 'MultiLineString') {
      return null;
    }
    final coordinates = geometry?['coordinates'];
    if (coordinates is! List) return null;

    final points = <LatLng>[];
    _readLineCoordinates(coordinates, points);
    if (points.length < 2) return null;

    final legs = properties['legs'] as List<dynamic>? ?? const [];
    final instructions = <RouteInstruction>[];
    for (final rawLeg in legs) {
      if (rawLeg is! Map<String, dynamic>) continue;
      final steps = rawLeg['steps'] as List<dynamic>? ?? const [];
      for (final rawStep in steps) {
        if (rawStep is! Map<String, dynamic>) continue;
        final instruction = rawStep['instruction'];
        final text = instruction is Map<String, dynamic>
            ? (instruction['text'] ?? '').toString()
            : instruction?.toString() ?? '';
        if (text.isNotEmpty) {
          instructions.add(RouteInstruction(
            text: text,
            distanceMeters: _number(rawStep['distance']),
          ));
        }
      }
    }

    final distanceMeters = _number(properties['distance']);
    final durationSeconds = _number(properties['time']);
    if (distanceMeters <= 0 || durationSeconds <= 0) {
      throw Exception(
          'Geoapify returned incomplete route distance or duration.');
    }

    return GeoapifyRoute(
      points: List.unmodifiable(points),
      distanceKm: distanceMeters / 1000,
      durationMinutes: (durationSeconds / 60).ceil(),
      kind: mode == 'transit' ? RouteKind.transit : RouteKind.roadPreview,
      legs: legs.length,
      instructions: List.unmodifiable(instructions),
    );
  }

  static void _readLineCoordinates(
      List<dynamic> coordinates, List<LatLng> points) {
    if (coordinates.isEmpty) return;
    final first = coordinates.first;
    if (first is num) {
      if (coordinates.length < 2 ||
          coordinates[0] is! num ||
          coordinates[1] is! num) {
        return;
      }
      final lon = (coordinates[0] as num).toDouble();
      final lat = (coordinates[1] as num).toDouble();
      if (lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180) {
        points.add(LatLng(lat, lon));
      }
      return;
    }
    for (final child in coordinates) {
      if (child is List) _readLineCoordinates(child, points);
    }
  }

  static double _number(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  static void _validate(Place place) {
    if (!place.isLagunaPlace) {
      throw Exception(
          'JeepFARE routes are limited to Laguna, Philippines. Select both locations from Laguna search results.');
    }
    final lat = double.tryParse(place.lat);
    final lon = double.tryParse(place.lon);
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      throw Exception(
          'A selected location has invalid coordinates. Select it again.');
    }
  }

  static void _requireApiKey() {
    if (geoapifyApiKey.isEmpty || geoapifyApiKey == 'YOUR_GEOAPIFY_API_KEY') {
      throw Exception(
          'Geoapify is not configured. Launch with --dart-define=GEOAPIFY_API_KEY=YOUR_KEY.');
    }
  }

  static String _message(Object? error) => error is Exception
      ? error.toString().replaceFirst('Exception: ', '')
      : '$error';
}

class GeoapifyRequestException implements Exception {
  const GeoapifyRequestException(this.message);
  final String message;
  @override
  String toString() => message;
}
