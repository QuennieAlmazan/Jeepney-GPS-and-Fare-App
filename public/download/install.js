import { distribution } from './platform.js';
const el = id => document.getElementById(id);
const detected = distribution({}, navigator);
if (detected.ios) {
  el('install-heading').textContent = 'Install on iOS';
  el('install-steps').textContent = 'Loading iOS installation information...';
  el('download-heading').textContent = 'Get JeepFare for iOS';
}
el('download-error').textContent = 'Loading installation information...';
try {
  const response = await fetch('./release.json', { cache: 'no-store', signal: AbortSignal.timeout(15000) });
  if (!response.ok) throw new Error('Release configuration unavailable');
  const info = await response.json();
  const state = distribution(info, navigator);
  el('version').textContent = `JeepFare - Version ${info.version || 'unavailable'}`;
  el('download-heading').textContent = state.ios ? 'Get JeepFare for iOS' : 'Get JeepFare for Android';
  el('download-description').textContent = state.ios ? 'Install using the App Store or TestFlight.' : 'Download the latest release APK, then follow the steps below.';
  el('download-error').textContent = state.error;
  el('ios-coming').hidden = !state.ios || !!state.url;
  if (state.url) {
    const button = el('download-button');
    button.href = state.url;
    button.hidden = false;
    button.removeAttribute('aria-disabled');
    button.textContent = state.ios ? 'Install JeepFare for iOS' : 'Download JeepFare APK';
    button.addEventListener('click', () => {
      el('download-error').textContent = state.ios ? 'Follow the store instructions to install.' : 'Check your browser downloads. Open the APK, then tap Install. If the download fails, check your connection and try again.';
      el('open-app').hidden = !state.android;
    });
  }
  if (state.ios) {
    el('install-heading').textContent = 'Install on iOS';
    el('install-steps').textContent = state.url ? 'Open the installation link above and follow the App Store or TestFlight instructions. Android APKs cannot be installed on iPhone.' : 'iOS version coming soon';
  }
  // Never display an old QR for a different configured page.
  if (info.qrPageUrl && info.qrPageUrl === info.JEEFFARE_DOWNLOAD_PAGE_URL) {
    el('qr').src = './jeepfare-qr.png';
    el('qr').hidden = false;
    el('qr-pending').hidden = true;
    el('save-qr').hidden = false;
  }
} catch (error) {
  el('download-error').textContent = 'Could not load installation information. Check your connection and reload this page.';
}
