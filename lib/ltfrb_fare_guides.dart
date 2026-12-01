import 'route_fare.dart';

/// A printed stop and fare row from one directed LTFRB route guide.
class FareGuideStop {
  const FareGuideStop({
    required this.kilometer,
    required this.name,
    required this.regularFare,
    required this.discountedFare,
  });

  final int kilometer;
  final String name;
  final double regularFare;
  final double discountedFare;
}

/// Structured transcription of one official route guide. Add further guides
/// here without putting operator stop data in widgets.
class LtfrbFareGuide {
  const LtfrbFareGuide({
    required this.id,
    required this.originLocationId,
    required this.destinationLocationId,
    required this.originName,
    required this.destinationName,
    required this.plateNumber,
    required this.effectiveFrom,
    required this.distanceKm,
    required this.discountPercent,
    required this.minimumFare,
    required this.discountedMinimumFare,
    required this.succeedingFarePerKm,
    required this.discountedSucceedingFarePerKm,
    required this.includedDistanceKm,
    required this.fareRoundingIncrement,
    required this.stops,
  });

  final String id;
  final String originLocationId;
  final String destinationLocationId;
  final String originName;
  final String destinationName;
  final String plateNumber;
  final DateTime effectiveFrom;
  final int distanceKm;
  final int discountPercent;
  final double minimumFare;
  final double discountedMinimumFare;
  final double succeedingFarePerKm;
  final double discountedSucceedingFarePerKm;
  final int includedDistanceKm;
  final double fareRoundingIncrement;
  final List<FareGuideStop> stops;

  bool matches(String originId, String destinationId) =>
      originLocationId == originId && destinationLocationId == destinationId;
}

const _regularFares = <double>[
  14,
  14,
  14,
  14,
  14,
  16,
  18,
  20,
  22,
  24,
  26,
  28,
  30,
  32,
  34,
  36,
  38,
  40,
  42,
  44,
  46,
  48,
  50,
  52,
  54,
  56,
  58,
  60,
  62,
  64,
  66,
  68,
  70,
  72,
  74,
];

const _discountedFares = <double>[
  11.25,
  11.25,
  11.25,
  11.25,
  11.25,
  12.75,
  14.50,
  16.00,
  17.50,
  19.25,
  20.75,
  22.50,
  24.00,
  25.50,
  27.25,
  28.75,
  30.50,
  32.00,
  33.50,
  35.25,
  36.75,
  38.50,
  40.00,
  41.50,
  43.25,
  44.75,
  46.50,
  48.00,
  49.50,
  51.25,
  52.75,
  54.50,
  56.00,
  57.50,
  59.25,
];

const _santaCruzToSanPabloStops = <String>[
  'STA CRUZ',
  'Villa Valenzuela',
  'Callios I',
  'Callios II',
  'Bagumbayan',
  'Sambat',
  'Gatid',
  'Duhat I',
  'Duhat II',
  'Pook',
  'Labuin',
  'Pila',
  'San Antonio 1',
  'San Antonio 2',
  'Balite',
  'Banca-Banca',
  'Masapang',
  'Masapang Kanto',
  'Dayap',
  'Curva',
  'Lamot III',
  'Lamot II',
  'Lamot I',
  'Calauan',
  'Balayhangin',
  'Cupang',
  'San Rafael',
  'Imok',
  'San Mateo',
  'Tikew',
  'Maria Magdalena',
  'Wawa',
  'Del Remedio',
  'Sambat',
  'SAN PABLO CITY',
];

const _sanPabloToSantaCruzStops = <String>[
  'SAN PABLO CITY',
  'Sambat',
  'Del Remedio',
  'Wawa',
  'Maria Magdalena',
  'Tikew',
  'San Mateo',
  'Imok',
  'San Rafael',
  'Cupang',
  'Balayhangin',
  'Calauan',
  'Lamot I',
  'Lamot II',
  'Lamot III',
  'Curva',
  'Dayap',
  'Masapang Kanto',
  'Masapang',
  'Banca-Banca',
  'Balite',
  'San Antonio 2',
  'San Antonio 1',
  'Pila',
  'Labuin',
  'Pook',
  'Duhat 2',
  'Duhat 1',
  'Gatid',
  'Sambat',
  'Bagumbayan',
  'Callios II',
  'Callios I',
  'Villa Valenzuela',
  'STA CRUZ',
];

List<FareGuideStop> _makeStops(List<String> names) => List.unmodifiable([
      for (var kilometer = 0; kilometer < names.length; kilometer++)
        FareGuideStop(
          kilometer: kilometer,
          name: names[kilometer],
          regularFare: _regularFares[kilometer],
          discountedFare: _discountedFares[kilometer],
        ),
    ]);

