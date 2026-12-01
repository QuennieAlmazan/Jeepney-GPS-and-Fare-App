window.addEventListener('flutter-first-frame', () => document.getElementById('loading')?.remove());
window.addEventListener('offline', () => {
  const message = document.getElementById('loading-message');
  if (message) message.textContent = 'You are offline. Previously loaded screens may be available. Maps, search and routes need an internet connection.';
});
if ('serviceWorker' in navigator && window.isSecureContext) {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js', {scope: './'}).catch(error => console.warn('Offline shell unavailable', error)));
}
