(() => {
  if (window.GetParentResourceName) return;
  window.fetch = async (url, opts) => {
    console.log('[mock] post', url, opts && opts.body);
    return new Response('{}');
  };
  const locale = {
    title: 'Photoatelier', subtitle: 'Lichtbilder seit 1899', section: 'Im Bild', people: '%d / %d Personen',
    too_many: 'Zu viele Personen im Bild.', empty: 'Niemand steht im Bild.', price: 'Preis',
    hint: 'Stellt euch vor die Kamera und posiert. Du bestimmst, wann ausgelöst wird.',
    shoot: 'Auslösen', cancel: 'Abbrechen', close: 'Schließen', studio: 'Photoatelier',
  };
  const c = document.createElement('canvas');
  c.width = 400; c.height = 300;
  const g = c.getContext('2d');
  g.fillStyle = '#7d6f5a'; g.fillRect(0, 0, 400, 300);
  g.fillStyle = '#1a1410'; g.fillRect(170, 90, 60, 160);
  if (location.hash === '#photo') {
    window.postMessage({ action: 'photo', locale, image: c.toDataURL('image/jpeg'), caption: 'Aufgenommen am 06.12.1899 im Photoatelier.' }, '*');
  } else {
    window.postMessage({ action: 'open', locale, price: 100, max: 5, count: 3 }, '*');
  }
})();
