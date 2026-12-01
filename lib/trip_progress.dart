import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class TripProgress {
  const TripProgress({
    required this.remainingMeters,
    required this.distanceAlongMeters,
    required this.snappedPosition,
    required this.approachingDestination,
    required this.arrived,
    required this.estimatedMinutesRemaining,
  });

  final double remainingMeters;
  final double distanceAlongMeters;
  final LatLng snappedPosition;
  final bool approachingDestination;
  final bool arrived;
  final int? estimatedMinutesRemaining;

  double get remainingKm => remainingMeters / 1000;
  double get distanceAlongKm => distanceAlongMeters / 1000;
}

/// Snaps an accepted passenger GPS fix to route geometry and estimates
/// remaining route distance. It describes the user's device, not a vehicle.
class TripProgressTracker {
  TripProgressTracker(this.route, this.destination)
      : _segments = _buildSegments(route);

  static const maximumAccuracyMeters = 60.0;
  static const minimumMovementMeters = 8.0;
  static const maximumPlausibleSpeedMps = 55.0;
  static const arrivalRadiusMeters = 250.0;
  static const snapRadiusMeters = 1500.0;

  final List<LatLng> route;
  final LatLng destination;
  final List<_RouteSegment> _segments;
  Position? _lastAccepted;
  double _greatestAlongRoute = 0;
  double? _smoothedSpeedMps;

  TripProgress? update(Position position) {
    if (position.accuracy <= 0 || position.accuracy > maximumAccuracyMeters) {
      return null;
    }
    final point = LatLng(position.latitude, position.longitude);
    if (_lastAccepted != null) {
      final previous = _lastAccepted!;
      final elapsed = position.timestamp.difference(previous.timestamp);
      if (elapsed.inSeconds <= 0) return null;
      final movement = Geolocator.distanceBetween(
        previous.latitude,
        previous.longitude,
        point.latitude,
        point.longitude,
      );
      if (movement < minimumMovementMeters) return null;
      if (movement / elapsed.inSeconds > maximumPlausibleSpeedMps) return null;
      if (elapsed.inSeconds >= 2 && movement >= minimumMovementMeters) {
        final measuredSpeed = movement / elapsed.inSeconds;
        _smoothedSpeedMps = _smoothedSpeedMps == null
            ? measuredSpeed
            : _smoothedSpeedMps! * 0.7 + measuredSpeed * 0.3;
      }
    }

    final nearest = _nearest(point);
    if (nearest == null || nearest.distance > snapRadiusMeters) return null;
    _lastAccepted = position;
    _greatestAlongRoute = math.max(_greatestAlongRoute, nearest.alongRoute);
    final total = _segments.isEmpty ? 0 : _segments.last.endMeters;
    final directToDestination = Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      destination.latitude,
      destination.longitude,
    );
    final remaining = math.max(0.0, total - _greatestAlongRoute);
    final arrived = directToDestination <= arrivalRadiusMeters;
    return TripProgress(
      remainingMeters: remaining,
      distanceAlongMeters: _greatestAlongRoute,
      snappedPosition: nearest.point,
      approachingDestination: !arrived && remaining <= 1000,
      arrived: arrived,
      estimatedMinutesRemaining: arrived
          ? 0
          : _smoothedSpeedMps == null
              ? null
              : (remaining / _smoothedSpeedMps! / 60).ceil(),
    );
  }

  _NearestRoutePoint? _nearest(LatLng current) {
    _NearestRoutePoint? best;
    for (final segment in _segments) {
      final projected = _project(current, segment.start, segment.end);
      final distance = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        projected.point.latitude,
        projected.point.longitude,
      );
      final along =
          segment.startMeters + segment.lengthMeters * projected.fraction;
      // Restrict jitter-induced backward jumps to the preceding segment.
      if (along + 120 < _greatestAlongRoute) continue;
      if (best == null || distance < best.distance) {
        best = _NearestRoutePoint(projected.point, distance, along);
      }
    }
    return best;
  }

  static List<_RouteSegment> _buildSegments(List<LatLng> points) {
    final segments = <_RouteSegment>[];
    var distance = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      final start = points[i];
      final end = points[i + 1];
      final length = Geolocator.distanceBetween(
        start.latitude,
        start.longitude,
        end.latitude,
        end.longitude,
      );
      if (length <= 0) continue;
      segments.add(_RouteSegment(start, end, distance, length));
      distance += length;
    }
    return segments;
  }

  static _Projection _project(LatLng point, LatLng start, LatLng end) {
    final meanLat = (start.latitude + end.latitude + point.latitude) / 3;
    final xScale = 111320 * math.cos(meanLat * math.pi / 180);
    const yScale = 110574.0;
    final ax = start.longitude * xScale;
    final ay = start.latitude * yScale;
    final bx = end.longitude * xScale;
    final by = end.latitude * yScale;
    final px = point.longitude * xScale;
    final py = point.latitude * yScale;
    final dx = bx - ax;
    final dy = by - ay;
    final denominator = dx * dx + dy * dy;
    final fraction = denominator == 0
        ? 0.0
        : (((px - ax) * dx + (py - ay) * dy) / denominator).clamp(0.0, 1.0);
    return _Projection(
      LatLng(
        start.latitude + (end.latitude - start.latitude) * fraction,
        start.longitude + (end.longitude - start.longitude) * fraction,
      ),
      fraction,
    );
  }
}

class _RouteSegment {
  const _RouteSegment(
      this.start, this.end, this.startMeters, this.lengthMeters);
  final LatLng start;
  final LatLng end;
  final double startMeters;
  final double lengthMeters;
  double get endMeters => startMeters + lengthMeters;
}

class _Projection {
  const _Projection(this.point, this.fraction);
  final LatLng point;
  final double fraction;
}

class _NearestRoutePoint {
  const _NearestRoutePoint(this.point, this.distance, this.alongRoute);
  final LatLng point;
  final double distance;
  final double alongRoute;
}
