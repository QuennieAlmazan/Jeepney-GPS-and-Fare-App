import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,existsSync} from 'node:fs';
import vm from 'node:vm';
const html=readFileSync('public/download/index.html','utf8');
const script=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)][0][1];
function page(userAgent,platform='',maxTouchPoints=0) {
 const elements={};const context={URL,navigator:{userAgent,platform,maxTouchPoints},document:{getElementById(id){return elements[id] ||= {hidden:false,addEventListener(){}};}},window:{location:{href:'https://jeepfare.vercel.app/download?utm_source=qr'},addEventListener(){}}};
 vm.createContext(context);vm.runInContext(script,context);return {elements,context};
}
test('iPhone and iPad receive PWA instructions without Android APK',()=>{
 for (const args of [['iPhone'],['iPad'],['Macintosh','MacIntel',5]]) {
  const {elements}=page(...args);assert.equal(elements['android-section'].hidden,true);assert.equal(elements['install-section'].hidden,true);
 }
 assert.match(html,/href="\/app\/"/);assert.match(html,/Install JeepFare on iPhone \/ iPad/);assert.match(html,/Add to Home Screen/);assert.match(html,/iOS web app available now/);
});
test('Android download and public QR URL are preserved',()=>{
 const {elements,context}=page('Android');assert.equal(elements['android-section'].hidden,false);assert.equal(elements['install-section'].hidden,false);
 assert.match(html,/https:\/\/gphrzacbffusbidwygcs.supabase.co\/storage\/v1\/object\/public\/jeepfare-downloads\/app-arm64-v8a-release.apk/);
 assert.equal(vm.runInContext('publicPageUrl(window.location)',context),'https://jeepfare.vercel.app/download');
});
test('manifest has matching scope and real valid PNG assets',()=>{
 const m=JSON.parse(readFileSync('web/manifest.webmanifest'));assert.equal(m.start_url,'/app/');assert.equal(m.scope,'/app/');assert.equal(m.display,'standalone');
 for(const icon of m.icons){const data=readFileSync('web/'+icon.src);assert.equal(data.readUInt32BE(0),0x89504e47);assert.equal(data.readUInt32BE(16),Number(icon.sizes.split('x')[0]));}
 const index=readFileSync('web/index.html','utf8');assert.match(index,/apple-touch-icon/);assert.match(index,/viewport-fit=cover/);
 for(const [,src] of index.matchAll(/(?:href|src)="((?:icons|splash)\/[^"]+)"/g)) assert(existsSync('web/'+src));
});
test('service worker ignores cross-origin APIs and paths outside app',()=>{
 const handlers={};const context={URL,Response,self:{location:new URL('https://jeepfare.vercel.app/app/sw.js'),addEventListener(type,fn){handlers[type]=fn;}},caches:{}};
 vm.createContext(context);vm.runInContext(readFileSync('web/sw.js','utf8'),context);
 for(const url of ['https://api.geoapify.com/v1/geocode/search','https://gphrzacbffusbidwygcs.supabase.co/auth/v1/user','https://jeepfare.vercel.app/download']) {
  let intercepted=false;handlers.fetch({request:{url,method:'GET'},respondWith(){intercepted=true;}});assert.equal(intercepted,false);
 }
});

test('offline navigation returns the cached shell', async () => {
 const handlers = {};
 const shell = new Response('<html>JeepFare offline shell</html>');
 const context = {URL, Response, fetch: async () => {throw new Error('offline');},
 self: {location: new URL('https://jeepfare.vercel.app/app/sw.js'), addEventListener(type, fn) {handlers[type] = fn;}},
 caches: {match: async key => typeof key === 'string' && key.endsWith('/app/index.html') ? shell : undefined}};
 vm.createContext(context);vm.runInContext(readFileSync('web/sw.js', 'utf8'), context);
 let response;
 handlers.fetch({request: {method: 'GET', url: 'https://jeepfare.vercel.app/app/', mode: 'navigate'}, respondWith(value) {response = value;}});
 assert.match(await (await response).text(), /JeepFare offline shell/);
});
