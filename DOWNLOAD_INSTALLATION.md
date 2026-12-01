# JeepFare downloads

The Profile card keeps its existing layout and uses qr_flutter, url_launcher and share_plus already in pubspec.yaml. The QR and shared text contain the landing page URL. Download opens the platform-specific distribution URL. No installation is simulated or silently performed.

## Configure and build

Add these public values to `.env.local` (or process environment):

```
JEEFFARE_DOWNLOAD_PAGE_URL=
JEEFFARE_ANDROID_APK_URL=
JEEFFARE_IOS_URL=
```

Fill the first with your actual public HTTPS landing page address (the Vercel setup below serves it at `/`). Fill the second with the actual public HTTPS URL serving the release APK. The optional third must be your actual App Store or TestFlight link. Leave it empty until iOS distribution exists. Do not use local IP addresses, file paths or sample links.

Keep existing GEOAPIFY_API_KEY and optional SUPABASE_URL/SUPABASE_ANON_KEY settings. Only the explicit public download fields are written into the landing-page manifest. Never use a Supabase service role key in the client.

Run from the repository root:

```
powershell -ExecutionPolicy Bypass -File scripts/build_jeepfare_apk.ps1
```

This uses the existing Android release signing configuration, builds `build/app/outputs/flutter-apk/app-release.apk`, copies the actual artifact to `public/downloads/laguna-go.apk`, and prepares `public/download/release.json` and its matching PNG QR. PNG generation requires Python's `qrcode` and Pillow packages. Flutter itself generates the Profile QR without Python. Use `scripts/run_jeepfare.ps1` for development with the same configuration. URL changes require restarting/rebuilding Flutter because Dart defines are compile-time configuration.

## Upload

On your public HTTPS static host, upload the **contents** of `public/download/` into `/download/`, including index.html, install.js, platform.js, release.json, logo and generated QR PNG. Upload `public/downloads/laguna-go.apk` into `/downloads/laguna-go.apk`. Set the two URL values to those real addresses before building. Retaining the existing APK filename preserves existing download links.

Alternatively upload the APK to an existing **public** Supabase Storage bucket named `app-releases`, object `jeepfare/jeepfare-latest.apk`, using the Supabase dashboard. Copy its public object URL into JEEFFARE_ANDROID_APK_URL. No Storage credentials belong in the landing page. Keep the landing page on your HTTPS static host. Configure APK responses as `application/vnd.android.package-archive` and preferably `Content-Disposition: attachment; filename="JeepFare.apk"`.

After each release, overwrite the APK object with the newly built signed APK and re-upload release.json and generated QR. Configure release.json and the stable APK URL with Cache-Control: no-cache (or purge the host/CDN cache). Preserve the signing key and increment pubspec's version build number for upgrades. Publishing and uploading are still required; this repository does not contain your hosting credentials or chosen public URLs.

## Verify

Run `flutter test` and `node --test scripts/download_platform.test.mjs`.

On a real Android phone, scan the Profile QR using Camera, confirm the public landing page, download the APK, open Downloads, approve the browser's installation permission if prompted, tap Install and open JeepFare. The landing page exposes Open JeepFare after a download click on Android; compatible browsers launch the registered jeepfare://open deep link. The page cannot detect whether installation actually completed.

On iPhone and iPad, scan the same QR and confirm only App Store/TestFlight is offered, or ?iOS version coming soon? when its URL is empty. Test Profile Download and Share on both platforms, cancel sharing, and retry. With empty/invalid URLs, QR/Share and Download independently disable as appropriate. Verify a changed page URL produces a changed QR after rebuild. Test offline landing-page load and a failed APK download; browser download errors are reported by the browser, since cross-origin downloads cannot be reliably monitored by this static page.

## Planned deployment: Supabase Storage + Vercel

