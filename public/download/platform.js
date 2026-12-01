export function publicHttps(value) {
  try {
    const url = new URL(value);
    const host = url.hostname.toLowerCase();
    if (url.protocol !== 'https:' || url.username || url.password || !host.includes('.') || /\.(local|localhost|internal)$/.test(host) || host.includes(':')) return null;
    const parts = host.split('.').map(Number);
    if (parts.length === 4 && parts.every(Number.isInteger)) {
      const [a, b] = parts;
      if (parts.some(p => p > 255) || [0, 10, 127].includes(a) || a >= 224 || (a === 169 && b === 254) || (a === 192 && b === 168) || (a === 172 && b >= 16 && b <= 31) || (a === 100 && b >= 64 && b <= 127)) return null;
    }
    return url.href;
  } catch { return null; }
}
export function distribution(info, device) {
  const ios = /iPad|iPhone|iPod/i.test(device.userAgent) || (device.platform === 'MacIntel' && device.maxTouchPoints > 1);
  const android = !ios && /Android/i.test(device.userAgent);
  const url = publicHttps(ios ? info.JEEFFARE_IOS_URL : info.JEEFFARE_ANDROID_APK_URL);
  return { ios, android, url, error: url || ios ? '' : 'Android download is currently unavailable. Please try again later.' };
}
