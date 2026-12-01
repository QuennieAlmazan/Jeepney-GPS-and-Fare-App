import { test } from 'node:test';
import assert from 'node:assert/strict';
import { distribution, publicHttps } from '../public/download/platform.js';
const info = { JEEFFARE_ANDROID_APK_URL: 'https://download.example.org/app.apk', JEEFFARE_IOS_URL: 'https://testflight.apple.com/join/test' };
test('Android gets APK; iPhone and iPad get iOS distribution only', () => {
 assert.equal(distribution(info, {userAgent:'Android'}).url, info.JEEFFARE_ANDROID_APK_URL);
 for (const device of [{userAgent:'iPhone'}, {userAgent:'Macintosh',platform:'MacIntel',maxTouchPoints:5}]) {
  assert.equal(distribution(info, device).url, info.JEEFFARE_IOS_URL);
  assert.equal(distribution({...info,JEEFFARE_IOS_URL:''}, device).url, null);
 }
});
test('missing and private URLs never become download links', () => {
 for (const value of ['', 'http://download.example.org', 'https://10.1.2.3/a', 'https://192.168.1.1/a', 'https://localhost', 'file:///app.apk']) assert.equal(publicHttps(value), null);
 assert.equal(distribution({}, {userAgent:'Android'}).url, null);
});