1. Build the APK with the command above. Initial empty URLs intentionally keep Profile download/QR/share disabled. Do not distribute that initial APK as the final configured app.
2. In Supabase Dashboard, select your existing project, then Storage ? New bucket. Name it `app-releases`, enable Public, and create it. Set the permitted file size above the actual APK size in bucket/project settings; if your plan's maximum is smaller, use a smaller release artifact or a plan supporting the actual size. Public download does not require public upload permissions.
3. Open the bucket, create a `jeepfare` folder and upload `build/app/outputs/flutter-apk/app-release.apk`, naming the object `jeepfare-latest.apk`. Select the file and copy its public URL (not a temporary signed URL). Test it in a signed-out browser. Use MIME type `application/vnd.android.package-archive` if the dashboard permits setting it.
4. Commit this project to your own Git repository and import it as a new Vercel project. Set **Root Directory** to `public/download`, **Framework Preset** to **Other**, leave Build and Install commands empty, and set **Output Directory** to `.`. The included `public/download/vercel.json` supplies these static settings. Deploy. Only the landing-page files are deployed; the APK stays in Supabase.
5. Open Vercel's assigned production HTTPS URL at `/` (this setup serves the landing page at the domain root, not `/download/`). Ensure production deployment protection permits public visits. Copy the stable production address including its trailing slash; avoid temporary preview deployment addresses.
6. Put the actual Vercel production address in `.env.local` as `JEEFFARE_DOWNLOAD_PAGE_URL`, and the copied Supabase public APK URL as `JEEFFARE_ANDROID_APK_URL`. Leave `JEEFFARE_IOS_URL` empty. These are Flutter build inputs; Vercel environment variables alone do not modify a static release.json.
7. Run the APK build script again. It embeds the actual URLs in Flutter, generates a genuine PNG QR for the actual landing page, and writes only public URL settings to release.json. Re-upload the newly built APK to the same Supabase object, replacing the initial upload. Keep the same signing key.
8. Commit and deploy the updated `public/download/release.json` and `jeepfare-qr.png` to Vercel. Leave `.env.local`, `.dart_defines.json` and signing keys uncommitted. Check production release.json contains the correct public URLs.
9. Scan the QR on Android and iPhone. Android should offer the real APK and installation instructions; iPhone should display ?iOS version coming soon? and no APK button. Test the Profile Download and Share actions using the newly configured build.

The existing PNG in the repository is never displayed until release.json records its matching configured URL. With empty configuration the application does not generate a QR, and the landing page does not expose a download link.

References: [Vercel static build settings](https://vercel.com/docs/builds/configure-a-build), [Vercel JSON configuration](https://vercel.com/docs/project-configuration/vercel-json), [Supabase public downloads](https://supabase.com/docs/guides/storage/serving/downloads), [Supabase bucket access](https://supabase.com/docs/guides/storage/buckets/fundamentals).

## Geoapify fix for the downloadable Android APK

The installed APK's "Geoapify is not configured" error means that APK was built without GEOAPIFY_API_KEY. Changing Vercel environment variables or the landing page cannot fix an APK already installed on a phone.

1. Keep your valid GEOAPIFY_API_KEY in ignored `.env.local` (or the process environment). Never paste it into HTML or commit it.
2. Build with the configured script:

```
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build_jeepfare_split_apks.ps1
```

3. Use `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. The script verifies the configured key is inside every generated APK before marking it ready. Do not use an old APK from a previous directory. Direct `flutter build apk` without Dart defines produces an unconfigured app.
4. In Supabase Dashboard, open Storage -> jeepfare-downloads, then replace `app-arm64-v8a-release.apk` with this newly generated file. Keep the same object name and public bucket. Set a short cache lifetime or invalidate the cached object if available. No database or RLS changes are needed.
5. Download the file again from the existing JeepFare page and install it as an update. The corrected release is version 1.0.1+2. Keep the current signing key so Android can update the existing app while retaining data. Do not uninstall just to apply this update.
6. Open the updated app and search Bay, Laguna, then Calauan, Laguna. Check route geometry and map tiles; separately test location permission/GPS outdoors if needed.

The verification script can also be run manually:

```
python scripts/verify_geoapify_apk.py build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

It reports only whether the expected key is embedded, never its value. If Geoapify later returns 401/403 instead of "not configured", review the key's API permissions and platform restrictions in the Geoapify dashboard. A native APK does not make its requests from the Vercel website origin.
