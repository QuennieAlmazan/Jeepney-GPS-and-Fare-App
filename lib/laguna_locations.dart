/// Searchable Laguna municipality and city seeds.
/// Coordinates are deliberately null until confirmed using Geoapify; the
/// application must resolve a selected entry through the geocoder before use.
class LagunaLocation {
  const LagunaLocation({
    required this.id,
    required this.municipality,
    required this.province,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String municipality;
  final String province;
  final double? latitude;
  final double? longitude;

  String get displayName => '$municipality, $province';
  bool get hasVerifiedCoordinates => latitude != null && longitude != null;
}

/// Extend this catalog by adding named places. Do not add guessed coordinates.
const lagunaLocations = <LagunaLocation>[
  LagunaLocation(id: 'bay', municipality: 'Bay', province: 'Laguna'),
  LagunaLocation(
      id: 'santa-cruz', municipality: 'Santa Cruz', province: 'Laguna'),
  LagunaLocation(id: 'pila', municipality: 'Pila', province: 'Laguna'),
  LagunaLocation(id: 'victoria', municipality: 'Victoria', province: 'Laguna'),
  LagunaLocation(id: 'calauan', municipality: 'Calauan', province: 'Laguna'),
  LagunaLocation(
      id: 'los-banos', municipality: 'Los Baños', province: 'Laguna'),
  LagunaLocation(id: 'calamba', municipality: 'Calamba', province: 'Laguna'),
  LagunaLocation(
      id: 'san-pablo', municipality: 'San Pablo', province: 'Laguna'),
  LagunaLocation(
      id: 'nagcarlan', municipality: 'Nagcarlan', province: 'Laguna'),
  LagunaLocation(id: 'liliw', municipality: 'Liliw', province: 'Laguna'),
  LagunaLocation(id: 'majayjay', municipality: 'Majayjay', province: 'Laguna'),
  LagunaLocation(
      id: 'pagsanjan', municipality: 'Pagsanjan', province: 'Laguna'),
  LagunaLocation(id: 'cavinti', municipality: 'Cavinti', province: 'Laguna'),
  LagunaLocation(
      id: 'magdalena', municipality: 'Magdalena', province: 'Laguna'),
  LagunaLocation(id: 'lumban', municipality: 'Lumban', province: 'Laguna'),
  LagunaLocation(id: 'paete', municipality: 'Paete', province: 'Laguna'),
  LagunaLocation(id: 'pakil', municipality: 'Pakil', province: 'Laguna'),
  LagunaLocation(id: 'pangil', municipality: 'Pangil', province: 'Laguna'),
  LagunaLocation(id: 'siniloan', municipality: 'Siniloan', province: 'Laguna'),
  LagunaLocation(id: 'famy', municipality: 'Famy', province: 'Laguna'),
  LagunaLocation(id: 'mabitac', municipality: 'Mabitac', province: 'Laguna'),
  LagunaLocation(id: 'luisiana', municipality: 'Luisiana', province: 'Laguna'),
  LagunaLocation(id: 'rizal', municipality: 'Rizal', province: 'Laguna'),
  LagunaLocation(id: 'alaminos', municipality: 'Alaminos', province: 'Laguna'),
  LagunaLocation(id: 'binan', municipality: 'Biñan', province: 'Laguna'),
  LagunaLocation(id: 'cabuyao', municipality: 'Cabuyao', province: 'Laguna'),
  LagunaLocation(
      id: 'san-pedro', municipality: 'San Pedro', province: 'Laguna'),
  LagunaLocation(
      id: 'santa-rosa', municipality: 'Santa Rosa', province: 'Laguna'),
];
