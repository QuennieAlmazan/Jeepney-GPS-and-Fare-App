import 'package:jeepfare/route_fare.dart';
import 'package:jeepfare/ltfrb_fare_guides.dart' as guides;

/// Fare repository boundary. UI code requests a quote; general rules,
/// operator records, and stop-level LTFRB guides remain in data files.
class FareRepository {
  const FareRepository({
    this.routeFareRecords = RouteFareService.verifiedRecords,
  });

  final List<RouteFareRecord> routeFareRecords;

  guides.FareGuideQuote? quoteForFareGuideStops({
    required String originLocationId,
    required String destinationLocationId,
    required int boardingKilometer,
    required int destinationKilometer,
  }) =>
      guides.quoteForFareGuideStops(
        originLocationId: originLocationId,
        destinationLocationId: destinationLocationId,
        boardingKilometer: boardingKilometer,
        destinationKilometer: destinationKilometer,
      );

  FareQuote quoteForRoute({
    required String originLocationId,
    required String destinationLocationId,
    required String routeId,
    required double distanceKm,
    required JeepneyType jeepneyType,
  }) {
    final matrix = RouteFareService.recordFor(
      originLocationId,
      destinationLocationId,
      jeepneyType,
      records: routeFareRecords,
    );
    if (matrix != null && matrix.hasAllPassengerFares) {
      return FareQuote(
        originLocationId: originLocationId,
        destinationLocationId: destinationLocationId,
        jeepneyType: jeepneyType,
        routeId: matrix.routeId,
        distanceKm: matrix.distanceKm ?? distanceKm,
        fares: Map.unmodifiable({
          for (final entry in matrix.passengerFares.entries)
            entry.key: entry.value!,
        }),
        verification: matrix.verification,
        effectiveFrom: matrix.effectiveFrom,
        source: matrix.fareSource,
      );
    }

    final rule = generalJeepneyFareRules[jeepneyType]!;
    final incompleteMatrixNote = matrix == null
        ? ''
        : ' Verified route matrix is incomplete; confirm the posted operator fare.';
    return FareQuote(
      originLocationId: originLocationId,
      destinationLocationId: destinationLocationId,
      jeepneyType: jeepneyType,
      routeId: routeId,
      distanceKm: distanceKm,
      fares: rule.calculate(distanceKm),
      verification: FareVerification.unverified,
      effectiveFrom: DateTime.parse(rule.effectiveFrom),
      source:
          '${rule.source} effective ${rule.effectiveFrom}; Laguna trip estimate calculated from the Geoapify road distance. No route-specific LTFRB fare matrix is loaded for this route.$incompleteMatrixNote',
    );
  }

  /// One placeholder per directed municipal pair and jeepney type. No amounts
  /// or operator routes are fabricated while waiting for verified matrices.
  List<RouteFareRecord> recordsForSupportedLocations(
    Iterable<String> locationIds,
  ) {
    final ids = locationIds.toList(growable: false);
    final records = <RouteFareRecord>[];
    for (final origin in ids) {
      for (final destination in ids) {
        if (origin == destination) continue;
        for (final type in JeepneyType.values) {
          final routeId = 'route-pending:$origin:$destination:${type.name}';
          records.add(RouteFareRecord(
            id: '$routeId-unverified',
            originLocationId: origin,
            destinationLocationId: destination,
            jeepneyType: type,
            routeId: routeId,
            distanceKm: null,
            verification: FareVerification.unverified,
            effectiveFrom: DateTime(2026, 9, 28),
            fareSource: 'No verified operator fare matrix loaded',
          ));
        }
      }
    }
    return List.unmodifiable(records);
  }
}
