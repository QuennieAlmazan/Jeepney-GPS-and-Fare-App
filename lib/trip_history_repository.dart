import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Persists guest searches on-device and authenticated searches in Supabase.
/// Local pending rows are scoped to the account that created them and can be
/// retried without exposing one account's history to another.
class TripHistoryRepository {
  TripHistoryRepository();

  static SupabaseClient? _client;
  static String? get currentUserId => _client?.auth.currentUser?.id;
  static bool get backendConfigured => _client != null;

  static Future<void> signOut() async {
    final client = _client;
    if (client != null && client.auth.currentUser != null) {
      await client.auth.signOut();
    }
  }

  static Future<void> initialize(String url, String publicKey) async {
    await Supabase.initialize(url: url, publishableKey: publicKey);
    _client = Supabase.instance.client;
  }

  static const _storageKey = 'jeepfare-trip-history';

  Future<List<Map<String, dynamic>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final local = _readLocal(prefs);
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) {
      return local.where((row) => row['userId'] == null).toList()
        ..sort(_newestFirst);
    }

    final pending = local
        .where((row) => row['userId'] == userId || row['userId'] == null)
        .toList();
    for (final row in pending) {
      await _upsert(client, userId, row);
      local.removeWhere((candidate) => candidate['id'] == row['id']);
      await _writeLocal(prefs, local);
    }

    final remoteRows = await client
        .from('trip_history')
        .select()
        .eq('user_id', userId)
        .order('searched_at', ascending: false);
    final result = (remoteRows as List)
        .map((row) => _fromDatabase(Map<String, dynamic>.from(row)))
        .toList();
    result.addAll(local.where((row) => row['userId'] == userId));
    result.sort(_newestFirst);
    return result;
  }

  Future<bool> save(Map<String, dynamic> trip) async {
    final prefs = await SharedPreferences.getInstance();
    final client = _client;
    final userId = currentUserId;
    if (client != null && userId != null) {
      try {
        await _upsert(client, userId, trip);
        return true;
      } catch (_) {
        await _saveLocal(prefs, {...trip, 'userId': userId});
        return false;
      }
    }
    await _saveLocal(prefs, {...trip, 'userId': null});
    return false;
  }

  Future<void> setSaved(Map<String, dynamic> trip, bool saved) async {
    final updated = {...trip, 'saved': saved};
    final prefs = await SharedPreferences.getInstance();
    final rows = _readLocal(prefs);
    final localIndex = rows.indexWhere((row) => row['id'] == trip['id']);
    if (localIndex >= 0) {
      rows[localIndex] = updated;
      await _writeLocal(prefs, rows);
      if (currentUserId == null || trip['userId'] == null) return;
    }
    final client = _client;
    final userId = currentUserId;
    if (client != null && userId != null) {
      await client
          .from('trip_history')
          .update({'is_saved': saved})
          .eq('user_id', userId)
          .eq('client_id', trip['id'].toString());
      return;
    }
    if (localIndex < 0) throw StateError('Trip history record was not found.');
  }

  Future<void> _upsert(
      SupabaseClient client, String userId, Map<String, dynamic> row) async {
    await client.from('trip_history').upsert({
      'user_id': userId,
      'client_id': row['id'].toString(),
      'origin_name': row['from'],
      'destination_name': row['to'],
      'searched_at': row['searchedAt'],
      'estimated_distance_km': row['distanceKm'],
      'estimated_minutes': row['durationMinutes'],
      'estimated_fare_php': row['farePhp'],
      'vehicle_type': row['vehicleType'],
      'fare_type': row['fareType'],
      'fare_breakdown': row['fareBreakdown'],
      'route_geometry': row['routeGeometry'],
      'origin_latitude': row['originLat'],
      'origin_longitude': row['originLon'],
      'destination_latitude': row['destinationLat'],
      'destination_longitude': row['destinationLon'],
      'is_saved': row['saved'] == true,
    }, onConflict: 'user_id,client_id', ignoreDuplicates: true);
  }

  List<Map<String, dynamic>> _readLocal(SharedPreferences prefs) {
    try {
      final parsed = jsonDecode(prefs.getString(_storageKey) ?? '[]');
      if (parsed is! List) return [];
      return parsed
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLocal(
      SharedPreferences prefs, Map<String, dynamic> trip) async {
    final rows = _readLocal(prefs);
    rows.removeWhere((row) => row['id'] == trip['id']);
    rows.add(trip);
    rows.sort(_newestFirst);
    await _writeLocal(prefs, rows);
  }

  Future<void> _writeLocal(
          SharedPreferences prefs, List<Map<String, dynamic>> rows) =>
      prefs.setString(_storageKey, jsonEncode(rows));

  Map<String, dynamic> _fromDatabase(Map<String, dynamic> row) => {
        'id': row['client_id'],
        'userId': row['user_id'],
        'from': row['origin_name'],
        'to': row['destination_name'],
        'searchedAt': row['searched_at'],
        'distanceKm': row['estimated_distance_km'],
        'durationMinutes': row['estimated_minutes'],
        'farePhp': row['estimated_fare_php'],
        'vehicleType': row['vehicle_type'],
        'fareType': row['fare_type'],
        'fareBreakdown': row['fare_breakdown'],
        'routeGeometry': row['route_geometry'],
        'originLat': row['origin_latitude'],
        'originLon': row['origin_longitude'],
        'destinationLat': row['destination_latitude'],
        'destinationLon': row['destination_longitude'],
        'saved': row['is_saved'] == true,
      };

  int _newestFirst(Map<String, dynamic> a, Map<String, dynamic> b) =>
      (DateTime.tryParse(b['searchedAt']?.toString() ?? '') ?? DateTime(1970))
          .compareTo(DateTime.tryParse(a['searchedAt']?.toString() ?? '') ??
              DateTime(1970));
}
