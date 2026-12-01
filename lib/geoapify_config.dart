/// Geoapify key supplied at build time for Flutter Android and Web.
/// Client builds include this key. Use Geoapify restrictions appropriate to each platform.
///
/// VS Code launch and task configurations load the ignored `.env.local` file
/// as Dart defines. Direct `flutter run` commands must pass the define too.
// Pass the public, restricted Geoapify key at build/run time with
// --dart-define=GEOAPIFY_API_KEY=... . Never put the key itself in source.
const geoapifyApiKey = String.fromEnvironment('GEOAPIFY_API_KEY');

const geoapifyGeocodingEndpoint = 'https://api.geoapify.com/v1/geocode/search';
const geoapifyReverseGeocodingEndpoint =
    'https://api.geoapify.com/v1/geocode/reverse';
const geoapifyRoutingEndpoint = 'https://api.geoapify.com/v1/routing';
// Broad prefilter rectangle around Laguna, Philippines. Search results are
// further restricted by Geoapify's returned county and country fields.
const lagunaGeocodingBounds = 'rect:120.20,13.60,122.05,15.20';
const lagunaMapCenterLatitude = 14.20;
const lagunaMapCenterLongitude = 121.35;
const geoapifyTileTemplate =
    'https://maps.geoapify.com/v1/tile/osm-carto/{z}/{x}/{y}.png?apiKey=$geoapifyApiKey';
