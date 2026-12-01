# Laguna GO Android release and downloads

The static download page is at `public/download/index.html`; Vite copies it to `dist/download/`. The release APK is copied to `public/downloads/laguna-go.apk`, so the landing page button downloads the file from the same public host. No localhost URL is used.

## Build the release APK

From PowerShell at the project root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_android_release.ps1
```

The script reads `GEOAPIFY_API_KEY` from the process environment first, then `.env.local`, matching `scripts/run_jeepfare.ps1`. It requires a nonempty key and passes it as `--dart-define=GEOAPIFY_API_KEY=...` to `flutter build apk --release`. It then copies the release APK to `public/downloads/laguna-go.apk` and updates the version and file size on the download page. Keep `.env.local` private; it is ignored by Git.

## Set up the public page and QR

Deploy the Vite static site output (`dist/`) to a public HTTPS static host. The download page is `/download/`; the APK is `/downloads/laguna-go.apk`. After the host has assigned the final URL, generate a QR code that points to the page (not directly to a localhost address):

```powershell
python scripts\generate_download_qr.py https://YOUR-PUBLIC-HOST/download/
```

The script writes `public/download/qr.svg`. Rebuild the Vite site and redeploy so the page, QR, and APK are published together. Scan the deployed QR with another phone to open the public download page.

## Releasing an update

1. Increment `version` in `pubspec.yaml`, for example `1.0.0+1` to `1.0.1+2` (the number after `+` is Android's version code and must always increase).
2. Run `.\scripts\build_android_release.ps1` again. If the public page URL changed, include it: `.\scripts\build_android_release.ps1 -PublicUrl https://YOUR-PUBLIC-HOST/download/`.
3. Build and deploy the Vite site so the updated APK, version, and QR are published.

Keep the same Android signing key for every release. The default Flutter release build is suitable for direct APK installation during setup; for a long-lived public app, configure a private upload/release keystore and keep its passwords outside source control before distributing the first production build. Android will reject an update signed with a different key over an already installed app.

The repository has no hosting target configured. A public HTTPS domain or hosting account must be selected before the QR can be generated with a real, publicly reachable URL.
