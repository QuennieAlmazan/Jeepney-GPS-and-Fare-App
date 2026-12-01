# JeepFare iPhone/iPad PWA

The existing website stays at `/`, the APK download stays at `/download`, and the Flutter web app is served at `/app/`. Android APK code, signing and Supabase Storage are unchanged. This is a web app, not an App Store release.

## Local production build (PowerShell)

```powershell
Set-Location 'C:\Jeepney GPS and Fare App'
npm ci
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/prepare_dart_defines.ps1
node scripts/build_pwa.mjs
flutter.bat analyze
flutter.bat test
```

Flutter 3.41.4 is the pinned Vercel SDK. The build script runs `flutter pub get`, `flutter build web --release --base-href=/app/ --pwa-strategy=none --no-wasm-dry-run --no-web-resources-cdn --dart-define-from-file=.dart_defines.json`, then the existing Vite build and copies the Flutter output into `dist/app`. Do not deploy `build/web` alone: it would omit the existing website and download page.

Local `.env.local` and `.dart_defines.json` are ignored. Never commit these files. In Vercel Project Settings → Environment Variables, configure:

- `GEOAPIFY_API_KEY`: public client key with Geocoding, Reverse Geocoding, Routing and Maps enabled. Allow the production origin `https://jeepfare.vercel.app` and intended preview origins in the key's website restrictions. Android restrictions must continue to allow the Android app; use a separate web key if needed. If omitted, deployment still succeeds but Geoapify features show an in-app configuration message until the variable is added.
- `SUPABASE_URL` and `SUPABASE_ANON_KEY`: the project's public client configuration, if authenticated/history features are used. Never supply a service-role or secret key.

Client keys are visible in browser bundles by design. Supabase authorization must continue to use RLS. If using OAuth or email callback authentication, add the actual web callback URL to Supabase Authentication's redirect allowlist without removing Android redirects.

## Review and push to GitHub

```powershell
git diff --check
git status --short
git diff
git add .gitattributes lib/main.dart public/download/index.html web/index.html web/manifest.webmanifest web/pwa.js web/sw.js web/icons web/splash scripts/build_pwa.mjs scripts/vercel_build.sh scripts/pwa.test.mjs test/pwa_layout_test.dart vercel.json PWA_DEPLOYMENT.md
git commit -m "Add JeepFare iPhone and iPad PWA"
git push origin main
```

Review the staged diff before committing, particularly if there are other local changes. These commands are instructions; no automatic commit or push is performed.

## Vercel deployment

Link the existing GitHub repository to the existing JeepFare Vercel project. Set Framework Preset to **Other** and leave Root Directory at the repository root. `vercel.json` specifies `bash scripts/vercel_build.sh` and output directory `dist`; remove any dashboard override that still builds only Vite. The script downloads the pinned Flutter SDK in the Vercel build environment. Configure the variables above, then push or Redeploy. No paid Apple account is required.

Alternatively deploy the source using the Vercel CLI (the build runs on Vercel):

```powershell
npx vercel login
npx vercel link
npx vercel --prod
```

Select the existing JeepFare project when linking. Configure the production environment variables first. This uploads source and runs the Linux build remotely, so Windows does not need Bash. Do not deploy `dist` using a different project configuration.

## Install and validate on real Apple devices

1. Open `https://jeepfare.vercel.app/download` in Safari. Android APK download and iPhone/iPad web app instructions should both be available on desktop; iPhone must not offer an APK.
2. Tap **Open JeepFare for iPhone / iPad**. In Safari choose Share → Add to Home Screen; enable Open as Web App if offered, then Add.
3. Launch the Home Screen icon. Confirm JeepFare branding and standalone layout in portrait/landscape on iPhone and iPad. Explicit splash images cover common screen sizes; other sizes use the branding/loading shell and OS fallback.
4. Tap Use my current location and allow location. Enable iOS Location Services and Safari website location access if blocked. Search two Laguna places, load the map, calculate a route and inspect the fare estimate. Verify history survives relaunch and account history remains scoped to the user.
5. Deny location once and check the error; manual place search must remain available. Test a poor connection and an expired/blocked Geoapify key. API requests require internet.
6. Load the app online, visit its screens, then enable airplane mode and reopen. The service worker precaches the bundled Flutter shell, engine and assets after the first successful online installation. Keep the app open online until the service worker has finished installing. First-ever use and unseen resources are not guaranteed offline. Maps, Geoapify results, new routes and remote history are not available offline. iOS can evict caches and suspend background GPS; this does not provide native background tracking.
7. Recheck Android's unchanged official Supabase APK download and existing QR codes. Upload a new APK separately only if you intend to change the Android release.

The worker is restricted to `/app/`, never caches Supabase or Geoapify traffic, and uses a release hash for cache versions. It does not control `/download`. Updates activate after old app windows close; reopen online to refresh assets. HTTPS is provided by Vercel.

Automated web builds and tests do not replace the real Safari GPS, installation and layout checklist above.
