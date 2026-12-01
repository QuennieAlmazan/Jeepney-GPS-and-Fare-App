class Place {
  const Place({
    required this.id,
    required this.label,
    required this.lat,
    required this.lon,
    this.municipality = '',
    this.county = '',
    this.state = '',
    this.countryCode = '',
  });

  final int id;
  final String label;
  final String lat;
  final String lon;
  final String municipality;
  final String county;
  final String state;
  final String countryCode;

  bool get isLagunaPlace =>
      countryCode.toLowerCase() == 'ph' &&
      (county.toLowerCase() == 'laguna' || state.toLowerCase() == 'laguna');

  factory Place.fromJson(Map<String, dynamic> json) => Place(
        id: int.tryParse((json['place_id'] ?? '').toString()) ??
            _stableId(json['place_id'] ?? json['formatted'] ?? ''),
        label: (json['formatted'] ?? json['display_name'] ?? '').toString(),
        lat: (json['lat'] ?? '').toString(),
        lon: (json['lon'] ?? '').toString(),
        municipality: (json['city'] ??
                json['municipality'] ??
                json['town'] ??
                json['village'] ??
                '')
            .toString(),
        county: (json['county'] ?? '').toString(),
        state: (json['state'] ?? '').toString(),
        countryCode: (json['country_code'] ?? '').toString(),
      );

  static int _stableId(Object value) => value.toString().hashCode & 0x7fffffff;
}
