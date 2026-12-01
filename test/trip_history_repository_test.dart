import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jeepfare/trip_history_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('guest route searches persist across repository instances', () async {
    final firstRepository = TripHistoryRepository();
    final searchedAt = DateTime.utc(2026, 12, 1, 1).toIso8601String();

    await firstRepository.save({
      'id': 'search-1',
      'from': 'Santa Rosa, Laguna',
      'to': 'Calamba, Laguna',
      'searchedAt': searchedAt,
      'distanceKm': 18.4,
      'durationMinutes': 42,
      'farePhp': 29.5,
      'vehicleType': 'traditional',
      'fareType': 'Regular',
      'saved': false,
    });

    final rows = await TripHistoryRepository().load();
    expect(rows, hasLength(1));
    expect(rows.single['from'], 'Santa Rosa, Laguna');
    expect(rows.single['to'], 'Calamba, Laguna');
    expect(rows.single['distanceKm'], 18.4);
    expect(rows.single['durationMinutes'], 42);
    expect(rows.single['farePhp'], 29.5);
    expect(rows.single['userId'], isNull);
  });

  test('saved state persists for a guest history row', () async {
    final repository = TripHistoryRepository();
    final trip = {
      'id': 'search-2',
      'from': 'Biñan, Laguna',
      'to': 'Cabuyao, Laguna',
      'searchedAt': DateTime.utc(2026, 12, 1).toIso8601String(),
      'saved': false,
    };
    await repository.save(trip);
    await repository.setSaved(trip, true);

    expect((await repository.load()).single['saved'], isTrue);
  });
}
