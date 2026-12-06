(() => {
  if (window.GetParentResourceName) return;
  window.fetch = async (url, opts) => {
    console.log('[mock] post', url, opts && opts.body);
    if (url.endsWith('/format')) window.postMessage({ action: 'state', format: JSON.parse(opts.body).id, count: 1 }, '*');
    return new Response('{}');
  };
  const locale = {
    format: 'Format', fmt_portrait: 'Porträt', fmt_cabinet: 'Gruppenbild', fmt_panorama: 'Panorama',
    title: 'Photoatelier', subtitle: 'Lichtbilder seit 1899', section: 'Im Bild', people: '%d / %d Personen',
    too_many: 'Zu viele Personen im Bild.', empty: 'Niemand steht im Bild.', price: 'Preis',
    hint: 'Andere stellen sich mit R an der Kamera ins Bild. Du bestimmst, wann ausgelöst wird.',
    shoot: 'Auslösen', cancel: 'Abbrechen', close: 'Schließen', studio: 'Photoatelier',
  };
  const c = document.createElement('canvas');
  const formats = [{ id: 'portrait', w: 768, h: 1024, max: 1 }, { id: 'cabinet', w: 1024, h: 768, max: 5 }, { id: 'panorama', w: 1280, h: 640, max: 5 }];
  c.width = 300; c.height = 400;
  const g = c.getContext('2d');
  g.fillStyle = '#7d6f5a'; g.fillRect(0, 0, 300, 400);
  g.fillStyle = '#1a1410'; g.fillRect(170, 90, 60, 160);
  if (location.hash === '#photo') {
    window.postMessage({ action: 'photo', locale, image: c.toDataURL('image/jpeg'), caption: 'Porträt. Aufgenommen am 06.12.1899 im Photoatelier.', format: formats[0] }, '*');
  } else {
    window.postMessage({ action: 'open', locale, formats, prices: { portrait: 50, cabinet: 100, panorama: 125 }, format: 'cabinet', count: 0 }, '*');
    setTimeout(() => window.postMessage({ action: 'state', format: 'cabinet', count: 3 }, '*'), 300);
  }
})();
