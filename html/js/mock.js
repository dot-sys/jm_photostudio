(() => {
  if (window.GetParentResourceName) return;
  window.fetch = async (url, opts) => {
    console.log('[mock] post', url, opts && opts.body);
    if (url.endsWith('/dedicate')) setTimeout(() => window.postMessage({ action: 'dedicated', dedication: JSON.parse(opts.body).text, canWrite: false }, '*'), 200);
    if (url.endsWith('/format')) window.postMessage({ action: 'state', format: JSON.parse(opts.body).id, count: 1 }, '*');
    return new Response('{}');
  };
  const locale = {
    format: 'Format', fmt_portrait: 'Porträt', fmt_cabinet: 'Gruppenbild', fmt_panorama: 'Panorama',
    flip: 'Umdrehen', dedicate: 'Widmen', dedication: 'Schreibe eine Widmung …',
    title: 'Photoatelier', time: 'Verbleibend', selfpose: 'Posieren', key_drag: 'Ziehen', key_wheel: 'Mausrad', height: 'Höhe', backdrop: 'Hintergrund', bd_white: 'Weiß', bd_grey: 'Atelier', bd_drape: 'Vorhang', bd_sky: 'Himmel', bd_landscape: 'Landschaft',
    key_esc: 'Esc', aim_pan: 'Schwenken', aim_zoom: 'Zoomen', fmt_couple: 'Paar', section: 'Im Bild', people: '%d / %d Personen',
    too_many: 'Zu viele Personen im Bild.', empty: 'Niemand steht im Bild.', price: 'Preis',
    hint: 'Andere stellen sich mit R an der Kamera ins Bild. Du bestimmst, wann ausgelöst wird.',
    shoot: 'Auslösen', cancel: 'Abbrechen', close: 'Schließen', studio: 'Photoatelier',
  };
  const c = document.createElement('canvas');
  const formats = [{ id: 'portrait', w: 768, h: 1024, max: 1 }, { id: 'couple', w: 768, h: 1024, max: 2 }, { id: 'cabinet', w: 1024, h: 768, max: 3 }, { id: 'panorama', w: 1280, h: 640, max: 5 }];
  c.width = 300; c.height = 400;
  const g = c.getContext('2d');
  g.fillStyle = '#7d6f5a'; g.fillRect(0, 0, 300, 400);
  g.fillStyle = '#1a1410'; g.fillRect(170, 90, 60, 160);
  if (location.hash === '#photo') {
    window.postMessage({ action: 'photo', locale, image: c.toDataURL('image/jpeg'), format: formats[0],
      taken: 'Aufgenommen am 06.12.1899 im Photoatelier Valentine.', dedication: '', canWrite: true, maxLength: 280,
      viewer: { studioName: 'Photoatelier', handFont: '"Segoe Script", "Lucida Handwriting", "Brush Script MT", cursive', inkColor: '#1a1410' } }, '*');
  } else {
    window.postMessage({ action: 'open', locale, formats, prices: { portrait: 50, couple: 75, cabinet: 100, panorama: 125 }, format: 'cabinet', count: 0, backdrops: ['white', 'grey', 'drape', 'sky', 'landscape'].map(id => ({ id })), backdrop: 'white', pitch: -4, fov: 45, height: 0.95,
      aim: { yaw: 12, pitchMin: -10, pitchMax: 6, fovMin: 20, fovMax: 70, heightMin: 0.15, heightMax: 1.2, sensitivity: 0.03, zoomStep: 2.5 } }, '*');
    setTimeout(() => window.postMessage({ action: 'state', format: 'cabinet', count: 3 }, '*'), 300);
    window.postMessage({ action: 'timer', seconds: 287 }, '*');
  }
})();