final ltfrbFareGuides = List<LtfrbFareGuide>.unmodifiable([
  LtfrbFareGuide(
    id: 'ltfrb-dvd353-santa-cruz-san-pablo',
    originLocationId: 'santa-cruz',
    destinationLocationId: 'san-pablo',
    originName: 'Santa Cruz, Laguna',
    destinationName: 'San Pablo City, Laguna',
    plateNumber: 'DVD353',
    effectiveFrom: DateTime(2026, 9, 28),
    distanceKm: 34,
    discountPercent: 20,
    minimumFare: 14,
    discountedMinimumFare: 11.25,
    succeedingFarePerKm: 2,
    discountedSucceedingFarePerKm: 1.60,
    includedDistanceKm: 4,
    fareRoundingIncrement: 0.25,
    stops: _makeStops(_santaCruzToSanPabloStops),
  ),
  LtfrbFareGuide(
    id: 'ltfrb-dvd353-san-pablo-santa-cruz',
    originLocationId: 'san-pablo',
    destinationLocationId: 'santa-cruz',
    originName: 'San Pablo City, Laguna',
    destinationName: 'Santa Cruz, Laguna',
    plateNumber: 'DVD353',
    effectiveFrom: DateTime(2026, 9, 28),
    distanceKm: 34,
    discountPercent: 20,
    minimumFare: 14,
    discountedMinimumFare: 11.25,
    succeedingFarePerKm: 2,
    discountedSucceedingFarePerKm: 1.60,
    includedDistanceKm: 4,
    fareRoundingIncrement: 0.25,
    stops: _makeStops(_sanPabloToSantaCruzStops),
  ),
]);

class FareGuideQuote {
  const FareGuideQuote({
    required this.guide,
    required this.boardingStop,
    required this.destinationStop,
    required this.distanceKm,
    required this.regularFare,
    required this.discountedFare,
  });

  final LtfrbFareGuide guide;
  final FareGuideStop boardingStop;
  final FareGuideStop destinationStop;
  final int distanceKm;
  final double regularFare;
  final double discountedFare;

  double fareFor(String passengerType) => switch (passengerType) {
        'Regular' => regularFare,
        'Student' || 'Senior Citizen' || 'PWD' => discountedFare,
        _ => throw ArgumentError.value(passengerType, 'passengerType'),
      };

  FareQuote toFareQuote() => FareQuote(
        originLocationId: guide.originLocationId,
        destinationLocationId: guide.destinationLocationId,
        jeepneyType: JeepneyType.traditional,
        routeId: guide.id,
        distanceKm: distanceKm.toDouble(),
        fares: Map.unmodifiable({
          'Regular': regularFare,
          'Student': discountedFare,
          'Senior Citizen': discountedFare,
          'PWD': discountedFare,
        }),
        verification: FareVerification.verified,
        effectiveFrom: guide.effectiveFrom,
        source: 'LTFRB fare guide, plate ${guide.plateNumber}',
      );
}

FareGuideQuote? quoteForFareGuideStops({
  required String originLocationId,
  required String destinationLocationId,
  required int boardingKilometer,
  required int destinationKilometer,
}) {
  LtfrbFareGuide? guide;
  for (final candidate in ltfrbFareGuides) {
    if (candidate.matches(originLocationId, destinationLocationId)) {
      guide = candidate;
      break;
    }
  }
  if (guide == null ||
      boardingKilometer < 0 ||
      destinationKilometer <= boardingKilometer ||
      destinationKilometer >= guide.stops.length) {
    return null;
  }

  final boarding = guide.stops[boardingKilometer];
  final destination = guide.stops[destinationKilometer];
  final distance = destination.kilometer - boarding.kilometer;
  final succeedingKilometers =
      (distance - guide.includedDistanceKm).clamp(0, double.infinity).ceil();
  final regularFare =
      guide.minimumFare + succeedingKilometers * guide.succeedingFarePerKm;
  final discountedUnrounded = guide.discountedMinimumFare +
      succeedingKilometers * guide.discountedSucceedingFarePerKm;
  final discountedFare =
      (discountedUnrounded / guide.fareRoundingIncrement).round() *
          guide.fareRoundingIncrement;
  return FareGuideQuote(
    guide: guide,
    boardingStop: boarding,
    destinationStop: destination,
    distanceKm: distance,
    regularFare: regularFare,
    discountedFare: discountedFare,
  );
}
