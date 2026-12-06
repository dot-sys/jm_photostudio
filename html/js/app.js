(() => {
  const RES = window.GetParentResourceName ? window.GetParentResourceName() : 'jm_photostudio';
  const $ = id => document.getElementById(id);
  const post = (name, body = {}) => fetch(`https://${RES}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(body)
  }).then(r => r.json()).catch(() => ({}));
  const frame = () => new Promise(r => requestAnimationFrame(() => r()));

  let L = {}, formats = [], prices = {}, fmt = null, count = 0, busy = false;
  const t = k => L[k] ?? k;
  const localize = () => document.querySelectorAll('[data-l]').forEach(e => { e.textContent = t(e.dataset.l); });

  // https://github.com/citizenfx/fivem/blob/538f9cc8310391417fd025febae6d1efb9558bc5/ext/cfx-ui/src/app/app.component.ts#L317
  function gameView() {
    const c = $('gl');
    const gl = c.getContext('webgl', { antialias: false, depth: false, stencil: false, alpha: false, preserveDrawingBuffer: true });
    const shader = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); return s; };
    const p = gl.createProgram();
    gl.attachShader(p, shader(gl.VERTEX_SHADER,
      'attribute vec2 a_position; attribute vec2 a_texcoord; varying vec2 v;' +
      'void main(){ gl_Position = vec4(a_position, 0.0, 1.0); v = a_texcoord; }'));
    gl.attachShader(p, shader(gl.FRAGMENT_SHADER,
      'varying highp vec2 v; uniform sampler2D external_texture; void main(){ gl_FragColor = texture2D(external_texture, v); }'));
    gl.linkProgram(p);
    gl.useProgram(p);

    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 255, 255]));
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.MIRRORED_REPEAT);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.uniform1i(gl.getUniformLocation(p, 'external_texture'), 0);

    const attr = (name, data) => {
      gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(data), gl.STATIC_DRAW);
      const loc = gl.getAttribLocation(p, name);
      gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
      gl.enableVertexAttribArray(loc);
    };
    attr('a_position', [-1, -1, 1, -1, -1, 1, 1, 1]);
    attr('a_texcoord', [0, 0, 1, 0, 0, 1, 1, 1]);

    return () => {
      c.width = window.innerWidth;
      c.height = window.innerHeight;
      gl.viewport(0, 0, c.width, c.height);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      return c;
    };
  }
  let grab = null;

  function develop(src) {
    const size = { w: fmt.w, h: fmt.h };
    const out = document.createElement('canvas');
    out.width = size.w;
    out.height = size.h;
    const ctx = out.getContext('2d');
    const scale = Math.max(size.w / src.width, size.h / src.height);
    const sw = size.w / scale, sh = size.h / scale;
    ctx.filter = 'grayscale(1) sepia(.75) contrast(1.12) brightness(.96)';
    ctx.drawImage(src, (src.width - sw) / 2, (src.height - sh) / 2, sw, sh, 0, 0, size.w, size.h);
    ctx.filter = 'none';
    const g = ctx.createRadialGradient(size.w / 2, size.h / 2, size.h * .35, size.w / 2, size.h / 2, size.w * .62);
    g.addColorStop(0, 'rgba(26,20,16,0)');
    g.addColorStop(1, 'rgba(26,20,16,.7)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, size.w, size.h);
    return out.toDataURL('image/jpeg', .82);
  }

  function setCount(n) {
    count = n;
    if (!fmt) return;
    $('count').textContent = t('people').replace('%d', n).replace('%d', fmt.max);
    const bad = n === 0 ? 'empty' : n > fmt.max ? 'too_many' : null;
    $('status').textContent = bad ? t(bad) : '';
    $('shoot').disabled = !!bad || busy;
    $('formats').querySelectorAll('.chip').forEach(c => { c.disabled = n > c.fmt.max; });
  }

  const money = v => `$${Number(v || 0).toFixed(2)}`;

  function select(id) {
    const chip = [...$('formats').querySelectorAll('.chip')].find(c => c.fmt.id === id);
    if (!chip) return;
    const f = chip.fmt;
    fmt = f;
    $('formats').querySelectorAll('.chip').forEach(c => c.classList.toggle('active', c === chip));
    $('current').textContent = t('fmt_' + f.id);
    $('price').textContent = money(prices[f.id]);
    $('finder').style.setProperty('--ar', `${f.w} / ${f.h}`);
    setCount(count);
  }

  function renderFormats() {
    const grid = $('formats');
    grid.replaceChildren();
    fmt = null;
    formats.filter(f => prices[f.id] != null).forEach(f => {
      const b = document.createElement('button');
      b.className = 'chip';
      b.fmt = f;
      const shape = document.createElement('span');
      shape.className = 'shape';
      shape.style.aspectRatio = `${f.w} / ${f.h}`;
      const name = document.createElement('span');
      name.textContent = t('fmt_' + f.id);
      const price = document.createElement('small');
      price.textContent = money(prices[f.id]);
      b.append(shape, name, price);
      b.onclick = () => { if (fmt !== f) post('format', { id: f.id }); };
      grid.append(b);
    });
  }

  async function shoot() {
    if (busy) return;
    busy = true;
    $('app').hidden = true;
    $('finder').hidden = true;
    await frame();
    await frame();
    let image = null;
    try {
      grab = grab || gameView();
      image = develop(grab());
    } catch (e) { console.error(e); }
    $('flash').hidden = false;
    setTimeout(() => { $('flash').hidden = true; }, 600);
    post('photo', { image, format: fmt.id });
  }

  function cancel() {
    if ($('app').hidden || busy) return;
    $('app').hidden = true;
    $('finder').hidden = true;
    post('cancel');
  }

  function closePhoto() {
    if ($('viewer').hidden) return;
    $('viewer').hidden = true;
    $('picture').removeAttribute('src');
    post('closePhoto');
  }

  $('shoot').onclick = shoot;
  $('cancel').onclick = cancel;
  $('closePhoto').onclick = closePhoto;
  $('viewer').onclick = e => { if (e.target === $('viewer')) closePhoto(); };
  document.addEventListener('keydown', e => {
    if (e.key !== 'Escape') return;
    closePhoto();
    cancel();
  });

  window.addEventListener('message', e => {
    const m = e.data || {};
    if (m.action === 'open') {
      L = m.locale || {};
      formats = m.formats || [];
      prices = m.prices || {};
      count = m.count || 0;
      busy = false;
      localize();
      renderFormats();
      select(m.format);
      if (!fmt) return post('cancel');
      $('finder').hidden = false;
      $('app').hidden = false;
      $('cancel').focus();
    } else if (m.action === 'state') {
      count = m.count || 0;
      select(m.format);
    } else if (m.action === 'close') {
      $('app').hidden = true;
      $('finder').hidden = true;
    } else if (m.action === 'photo') {
      if (typeof m.image !== 'string' || !m.image.startsWith('data:image/jpeg;base64,')) return post('closePhoto');
      L = m.locale || L;
      localize();
      const f = m.format || { w: 4, h: 3 };
      $('picture').style.setProperty('--ar', `${f.w} / ${f.h}`);
      $('picture').src = m.image;
      $('caption').textContent = m.caption || '';
      $('viewer').hidden = false;
      $('closePhoto').focus();
    }
  });
})();
