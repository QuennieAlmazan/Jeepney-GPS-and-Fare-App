# JeepFARE Flutter implementation status

## Geoapify integration

- Geoapify is the map tile provider (`osm-carto` raster tiles) for the interactive trip map. The map supports pan, zoom, route markers, current location, and camera fitting to the returned route geometry.
- Place search uses Geoapify Geocoding (`/v1/geocode/search`), debounces requests, caches recent queries, applies a Laguna rectangle plus Philippines filter, and accepts only results whose Geoapify county or state is Laguna and country code is `ph`. Bay, Laguna and Santa Cruz, Laguna are search shortcuts, not preselected locations.
- Route lookup requests Geoapify `mode=transit` first. When transit returns no route or is unavailable, it requests `mode=drive` and clearly labels that result a road preview. GeoJSON route lines, distance, time, legs, and available instructions are parsed.
- API keys come from `--dart-define=GEOAPIFY_API_KEY=...`; Flutter Web requests expose the key in the browser. Restrict it to the needed Geoapify APIs and permitted web referrers/origins. Never commit a real key.
- Local development can load `GEOAPIFY_API_KEY` from the ignored `.env.local` with `powershell.exe -ExecutionPolicy Bypass -File .\scripts\run_jeepfare.ps1 -Device chrome`. The key remains out of tracked source, but is visible in browser requests.
- Geoapify and OpenStreetMap attribution is shown over the map. Geoapify documentation says the `osm-carto` tile style requires Geoapify and OSM attribution.

## Jeepney data and fares

- Geoapify transit directions are not a verified JeepFARE route. No route/operator/stop dataset is configured, so the application does not claim a jeepney route match.
- Laguna search catalog includes 28 municipalities/cities. Coordinates are resolved from Geoapify when the commuter selects a search result; the catalog intentionally contains no guessed coordinates.
- The general fare policies effective 2026-09-28 are centralized by jeepney type: traditional ₱14 for the first 4 km plus ₱2.00 per succeeding kilometer; modernized ₱17 plus ₱2.40 per succeeding kilometer. Student, senior citizen, and PWD receive 20% off. Estimates round to the nearest ₱0.25 denomination.
- The route fare panel displays all four passenger category amounts immediately after route loading and offers a Traditional / Modernized selector. Quotes recalculate when the route or vehicle type changes. Bay–Santa Cruz estimates use the returned Geoapify route distance and are labeled estimates, not verified jeepney fares.
- A complete verified operator-specific route record takes priority over general-rate estimates. Development samples remain isolated and never become live fares. No verified operator fare matrix is currently loaded for Bay–Santa Cruz or other Laguna routes.
- The local fare repository emits one unverified placeholder record for each directed pair and vehicle type across 28 supported locations (28 × 27 × 2 = 1,512 placeholders); these are not actual routes and contain no fares. SQL seeds nullable passenger fare rows for those placeholders.
- `database/supabase_schema.sql` now includes editable `general_fare_policies` and route-specific `fare_rules`. Supabase remains unconfigured because no project URL or public anon key was supplied; the app uses the central Dart fare configuration until a connected database adapter is configured. There is no authenticated administrator editing workflow yet.

## GPS tracking

- `geolocator` requests permission, checks location services and obtains a real device/browser fix. It filters accuracy above 60 m, updates an actual blue current-device marker from a position stream (10 m movement filter), and reports denied permission, unavailable services, timeout, poor accuracy and interrupted signal.
- Trip progress can be started from a Geoapify-returned route. GPS fixes are projected onto the returned line; jumps, low accuracy, jitter and backward progress are filtered. Remaining distance and a 1 km approach state are estimated. The feature tracks the passenger device only, not the jeepney vehicle. Remaining travel time is not estimated without route progress speed/history data.
- Browser geolocation requires browser permission and HTTPS or localhost. This repository has no Android or iOS runner folders, so native permission manifests are not present to update.

## Validation limits

- `flutter pub get` completed successfully; no dependency changes were needed.
- `dart format lib` formatted all Dart files successfully (the Dart CLI then printed an unrelated telemetry-session permission error while trying to touch a read-only file under the user's profile).
- Flutter analyzer: `No issues found!`.
- The local launcher started Flutter Web in Chrome and connected the Dart VM debug service.
- Laguna-bounded Geocoding returned Bay, Laguna; Reverse Geocoding at Bay returned Bay/Laguna, Philippines; and an `osm-carto` tile over Bay returned HTTP 200.
- Drive routing between Bay (14.1809859, 121.284764) and Santa Cruz (14.2818168, 121.4148892) returned HTTP 200, route geometry, 21.194 km, and about 32.7 minutes.
- Transit for Bay–Santa Cruz returned HTTP 400: `Cannot reach destination - too far from a transit stop`. `approximated_transit` returned `No path could be found`. The UI falls back to a clearly labeled road preview; this is not a verified jeepney route.
- A Places API test over a small Bay area rectangle returned 15 results. The current app has no nearby-places screen, so those results are not displayed.
- A London search returned similar-name places in other Philippine provinces; the county/state and country checks rejected those results.

## Run

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\scripts\run_jeepfare.ps1 -Device chrome
```

Because this is a browser application, the key is visible in network requests and must be restricted by HTTP referrer/origin and enabled API access in Geoapify.



