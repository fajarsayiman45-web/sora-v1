// NESTA-FASE13
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('board');
  if (!root) { return; }

  var url = root.getAttribute('data-url');
  var firstStatus = root.getAttribute('data-status');
  var data = {};
  try { data = JSON.parse(root.getAttribute('data-init') || '{}'); } catch (e) { data = {}; }
  var offset = (data.now ? data.now * 1000 - Date.now() : 0);   // selisih jam server dan jam perangkat

  var bar = document.getElementById('bd-bar');
  var statusEl = document.getElementById('bd-status');
  var tLabel = document.getElementById('bd-timer-label');
  var tTime = document.getElementById('bd-timer-time');

  // ---------- Susunan kartu otomatis: semua calon selalu muat tanpa geser ----------
  var GAP = 12;
  function fitBox(box) {
    var n = box.children.length;
    var w = box.clientWidth, h = box.clientHeight;
    if (!n || !w || !h) { return; }
    var ar = parseFloat(box.getAttribute('data-aspect')) || 0.8;   // lebar : tinggi kartu ideal
    var best = 1, bestScore = -1;
    for (var k = 1; k <= n; k++) {
      var rows = Math.ceil(n / k);
      var cw = (w - GAP * (k - 1)) / k;
      var ch = (h - GAP * (rows - 1)) / rows;
      var score = Math.min(cw / ar, ch);   // makin besar makin baik
      if (score > bestScore + 0.5) { bestScore = score; best = k; }
    }
    var r = Math.ceil(n / best);
    var cellW = (w - GAP * (best - 1)) / best;
    var cellH = (h - GAP * (r - 1)) / r;
    cellW = Math.max(40, Math.min(cellW, cellH * ar * 1.3));   // jangan terlalu melebar saat calon sedikit
    cellH = Math.max(40, Math.min(cellH, cellW / ar * 1.3));
    box.style.gridTemplateColumns = 'repeat(' + best + ', ' + Math.floor(cellW) + 'px)';
    box.style.gridTemplateRows = 'repeat(' + r + ', ' + Math.floor(cellH) + 'px)';
  }
  function fitAll() { root.querySelectorAll('.bd-cands').forEach(fitBox); }

  if (window.ResizeObserver) {
    var ro = new ResizeObserver(function () { window.requestAnimationFrame(fitAll); });
    root.querySelectorAll('.bd-cands').forEach(function (b) { ro.observe(b); });
  }
  window.addEventListener('resize', fitAll);
  window.addEventListener('load', fitAll);
  fitAll();

  // NESTA-FASE38 - ticker: ukuran huruf kartu dicari otomatis agar semua isi muat, animasi mulai setelah siap
  (function () {
    var box = root.querySelector('.bd-marquee');
    var track = root.querySelector('.bd-marquee-track');
    if (!box || !track) { return; }
    var SPEED = 50;   // piksel per detik. Makin besar makin cepat.

    // NESTA-FASE40 - banner berhenti HANYA selama benar-benar disentuh (jari menempel) atau tombol mouse ditahan,
    // lalu berjalan lagi otomatis setelah dilepas. Sentuhan tidak sengaja / kursor yang diam di atas banner
    // tidak lagi membuat banner berhenti terus.
    (function () {
      var RESUME_MS = 600;     // jeda sebelum jalan lagi setelah dilepas (milidetik)
      var SAFETY_MS = 20000;   // pengaman: jika sinyal "dilepas" hilang, jalan lagi setelah 20 detik
      var pressed = false, t = 0, safety = 0;
      function stop() {
        pressed = true;
        window.clearTimeout(t);
        window.clearTimeout(safety);
        track.classList.add('hold');
        safety = window.setTimeout(release0, SAFETY_MS);
      }
      function go(ms) {
        window.clearTimeout(t);
        t = window.setTimeout(function () {
          if (!pressed) { window.clearTimeout(safety); track.classList.remove('hold'); }
        }, ms);
      }
      function lift() { if (pressed) { pressed = false; go(RESUME_MS); } }
      function release0() { pressed = false; go(0); }
      box.addEventListener('pointerdown', stop);
      ['pointerup', 'pointercancel', 'touchend', 'touchcancel', 'mouseup', 'dragend'].forEach(function (n) {
        window.addEventListener(n, lift, { passive: true });
      });
      window.addEventListener('blur', release0);
      document.addEventListener('visibilitychange', function () { if (document.hidden) { release0(); } });
    })();

    function fits(c) { return c.scrollHeight <= c.clientHeight + 1 && c.scrollWidth <= c.clientWidth + 1; }

    function fitOne(s) {
      var copy = s.querySelector('.mq-copy'), ph = s.querySelector('.mq-photos');
      var H = s.clientHeight;
      if (!copy || !ph || H < 80) { return null; }
      var pw = ph.getBoundingClientRect().width;
      var maxW = Math.max(pw + 360, box.clientWidth * 0.94);
      var start = Math.max(14, Math.min(34, Math.round(H / 26)));
      var good = Math.max(13, start * 0.62);
      var mults = [0.8, 1, 1.25, 1.5, 1.8], best = null;
      for (var i = 0; i < mults.length; i++) {
        var w = Math.min(Math.round(pw + Math.max(380, H * mults[i])), maxW);
        s.style.width = w + 'px';
        var found = 0;
        for (var fs = start; fs >= 9; fs -= 0.5) {
          copy.style.setProperty('--mq-fs', fs + 'px');
          if (fits(copy)) { found = fs; break; }
        }
        if (found && (!best || found > best.fs)) { best = { w: w, fs: found }; }
        if (found >= good) { break; }
      }
      if (!best) { best = { w: parseFloat(s.style.width) || 640, fs: 9 }; }
      s.style.width = best.w + 'px';
      copy.style.setProperty('--mq-fs', best.fs + 'px');
      return best;
    }

    function layout() {
      var g = track.querySelectorAll('.bd-marquee-group');
      if (g.length < 2) { return; }
      var a = g[0].querySelectorAll('.mq-cand'), b = g[1].querySelectorAll('.mq-cand');
      for (var i = 0; i < a.length; i++) {
        var r = fitOne(a[i]);
        if (r && b[i]) {
          b[i].style.width = r.w + 'px';
          var c2 = b[i].querySelector('.mq-copy');
          if (c2) { c2.style.setProperty('--mq-fs', r.fs + 'px'); }
        }
      }
      var w = g[0].getBoundingClientRect().width;
      if (w > 0) { track.style.animationDuration = Math.max(30, w / SPEED) + 's'; }
      track.classList.add('run');
    }

    var pending = 1, fired = false;
    function ready() { pending--; if (pending <= 0 && !fired) { fired = true; layout(); } }
    Array.prototype.forEach.call(track.querySelectorAll('img'), function (im) {
      if (im.complete) { return; }
      pending++;
      im.addEventListener('load', ready);
      im.addEventListener('error', ready);
    });
    if (document.fonts && document.fonts.ready) { pending++; document.fonts.ready.then(ready); }
    window.setTimeout(function () { if (!fired) { fired = true; layout(); } }, 4000);
    ready();

    var rt = 0, lastH = box.clientHeight;
    window.addEventListener('resize', function () {
      window.clearTimeout(rt);
      rt = window.setTimeout(function () {
        if (Math.abs(box.clientHeight - lastH) > 8) { lastH = box.clientHeight; layout(); }
      }, 300);
    });
  })();

  // ---------- Hitung mundur ----------
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(sec) {
    sec = Math.max(0, Math.floor(sec));
    var d = Math.floor(sec / 86400); sec %= 86400;
    var t = pad(Math.floor(sec / 3600)) + ':' + pad(Math.floor((sec % 3600) / 60)) + ':' + pad(sec % 60);
    return d > 0 ? d + ' hari ' + t : t;
  }
  function tick() {
    if (!tLabel || !tTime || !data.status) { return; }
    var now = (Date.now() + offset) / 1000;
    var label = '', left = null;
    if (data.status === 'active') {
      if (now < data.start) { label = 'Dimulai dalam'; left = data.start - now; }
      else if (now < data.end) { label = 'Berakhir dalam'; left = data.end - now; }
      else { label = 'Waktu pemilihan habis'; }
    } else if (data.status === 'scheduled') {
      if (now < data.start) { label = 'Mulai dalam'; left = data.start - now; }
      else { label = 'Menunggu dimulai panitia'; }
    } else if (data.status === 'published') {
      label = 'Hasil sudah dibuka';
    } else {
      label = 'Pemilihan telah ditutup';
    }
    tLabel.textContent = label;
    tTime.hidden = (left === null);
    if (left !== null) { tTime.textContent = fmt(left); }
  }

  // ---------- Data langsung ----------
  function render(d) {
    data = d;
    if (d.now) { offset = d.now * 1000 - Date.now(); }
    // Status berubah (mis. ditutup panitia): muat ulang agar tombol Lihat Hasil ikut berubah
    if (d.status && d.status !== firstStatus) { window.location.reload(); return; }
    root.querySelectorAll('[data-bind]').forEach(function (el) {
      var k = el.getAttribute('data-bind');
      if (d[k] !== undefined) { el.textContent = d[k]; }
    });
    if (bar) { bar.value = parseFloat(d.pct) || 0; }
    if (statusEl) {
      statusEl.className = 'badge ' + (d.status_badge || '');
      statusEl.textContent = d.status_label || '';
    }
    tick();
  }
  function load() {
    fetch(url, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(render)
      .catch(function () {
        var u = root.querySelector('[data-bind="updated"]');
        if (u) { u.textContent = 'gagal memuat'; }
      });
  }
  tick();
  setInterval(tick, 1000);
  setInterval(load, 10000);

  // ---------- Layar penuh ----------
  var fs = document.getElementById('bd-full');
  function toggleFull() {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  }
  if (fs) { fs.addEventListener('click', toggleFull); }
  document.addEventListener('keydown', function (ev) {
    if ((ev.key === 'f' || ev.key === 'F') && !document.querySelector('dialog[open]')) { toggleFull(); }
  });
  document.addEventListener('fullscreenchange', function () {
    if (fs) { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; }
    window.requestAnimationFrame(fitAll);
  });

  // ---------- Jendela visi dan misi ----------
  root.querySelectorAll('[data-dlg]').forEach(function (card) {
    var dlg = document.getElementById(card.getAttribute('data-dlg'));
    if (!dlg || typeof dlg.showModal !== 'function') { return; }
    function open() { dlg.showModal(); }
    card.addEventListener('click', open);
    card.addEventListener('keydown', function (ev) {
      if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); open(); }
    });
    dlg.addEventListener('click', function (ev) { if (ev.target === dlg) { dlg.close(); } });
  });
});