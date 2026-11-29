// NESTA-FASE31 - editor kartu: geser komponen, ubah ukuran, huruf, tebal, warna
document.addEventListener('DOMContentLoaded', function () {
  var card = document.getElementById('vcard-preview');
  var panel = document.getElementById('ce-panel');
  var form = document.getElementById('card-form');
  var hiddenField = document.getElementById('layout_json');
  if (!card || !panel || !form || !hiddenField) { return; }

  function $(id) { return document.getElementById(id); }
  function parse(txt, fallback) {
    try { var v = JSON.parse(txt || ''); return (v && typeof v === 'object') ? v : fallback; } catch (e) { return fallback; }
  }
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function r2(v) { return Math.round(v * 100) / 100; }

  var ROLES = ['logo', 'photo2', 'title', 'subtitle', 'name', 'meta', 'election', 'qr', 'footer'];
  var TEXT  = ['title', 'subtitle', 'name', 'meta', 'election', 'footer'];
  var NAMES = {
    logo: 'Logo', photo2: 'Foto 2', title: 'Judul', subtitle: 'Sub judul', name: 'Nama pemilih',
    meta: 'Kelas / NIS', election: 'Nama pemilihan', qr: 'QR Code', footer: 'Catatan bawah'
  };
  var defaults = parse(panel.getAttribute('data-defaults'), {});
  var saved    = parse(panel.getAttribute('data-layout'), {});
  var fonts    = parse(panel.getAttribute('data-fonts'), {});

  function isText(r) { return TEXT.indexOf(r) > -1; }
  function copyInto(target, src) { Object.keys(src || {}).forEach(function (k) { target[k] = src[k]; }); return target; }
  function freshEls(o) {
    var els = {};
    ROLES.forEach(function (r) { els[r] = copyInto({}, (defaults[o] || {})[r]); });
    return els;
  }

  // Susunan per orientasi = bawaan + yang tersimpan
  var layouts = {};
  ['landscape', 'portrait'].forEach(function (o) {
    var els = freshEls(o);
    var s = (saved[o] && saved[o].els) || {};
    ROLES.forEach(function (r) { copyInto(els[r], s[r]); });
    layouts[o] = { free: !!(saved[o] && saved[o].free), els: els };
  });

  var selected = null, drag = null;
  var handle = document.createElement('div');
  handle.className = 'ce-handle';
  handle.hidden = true;
  card.appendChild(handle);

  var chips = Array.prototype.slice.call(panel.querySelectorAll('.ce-chip'));
  var tools = $('ce-tools'), body = $('ce-body'), freeBox = $('ce-free');

  function orient() { var f = form.elements['orientation']; return (f && f.value === 'portrait') ? 'portrait' : 'landscape'; }
  function cur() { return layouts[orient()]; }
  function sel() { return selected ? cur().els[selected] : null; }
  function elOf(r) { return card.querySelector('[data-role="' + r + '"]'); }

  // card.js menyetel ulang warna "nama pemilihan"; kita pulihkan warna pilihan pengguna sesudahnya
  function refreshAccent() { form.dispatchEvent(new Event('input', { bubbles: true })); }
  function fixElection() {
    var L = cur(), e = elOf('election');
    if (e && L.free && L.els.election.c) { e.style.color = L.els.election.c; }
  }
  form.addEventListener('input', fixElection);

  function applyPos(r) {
    var el = elOf(r);
    if (!el) { return; }
    var c = cur().els[r];
    el.style.left = c.x + '%';
    el.style.top = c.y + '%';
    el.style.width = c.w + '%';
  }
  function applyStyle(r) {
    var el = elOf(r);
    if (!el || !isText(r)) { return; }
    var c = cur().els[r];
    if (r === 'name') {
      el.style.setProperty('--vcard-name-size', c.s + 'em');
      el.style.removeProperty('font-size');
    } else {
      el.style.fontSize = c.s + 'em';
    }
    el.style.fontWeight = c.b ? '700' : '400';
    el.style.fontStyle = c.i ? 'italic' : 'normal';
    el.style.textAlign = c.a || 'left';
    if (c.c) { el.style.color = c.c; } else { el.style.removeProperty('color'); }
    var fam = (c.f && fonts[c.f]) ? fonts[c.f] : '';
    if (fam) { el.style.fontFamily = fam; } else { el.style.removeProperty('font-family'); }
  }
  function clearEl(r) {
    var el = elOf(r);
    if (!el) { return; }
    ['left', 'top', 'width', 'font-size', 'font-weight', 'font-style', 'text-align', 'font-family', '--vcard-name-size', 'white-space', 'overflow-wrap'].forEach(function (p) { el.style.removeProperty(p); });
    if (r !== 'election') { el.style.removeProperty('color'); }
  }

  function place() {
    var L = cur();
    if (!selected || !L.free) { handle.hidden = true; return; }
    var el = elOf(selected);
    if (!el || el.hidden) { handle.hidden = true; return; }
    var cr = card.getBoundingClientRect(), er = el.getBoundingClientRect();
    handle.style.left = (er.right - cr.left) + 'px';
    handle.style.top = (er.bottom - cr.top) + 'px';
    handle.hidden = false;
  }

  function save() {
    var out = {};
    ['landscape', 'portrait'].forEach(function (o) { out[o] = { free: layouts[o].free ? 1 : 0, els: layouts[o].els }; });
    hiddenField.value = JSON.stringify(out);
  }

  function apply() {
    var L = cur();
    if (!L.free) {
      ROLES.forEach(clearEl);
      card.classList.remove('vcard-free', 'vcard-editing');
    } else {
      card.classList.add('vcard-free', 'vcard-editing');
      ROLES.forEach(function (r) { applyPos(r); applyStyle(r); });
    }
    refreshAccent();
    place();
  }
  function commit() {
    if (!selected) { return; }
    applyPos(selected);
    applyStyle(selected);
    if (selected === 'election' || selected === 'name') { refreshAccent(); }
    place();
    save();
  }

  function syncTools() {
    var c = sel();
    if (!c) { return; }
    var t = isText(selected);
    panel.querySelectorAll('[data-text-only]').forEach(function (n) { n.hidden = !t; });
    $('ce-sel-name').textContent = NAMES[selected];
    $('ce-w').value = c.w;
    $('ce-w-out').textContent = Math.round(c.w) + '%';
    if (t) {
      $('ce-font').value = c.f || 'default';
      $('ce-size').value = c.s;
      $('ce-size-out').textContent = String(c.s);
      $('ce-bold').classList.toggle('active', !!c.b);
      $('ce-italic').classList.toggle('active', !!c.i);
      panel.querySelectorAll('[data-al]').forEach(function (b) { b.classList.toggle('active', b.getAttribute('data-al') === c.a); });
      $('ce-color').value = c.c || '#ffffff';
    }
  }

  function select(r) {
    selected = r;
    ROLES.forEach(function (x) { var e = elOf(x); if (e) { e.classList.toggle('ce-sel', x === r); } });
    chips.forEach(function (b) { b.classList.toggle('active', b.getAttribute('data-role') === r); });
    tools.hidden = !r;
    if (r) { syncTools(); }
    place();
  }

  function syncFree() {
    var L = cur();
    freeBox.checked = L.free;
    body.hidden = !L.free;
  }

  // ---------------- Saklar mode bebas ----------------
  freeBox.addEventListener('change', function () {
    cur().free = freeBox.checked;
    body.hidden = !freeBox.checked;
    if (!freeBox.checked) { select(null); }
    apply();
    save();
  });

  // Ganti arah kartu (mendatar / tegak): pakai susunan milik arah itu
  form.addEventListener('change', function (ev) {
    if (ev.target && ev.target.name === 'orientation') {
      select(null);
      syncFree();
      apply();
      save();
    }
  });
  form.addEventListener('submit', save);

  chips.forEach(function (b) { b.addEventListener('click', function () { select(b.getAttribute('data-role')); }); });

  // ---------------- Menggeser dan memperbesar ----------------
  function roleOf(target) {
    var t = target && target.closest ? target.closest('[data-role]') : null;
    while (t && ROLES.indexOf(t.getAttribute('data-role')) < 0) {
      t = t.parentElement && t.parentElement.closest ? t.parentElement.closest('[data-role]') : null;
    }
    return (t && card.contains(t)) ? t.getAttribute('data-role') : null;
  }

  card.addEventListener('pointerdown', function (ev) {
    if (!cur().free) { return; }
    if (document.activeElement && document.activeElement.blur) { document.activeElement.blur(); }
    if (ev.target === handle) {
      if (!selected) { return; }
      ev.preventDefault();
      drag = { mode: 'size', role: selected, id: ev.pointerId };
      try { card.setPointerCapture(ev.pointerId); } catch (e) { /* abaikan */ }
      return;
    }
    var r = roleOf(ev.target);
    if (!r) { select(null); return; }
    ev.preventDefault();
    select(r);
    var c = cur().els[r];
    drag = { mode: 'move', role: r, id: ev.pointerId, sx: ev.clientX, sy: ev.clientY, ox: c.x, oy: c.y };
    try { card.setPointerCapture(ev.pointerId); } catch (e) { /* abaikan */ }
  });

  card.addEventListener('pointermove', function (ev) {
    if (!drag || ev.pointerId !== drag.id) { return; }
    var rect = card.getBoundingClientRect();
    var c = cur().els[drag.role];
    if (drag.mode === 'move') {
      c.x = r2(clamp(drag.ox + (ev.clientX - drag.sx) / rect.width * 100, -10, 98));
      c.y = r2(clamp(drag.oy + (ev.clientY - drag.sy) / rect.height * 100, -10, 98));
    } else {
      var el = elOf(drag.role);
      if (!el) { return; }
      var er = el.getBoundingClientRect();
      c.w = r2(clamp((ev.clientX - er.left) / rect.width * 100, 4, 100));
      if (selected === drag.role) { $('ce-w').value = c.w; $('ce-w-out').textContent = Math.round(c.w) + '%'; }
    }
    applyPos(drag.role);
    place();
    if (drag.role === 'name') { refreshAccent(); }
    save();
  });

  function endDrag(ev) {
    if (!drag || (ev && ev.pointerId !== drag.id)) { return; }
    try { card.releasePointerCapture(drag.id); } catch (e) { /* abaikan */ }
    drag = null;
  }
  card.addEventListener('pointerup', endDrag);
  card.addEventListener('pointercancel', endDrag);
  window.addEventListener('resize', place);

  // Panah keyboard menggeser halus (Shift = lebih jauh)
  document.addEventListener('keydown', function (ev) {
    if (!selected || !cur().free) { return; }
    var tag = (document.activeElement && document.activeElement.tagName) || '';
    if (/^(INPUT|SELECT|TEXTAREA)$/.test(tag)) { return; }
    var step = ev.shiftKey ? 2 : 0.5, dx = 0, dy = 0;
    if (ev.key === 'ArrowLeft') { dx = -step; }
    else if (ev.key === 'ArrowRight') { dx = step; }
    else if (ev.key === 'ArrowUp') { dy = -step; }
    else if (ev.key === 'ArrowDown') { dy = step; }
    else { return; }
    ev.preventDefault();
    var c = sel();
    c.x = r2(clamp(c.x + dx, -10, 98));
    c.y = r2(clamp(c.y + dy, -10, 98));
    applyPos(selected);
    place();
    save();
  });

  // ---------------- Kotak pengaturan ----------------
  $('ce-font').addEventListener('change', function () { var c = sel(); if (!c) { return; } c.f = this.value; commit(); });
  $('ce-size').addEventListener('input', function () {
    var c = sel(); if (!c) { return; }
    c.s = r2(parseFloat(this.value) || 1);
    $('ce-size-out').textContent = String(c.s);
    commit();
  });
  $('ce-w').addEventListener('input', function () {
    var c = sel(); if (!c) { return; }
    c.w = r2(parseFloat(this.value) || 20);
    $('ce-w-out').textContent = Math.round(c.w) + '%';
    commit();
  });
  $('ce-bold').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.b = c.b ? 0 : 1; this.classList.toggle('active', !!c.b); commit(); });
  $('ce-italic').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.i = c.i ? 0 : 1; this.classList.toggle('active', !!c.i); commit(); });
  panel.querySelectorAll('[data-al]').forEach(function (b) {
    b.addEventListener('click', function () { var c = sel(); if (!c) { return; } c.a = b.getAttribute('data-al'); syncTools(); commit(); });
  });
  $('ce-color').addEventListener('input', function () { var c = sel(); if (!c) { return; } c.c = this.value.toLowerCase(); commit(); });
  $('ce-color-auto').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.c = ''; syncTools(); commit(); refreshAccent(); });
  $('ce-center').addEventListener('click', function () { var c = sel(); if (!c) { return; } c.x = r2((100 - c.w) / 2); commit(); });
  $('ce-reset').addEventListener('click', function () {
    if (!window.confirm('Kembalikan semua posisi, ukuran, dan huruf ke susunan standar untuk arah kartu ini?')) { return; }
    cur().els = freshEls(orient());
    apply();
    if (selected) { syncTools(); }
    save();
  });

  // ---------------- Awal ----------------
  syncFree();
  select(null);
  apply();
  save();
});