import 'package:flutter_test/flutter_test.dart';
import 'package:jeepfare/fare_repository.dart';
import 'package:jeepfare/ltfrb_fare_guides.dart';
import 'package:jeepfare/route_fare.dart';

void main() {
  const repository = FareRepository();

  group('Bay to Santa Cruz fare estimates for the 21.2 km Geoapify route', () {
    test('traditional type returns all four fares and stays estimated', () {
      final quote = repository.quoteForRoute(
        originLocationId: 'bay',
        destinationLocationId: 'santa-cruz',
        routeId: 'geoapify:bay:santa-cruz',
        distanceKm: 21.2,
        jeepneyType: JeepneyType.traditional,
      );

      expect(quote.isEstimate, isTrue);
      expect(quote.isVerified, isFalse);
      expect(quote.fares, {
        'Regular': 50.0,
        'Student': 40.0,
        'Senior Citizen': 40.0,
        'PWD': 40.0,
      });
    });

    test('modernized type returns all four fares rounded to 25 centavos', () {
      final quote = repository.quoteForRoute(
        originLocationId: 'bay',
        destinationLocationId: 'santa-cruz',
        routeId: 'geoapify:bay:santa-cruz',
        distanceKm: 21.2,
        jeepneyType: JeepneyType.modernized,
      );

      expect(quote.isEstimate, isTrue);
      expect(quote.fares, {
        'Regular': 60.25,
        'Student': 48.25,
        'Senior Citizen': 48.25,
        'PWD': 48.25,
      });
    });

    test('a verified matching operator matrix overrides general rates', () {
      final matrix = RouteFareRecord(
        id: 'bay-santa-cruz-modern-matrix',
        originLocationId: 'bay',
        destinationLocationId: 'santa-cruz',
        jeepneyType: JeepneyType.modernized,
        routeId: 'operator-route-001',
        distanceKm: 21.2,
        verification: FareVerification.verified,
        effectiveFrom: DateTime(2026, 10, 1),
        fareSource: 'Verified operator fare matrix 001',
        regularFare: 58.25,
        studentFare: 46.5,
        seniorCitizenFare: 46.5,
        pwdFare: 46.5,
      );
      final repository = FareRepository(routeFareRecords: [matrix]);

      final quote = repository.quoteForRoute(
        originLocationId: 'bay',
        destinationLocationId: 'santa-cruz',
        routeId: 'geoapify:bay:santa-cruz',
        distanceKm: 21.2,
        jeepneyType: JeepneyType.modernized,
      );

      expect(quote.isVerified, isTrue);
      expect(quote.routeId, 'operator-route-001');
      expect(quote.fareFor('Regular'), 58.25);
      expect(quote.fareFor('PWD'), 46.5);
    });
  });

  test('general fare is rounded to the nearest quarter after discount', () {
    final traditional = generalJeepneyFareRules[JeepneyType.traditional]!;
    final modernized = generalJeepneyFareRules[JeepneyType.modernized]!;

    expect(traditional.calculate(4), {
      'Regular': 14.0,
      'Student': 11.25,
      'Senior Citizen': 11.25,
      'PWD': 11.25,
    });
    expect(modernized.calculate(4), {
      'Regular': 17.0,
      'Student': 13.5,
      'Senior Citizen': 13.5,
      'PWD': 13.5,
    });
  });

  group('Santa Cruz and San Pablo official LTFRB stop matrix', () {
    test('Santa Cruz to San Pablo uses exact route guide fares', () {
      final quote = repository.quoteForFareGuideStops(
        originLocationId: 'santa-cruz',
        destinationLocationId: 'san-pablo',
        boardingKilometer: 0,
        destinationKilometer: 34,
      );

      expect(quote, isNotNull);
      expect(quote!.guide.plateNumber, 'DVD353');
      expect(quote.guide.effectiveFrom, DateTime(2026, 9, 28));
      expect(quote.guide.stops, hasLength(35));
      expect(quote.boardingStop.name, 'STA CRUZ');
      expect(quote.destinationStop.name, 'SAN PABLO CITY');
      expect(quote.distanceKm, 34);
      expect(quote.regularFare, 74);
      expect(quote.discountedFare, 59.25);
      expect(quote.fareFor('Student'), 59.25);
      expect(quote.fareFor('Senior Citizen'), 59.25);
      expect(quote.fareFor('PWD'), 59.25);
      expect(quote.toFareQuote().fares.keys.toSet(), {
        'Regular',
        'Student',
        'Senior Citizen',
        'PWD',
      });
      expect(quote.toFareQuote().fareFor('Regular'), 74);
      expect(quote.toFareQuote().fareFor('Student'), 59.25);
      expect(quote.toFareQuote().fareFor('Senior Citizen'), 59.25);
      expect(quote.toFareQuote().fareFor('PWD'), 59.25);
    });

    test('San Pablo to Santa Cruz supports the reverse direction', () {
      final quote = repository.quoteForFareGuideStops(
        originLocationId: 'san-pablo',
        destinationLocationId: 'santa-cruz',
        boardingKilometer: 0,
        destinationKilometer: 34,
      );

      expect(quote, isNotNull);
      expect(quote!.boardingStop.name, 'SAN PABLO CITY');
      expect(quote.destinationStop.name, 'STA CRUZ');
      expect(quote.distanceKm, 34);
      expect(quote.regularFare, 74);
      expect(quote.discountedFare, 59.25);
    });

    test('both directions retain every printed marker and exact fare row', () {
      for (final guide in ltfrbFareGuides) {
        expect(guide.stops, hasLength(35));
        for (var kilometer = 0; kilometer <= 34; kilometer++) {
          final stop = guide.stops[kilometer];
          final succeedingKm = (kilometer - 4).clamp(0, 1000);
          final regular = 14 + succeedingKm * 2;
          final discounted = ((regular * 0.8) / 0.25).round() * 0.25;

          expect(stop.kilometer, kilometer);
          expect(stop.regularFare, regular,
              reason: '${guide.id} km $kilometer');
          expect(stop.discountedFare, discounted,
              reason: '${guide.id} km $kilometer');
        }
      }
    });

    test('intermediate segments use the guide add-on rules and minimum fares',
        () {
      final minimum = repository.quoteForFareGuideStops(
        originLocationId: 'santa-cruz',
        destinationLocationId: 'san-pablo',
        boardingKilometer: 0,
        destinationKilometer: 3,
      );
      final segment = repository.quoteForFareGuideStops(
        originLocationId: 'santa-cruz',
        destinationLocationId: 'san-pablo',
        boardingKilometer: 10,
        destinationKilometer: 15,
      );

      expect(minimum!.distanceKm, 3);
      expect(minimum.regularFare, 14);
      expect(minimum.discountedFare, 11.25);
      expect(segment!.distanceKm, 5);
      expect(segment.regularFare, 16);
      expect(segment.discountedFare, 12.75);
    });

    test('guide is not applied to unrelated routes or reverse stop order', () {
      expect(
        repository.quoteForFareGuideStops(
          originLocationId: 'bay',
          destinationLocationId: 'santa-cruz',
          boardingKilometer: 0,
          destinationKilometer: 34,
        ),
        isNull,
      );
      expect(
        repository.quoteForFareGuideStops(
          originLocationId: 'santa-cruz',
          destinationLocationId: 'san-pablo',
          boardingKilometer: 20,
          destinationKilometer: 10,
        ),
        isNull,
      );
    });
  });
}
