(() => {
  const RES = window.GetParentResourceName ? window.GetParentResourceName() : 'jm_photostudio';
  const $ = id => document.getElementById(id);
  const post = (name, body = {}) => fetch(`https://${RES}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(body)
  }).then(r => r.json()).catch(() => ({}));
  const frame = () => new Promise(r => requestAnimationFrame(() => r()));
  let debug = false;
  const dbg = msg => { if (debug) post('debug', { msg: String(msg) }); };

  let L = {}, formats = [], prices = {}, fmt = null, count = 0, busy = false, selfIn = false;
  let photo = { quality: .82, filter: "none", vignette: .7, flash: true }, card = null;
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
    const ri = gl.getExtension('WEBGL_debug_renderer_info');
    dbg(`gl: link ${gl.getProgramParameter(p, gl.LINK_STATUS)} | renderer ${ri ? gl.getParameter(ri.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER)} | ua ${navigator.userAgent}`);

    // same order as screenshot-basic's CfxTexture (@citizenfx/three WebGLTextures): params, RGB 1x1 upload, then the hook sequence ending on REPEAT
    const tex = gl.createTexture();
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, 1, 1, 0, gl.RGB, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 255]));
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.MIRRORED_REPEAT);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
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

  const probe = Object.assign(document.createElement('canvas'), { width: 16, height: 16 });
  function blank(src) {
    const ctx = probe.getContext('2d', { willReadFrequently: true });
    ctx.drawImage(src, 0, 0, 16, 16);
    const d = ctx.getImageData(0, 0, 16, 16).data;
    let lo = 765, hi = 0;
    for (let i = 0; i < d.length; i += 4) { const v = d[i] + d[i + 1] + d[i + 2]; lo = Math.min(lo, v); hi = Math.max(hi, v); }
    probe.last = `rgb-sum ${lo}-${hi} | px0 ${d[0]},${d[1]},${d[2]},${d[3]}`;
    return hi - lo < 12;
  }

  function develop(src) {
    const size = { w: fmt.w, h: fmt.h };
    const out = document.createElement('canvas');
    out.width = size.w;
    out.height = size.h;
    const ctx = out.getContext('2d');
    const scale = Math.max(size.w / src.width, size.h / src.height);
    const sw = size.w / scale, sh = size.h / scale;
    ctx.filter = photo.filter || 'none';
    ctx.drawImage(src, (src.width - sw) / 2, (src.height - sh) / 2, sw, sh, 0, 0, size.w, size.h);
    ctx.filter = 'none';
    if (photo.vignette > 0) {
      const g = ctx.createRadialGradient(size.w / 2, size.h / 2, Math.min(size.w, size.h) * .35, size.w / 2, size.h / 2, Math.max(size.w, size.h) * .62);
      g.addColorStop(0, 'rgba(26,20,16,0)');
      g.addColorStop(1, `rgba(26,20,16,${photo.vignette})`);
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, size.w, size.h);
    }
    return out.toDataURL('image/jpeg', photo.quality);
  }

  function setCount(n) {
    count = n;
    if (!fmt) return;
    $('count').textContent = t('people').replace('%d', n).replace('%d', fmt.max);
    const bad = n === 0 ? 'empty' : n > fmt.max ? 'too_many' : null;
    $('status').textContent = bad ? t(bad) : '';
    $('shoot').disabled = !!bad || busy;
    $('selfpose').disabled = (!selfIn && n >= fmt.max) || busy;
    $('formats').querySelectorAll('.chip').forEach(c => { c.disabled = n > c.fmt.max; });
  }

  const money = v => `$${Number(v || 0).toFixed(2).replace(/\.00$/, '')}`;

  function select(id) {
    const chip = [...$('formats').querySelectorAll('.chip')].find(c => c.fmt.id === id);
    if (!chip) return;
    fmt = chip.fmt;
    $('formats').querySelectorAll('.chip').forEach(c => c.classList.toggle('active', c === chip));
    $('current').textContent = t('fmt_' + fmt.id);
    $('price').textContent = money(prices[fmt.id]);
    $('finder').style.setProperty('--ar', `${fmt.w} / ${fmt.h}`);
    setCount(count);
  }

  function renderBackdrops(list, current) {
    const grid = $('backdrops');
    grid.replaceChildren();
    $('bdrow').hidden = !list || !list.length;
    (list || []).forEach(bd => {
      const b = document.createElement('button');
      b.className = 'chip';
      b.textContent = t('bd_' + bd.id);
      b.bd = bd.id;
      b.onclick = () => { markBackdrop(bd.id); post('backdrop', { id: bd.id }); };
      grid.append(b);
    });
    markBackdrop(current);
  }

  function markBackdrop(id) {
    $('backdrops').querySelectorAll('.chip').forEach(c => c.classList.toggle('active', c.bd === id));
    $('bdcurrent').textContent = id ? t('bd_' + id) : '';
  }

  function renderFormats() {
    const grid = $('formats');
    grid.replaceChildren();
    fmt = null;
    formats.filter(f => prices[f.id]).forEach(f => {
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
    showCamera(false);
    await frame();
    await frame();
    let image = null, i = 0;
    const t0 = performance.now();
    try {
      grab = grab || gameView();
      // the game texture only fills after a few draws; the first ones come out black
      for (; i < 30 && blank(grab()); i++) await frame();
      if (!blank(grab())) image = develop(grab()); // still black: cancel instead of charging for an empty photo
      else console.error('[jm_photostudio] game view stayed black');
      const c = $('gl'), gl = c.getContext('webgl');
      dbg(`shoot: ${fmt.id} | frames ${i} | ${Math.round(performance.now() - t0)} ms | canvas ${c.width}x${c.height} | win ${innerWidth}x${innerHeight} dpr ${devicePixelRatio} | glErr ${gl.getError()} lost ${gl.isContextLost()} | ${probe.last} | image ${image ? image.length + ' chars' : 'null'}`);
    } catch (e) { console.error(e); dbg(`shoot threw: ${e && e.stack || e}`); }
    if (photo.flash) {
      $('flash').hidden = false;
      setTimeout(() => { $('flash').hidden = true; }, 600);
    }
    post('photo', { image, format: fmt.id });
  }

  let aim = null, view = null, sent = false, drag = null, seq = 0;

  // targets only; Lua eases the camera. seq lets Lua drop callbacks that arrive out of order
  function sendAim() {
    if (sent || !view) return;
    sent = true;
    requestAnimationFrame(() => {
      sent = false;
      seq += 1;
      post('aim', { yaw: view.yaw, pitch: view.pitch, fov: view.fov, height: view.height, seq });
    });
  }

  function steer(dyaw, dpitch, dfov) {
    if (!aim || !view || busy) return;
    const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
    const k = aim.sensitivity * view.fov / view.fov0;
    view.yaw = clamp(view.yaw + dyaw * k, -aim.yaw, aim.yaw);
    view.pitch = clamp(view.pitch + dpitch * k, aim.pitchMin, aim.pitchMax);
    view.fov = clamp(view.fov + dfov, aim.fovMin, aim.fovMax);
    sendAim();
  }

  const aimable = e => !$('app').hidden && !e.target.closest('#app');
  document.addEventListener('mousedown', e => {
    if (e.button !== 0 || !aimable(e)) return;
    drag = { x: e.clientX, y: e.clientY };
    document.body.classList.add('dragging');
  });
  document.addEventListener('mousemove', e => {
    if (!drag) return;
    steer(-(e.clientX - drag.x), -(e.clientY - drag.y), 0);
    drag = { x: e.clientX, y: e.clientY };
  });
  document.addEventListener('mouseup', () => { drag = null; document.body.classList.remove('dragging'); });
  document.addEventListener('wheel', e => { if (aim && aimable(e)) steer(0, 0, Math.sign(e.deltaY) * aim.zoomStep); }, { passive: true });
  $('height').oninput = () => {
    if (!view || busy) return;
    view.height = +$('height').value;
    sendAim();
  };

  function cancel() {
    if ($('app').hidden || busy) return;
    showCamera(false);
    post('cancel');
  }

  function renderBack() {
    const has = !!card.dedication;
    $('dedication').textContent = card.dedication || '';
    $('dedication').hidden = !has;
    $('write').hidden = !card.canWrite;
    $('chars').hidden = !card.canWrite;
    $('dedicate').hidden = !(card.canWrite && $('card').classList.contains('flipped'));
    if (card.canWrite) {
      $('write').value = card.dedication || '';
      $('dedication').hidden = true;
      updateWrite();
    }
  }

  function updateWrite() {
    const text = $('write').value;
    $('chars').textContent = `${[...text].length} / ${card.maxLength}`;
    $('dedicate').disabled = !text.trim() || text.trim() === (card.dedication || '');
  }

  function flip() {
    $('card').classList.toggle('flipped');
    const back = $('card').classList.contains('flipped');
    $('front').inert = back;
    $('back').inert = !back;
    renderBack();
    if (back && card.canWrite) $('write').focus();
  }

  function closePhoto() {
    if ($('viewer').hidden) return;
    $('viewer').hidden = true;
    $('picture').removeAttribute('src');
    card = null;
    post('closePhoto');
  }

  $('shoot').onclick = shoot;
  $('cancel').onclick = cancel;
  $('selfpose').onclick = () => { if (!busy) post('pose'); };

  function keyBar(el, list) {
    el.replaceChildren(...(list || []).map(([key, label]) => {
      const s = document.createElement('span');
      s.append(Object.assign(document.createElement('b'), { textContent: key }), label);
      return s;
    }));
    el.hidden = !(list && list.length);
  }

  function showCamera(on) {
    drag = null;
    document.body.classList.toggle('aiming', on && !!aim);
    document.body.classList.remove('dragging');
    $('app').hidden = !on;
    $('finder').hidden = !on;
    keyBar($('aimkeys'), on && aim ? [[t('key_drag'), t('aim_pan')], [t('key_wheel'), t('aim_zoom')],
      [t('key_esc'), t('cancel')]] : null);
    if (on) $('shoot').focus();
  }
  $('flip').onclick = flip;
  $('closePhoto').onclick = closePhoto;
  $('write').oninput = updateWrite;
  $('dedicate').onclick = () => {
    const text = $('write').value.trim();
    if (!text) return;
    $('dedicate').disabled = true;
    post('dedicate', { text });
  };
  $('viewer').onclick = e => { if (e.target === $('viewer')) closePhoto(); };
  document.addEventListener('keydown', e => {
    if (e.key !== 'Escape') return;
    if (document.activeElement === $('write')) return $('write').blur();
    closePhoto();
    cancel();
  });

  window.addEventListener('message', e => {
    const m = e.data || {};
    if (m.action === 'aimset' && view) {
      Object.assign(view, { height: +m.height, pitch: +m.pitch, fov: +m.fov });
      $('height').value = view.height;
    } else if (m.action === 'keys') {
      keyBar($('keys'), Array.isArray(m.keys) ? m.keys : null);
    } else if (m.action === 'keyPrompt') {
      const el = $('keyprompt');
      if (!m.key) { el.hidden = true; el.dataset.text = ''; return; }
      const text = m.key + '\n' + (m.label || '');
      if (el.dataset.text !== text) {
        el.dataset.text = text;
        el.replaceChildren(Object.assign(document.createElement('b'), { textContent: m.key }));
        if (m.label) el.append(Object.assign(document.createElement('span'), { textContent: m.label }));
      }
      el.style.left = (m.x * 100) + '%';
      el.style.top = (m.y * 100) + '%';
      el.hidden = false;
    } else if (m.action === 'open') {
      L = m.locale || {};
      debug = !!m.debug;
      formats = m.formats || [];
      prices = m.prices || {};
      photo = Object.assign(photo, m.photo || {});
      count = m.count || 0;
      busy = false;
      selfIn = false;
      localize();
      if (m.title) $('title').textContent = m.title;
      renderFormats();
      renderBackdrops(m.backdrops, m.backdrop);
      select(m.format);
      if (!fmt) return post('cancel');
      aim = m.aim || null;
      view = aim ? { yaw: 0, pitch: m.pitch || 0, fov: m.fov || 45, height: m.height || 1, fov0: m.fov || 45 } : null;
      seq = 0;
      $('heightrow').hidden = !aim;
      if (aim) Object.assign($('height'), { min: aim.heightMin, max: aim.heightMax, step: .01, value: view.height });
      showCamera(true);
    } else if (m.action === 'state') {
      count = m.count || 0;
      select(m.format);
    } else if (m.action === 'timer') {
      const s = Math.max(0, m.seconds | 0);
      $('timer').textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
    } else if (m.action === 'posing') {
      selfIn = true;
      showCamera(false);
    } else if (m.action === 'camera') {
      showCamera(true);
      setCount(count);
    } else if (m.action === 'close') {
      showCamera(false);
    } else if (m.action === 'photo') {
      if (typeof m.image !== 'string' || !/^(data:image\/jpeg;base64,|https:\/\/)/.test(m.image)) return post('closePhoto');
      L = m.locale || L;
      localize();
      const v = m.viewer || {};
      if (v.handFont) document.documentElement.style.setProperty('--hand', v.handFont);
      if (v.inkColor) document.documentElement.style.setProperty('--ink-hand', v.inkColor);
      document.querySelectorAll('.studio').forEach(s => { s.textContent = v.studioName || t('title'); });
      card = { dedication: m.dedication || '', canWrite: !!m.canWrite, maxLength: m.maxLength || 280 };
      $('write').maxLength = card.maxLength;
      $('write').placeholder = t('dedication');
      const f = m.format || { w: 4, h: 3 };
      $('card').style.setProperty('--ar', `${f.w} / ${f.h}`);
      $('picture').src = m.image;
      $('taken').textContent = m.taken || '';
      $('card').classList.remove('flipped');
      $('front').inert = false;
      $('back').inert = true;
      renderBack();
      $('viewer').hidden = false;
      $('flip').focus();
    } else if (m.action === 'dedicated' && card) {
      card.dedication = m.dedication || '';
      card.canWrite = !!m.canWrite;
      renderBack();
    }
  });
})();
