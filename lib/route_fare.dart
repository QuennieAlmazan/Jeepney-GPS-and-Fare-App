/// Jeepney type used for the published general fare rules and route matrices.
enum JeepneyType {
  traditional('Traditional Jeepney', 'Traditional'),
  modernized('Modernized Jeepney', 'Modernized');

  const JeepneyType(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

enum FareVerification { verified, provisional, unverified }

/// Central LTFRB general jeepney fare guide used for Laguna estimates when a
/// route-specific LTFRB/operator matrix is not available. Widgets consume
/// quotes from FareRepository and do not contain fare rates or formulas.
class GeneralFareRule {
  const GeneralFareRule({
    required this.jeepneyType,
    required this.baseFare,
    required this.succeedingKmFare,
    this.baseDistanceKm = 4,
    this.discountPercent = 20,
    this.roundingIncrement = 0.25,
    this.effectiveFrom = '2026-09-28',
    this.source = 'LTFRB General Jeepney Fare Guide',
  });

  final JeepneyType jeepneyType;
  final double baseFare;
  final double succeedingKmFare;
  final double baseDistanceKm;
  final double discountPercent;
  final double roundingIncrement;
  final String effectiveFrom;
  final String source;

  Map<String, double> calculate(double distanceKm) {
    if (!distanceKm.isFinite || distanceKm <= 0) {
      throw ArgumentError.value(distanceKm, 'distanceKm', 'Must be positive');
    }
    // Fare tables charge each commenced kilometer after the included first 4.
    final succeedingKm =
        (distanceKm - baseDistanceKm).clamp(0.0, double.infinity).ceil();
    final regularUnrounded = baseFare + succeedingKm * succeedingKmFare;
    final discountedUnrounded = regularUnrounded * (1 - discountPercent / 100);
    final regular = _roundToIncrement(regularUnrounded, roundingIncrement);
    final discountFare =
        _roundToIncrement(discountedUnrounded, roundingIncrement);
    return Map.unmodifiable({
      'Regular': regular,
      'Student': discountFare,
      'Senior Citizen': discountFare,
      'PWD': discountFare,
    });
  }

  static double _roundToIncrement(double amount, double increment) =>
      (amount / increment).round() * increment;
}

const generalJeepneyFareRules = <JeepneyType, GeneralFareRule>{
  JeepneyType.traditional: GeneralFareRule(
    jeepneyType: JeepneyType.traditional,
    baseFare: 14,
    succeedingKmFare: 2,
  ),
  JeepneyType.modernized: GeneralFareRule(
    jeepneyType: JeepneyType.modernized,
    baseFare: 17,
    succeedingKmFare: 2.4,
  ),
};

/// Operator-specific fare record. It is used only when verified and matched
/// to the exact directed route and jeepney type.
class RouteFareRecord {
  const RouteFareRecord({
    required this.id,
    required this.originLocationId,
    required this.destinationLocationId,
    required this.jeepneyType,
    required this.routeId,
    required this.distanceKm,
    required this.verification,
    required this.effectiveFrom,
    required this.fareSource,
    this.regularFare,
    this.studentFare,
    this.seniorCitizenFare,
    this.pwdFare,
    this.discountPercent,
    this.isDevelopmentSample = false,
  });

  final String id;
  final String originLocationId;
  final String destinationLocationId;
  final JeepneyType jeepneyType;
  final String routeId;
  final double? distanceKm;
  final FareVerification verification;
  final DateTime effectiveFrom;
  final String fareSource;
  final double? regularFare;
  final double? studentFare;
  final double? seniorCitizenFare;
  final double? pwdFare;
  final double? discountPercent;
  final bool isDevelopmentSample;

  bool get isVerified =>
      verification == FareVerification.verified && !isDevelopmentSample;

  bool get hasAllPassengerFares =>
      regularFare != null &&
      studentFare != null &&
      seniorCitizenFare != null &&
      pwdFare != null;

  Map<String, double?> get passengerFares => {
        'Regular': regularFare,
        'Student': studentFare,
        'Senior Citizen': seniorCitizenFare,
        'PWD': pwdFare,
      };

  double? fareFor(String passengerType, {required bool eligibilityConfirmed}) {
    if (!isVerified) return null;
    if (passengerType != 'Regular' && !eligibilityConfirmed) return null;
    return passengerFares[passengerType];
  }
}

/// Fare shown for the selected route and jeepney type. General-rule quotes
/// are explicitly estimates; a matching verified operator matrix takes
/// precedence and carries its own route ID, effective date and source.
class FareQuote {
  const FareQuote({
    required this.originLocationId,
    required this.destinationLocationId,
    required this.jeepneyType,
    required this.routeId,
    required this.distanceKm,
    required this.fares,
    required this.verification,
    required this.effectiveFrom,
    required this.source,
  });

  final String originLocationId;
  final String destinationLocationId;
  final JeepneyType jeepneyType;
  final String routeId;
  final double distanceKm;
  final Map<String, double> fares;
  final FareVerification verification;
  final DateTime effectiveFrom;
  final String source;

  bool get isVerified => verification == FareVerification.verified;
  bool get isEstimate => !isVerified;
  double? fareFor(String category) => fares[category];
}

class RouteFareService {
  const RouteFareService._();

  /// Development samples remain isolated and cannot become production fares.
  static final developmentSamples = <RouteFareRecord>[
    RouteFareRecord(
      id: 'sample-bay-santa-cruz',
      originLocationId: 'bay',
      destinationLocationId: 'santa-cruz',
      jeepneyType: JeepneyType.traditional,
      routeId: 'sample-route-bay-santa-cruz',
      distanceKm: 21.2,
      verification: FareVerification.provisional,
      effectiveFrom: DateTime(2026, 1, 1),
      fareSource: 'Development sample only',
      regularFare: 45,
      studentFare: 40,
      isDevelopmentSample: true,
    ),
  ];

  /// Add whole-route operator records here (or inject through FareRepository).
  /// Stop-level LTFRB guides are kept separately in ltfrb_fare_guides.dart.
  static const verifiedRecords = <RouteFareRecord>[];

  static RouteFareRecord? recordFor(
    String originId,
    String destinationId,
    JeepneyType jeepneyType, {
    Iterable<RouteFareRecord> records = verifiedRecords,
  }) {
    RouteFareRecord? match;
    for (final record in records) {
      if (record.isVerified &&
          record.originLocationId == originId &&
          record.destinationLocationId == destinationId &&
          record.jeepneyType == jeepneyType &&
          !record.effectiveFrom.isAfter(DateTime.now()) &&
          (match == null ||
              record.effectiveFrom.isAfter(match.effectiveFrom))) {
        match = record;
      }
    }
    return match;
  }

  static bool isPairUnverified(
    String originId,
    String destinationId,
    JeepneyType jeepneyType, {
    Iterable<RouteFareRecord> records = verifiedRecords,
  }) =>
      recordFor(originId, destinationId, jeepneyType, records: records) == null;

  static double? fareFor(
    String passengerType, {
    required String originId,
    required String destinationId,
    required JeepneyType jeepneyType,
    bool eligibilityConfirmed = false,
    Iterable<RouteFareRecord> records = verifiedRecords,
  }) =>
      recordFor(originId, destinationId, jeepneyType, records: records)
          ?.fareFor(
        passengerType,
        eligibilityConfirmed: eligibilityConfirmed,
      );
}
