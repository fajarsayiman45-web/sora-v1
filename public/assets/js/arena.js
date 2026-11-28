// NESTA-FASE32 - Dramatic Election Arena
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('arena');
  if (!root) { return; }
  var d = root.dataset, data = null;
  try { data = JSON.parse(d.json || 'null'); } catch (e) { data = null; }

  function byId(id) { return document.getElementById(id); }
  function el(tag, cls, text) {
    var x = document.createElement(tag);
    if (cls) { x.className = cls; }
    if (text !== undefined) { x.textContent = text; }
    return x;
  }
  function wait(ms, fn) { return window.setTimeout(fn, ms); }
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function fmt(n) { try { return Number(n).toLocaleString('id-ID'); } catch (e) { return String(n); } }
  function raf(fn) { return window.requestAnimationFrame(fn); }

  var panels = {};
  root.querySelectorAll('[data-step]').forEach(function (p) { panels[p.getAttribute('data-step')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }

  if (!data || !data.cats || !data.cats.length) {
    var im = byId('ar-intro-sub'); if (im) { im.textContent = 'Belum ada kategori atau data untuk ditampilkan.'; }
    var sb = byId('ar-start'); if (sb) { sb.hidden = true; }
    return;
  }

  var mode = data.mode, S = data.settings || {}, cats = data.cats, N = cats.length, idx = 0;
  var speedMul = ({ slow: 1.7, normal: 1, fast: 0.45 })[S.speed] || 1;
  var muted = false, bgm = null, champ = null, winA = null;

  // =====================================================================
  //  SUARA (WebAudio, tanpa berkas)
  // =====================================================================
  var ctx = null, noiseBuf = null;
  function audio() {
    if (!ctx) { var C = window.AudioContext || window.webkitAudioContext; if (C) { try { ctx = new C(); } catch (e) { ctx = null; } } }
    if (ctx && ctx.state === 'suspended') { try { ctx.resume(); } catch (e) { /* abaikan */ } }
    return ctx;
  }
  function tone(freq, dur, vol, type, delay, endFreq) {
    if (muted) { return; }
    var c = audio(); if (!c) { return; }
    try {
      var t = c.currentTime + (delay || 0), o = c.createOscillator(), g = c.createGain();
      o.type = type || 'sine'; o.frequency.setValueAtTime(freq, t);
      if (endFreq) { o.frequency.exponentialRampToValueAtTime(endFreq, t + dur); }
      g.gain.setValueAtTime(vol || 0.08, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      o.connect(g); g.connect(c.destination); o.start(t); o.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function noise(dur, vol, ftype, f0, f1, delay) {
    if (muted) { return; }
    var c = audio(); if (!c) { return; }
    try {
      if (!noiseBuf) {
        noiseBuf = c.createBuffer(1, c.sampleRate * 2, c.sampleRate);
        var ch = noiseBuf.getChannelData(0);
        for (var i = 0; i < ch.length; i++) { ch[i] = Math.random() * 2 - 1; }
      }
      var t = c.currentTime + (delay || 0), s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
      s.buffer = noiseBuf; s.loop = true; f.type = ftype;
      f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur);
      g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      s.connect(f); f.connect(g); g.connect(c.destination); s.start(t); s.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function thump(v, delay) { tone(80, 0.25, v || 0.35, 'sine', delay, 40); }
  function boom(v) { var x = v || 0.5; tone(90, 1.3, x, 'sine', 0, 28); noise(1.0, x * 0.7, 'lowpass', 1200, 60, 0); }
  function roll(ms) { var n = Math.floor(ms / 62); for (var i = 0; i < n; i++) { var v = 0.05 + 0.25 * (i / n); noise(0.07, v, 'highpass', 1800, 1800, i * 0.062); if (i % 2 === 0) { thump(v * 0.8, i * 0.062); } } }
  function fanfare() {
    [523, 659, 784, 1047].forEach(function (f, i) { tone(f, 0.55, 0.12, 'triangle', i * 0.17); });
    tone(1047, 1.5, 0.1, 'triangle', 0.7); tone(784, 1.5, 0.08, 'triangle', 0.7); tone(523, 1.5, 0.08, 'triangle', 0.7);
    noise(1.6, 0.18, 'highpass', 3000, 7000, 0.6);
  }
  function mk(src, loop, vol) { if (!src) { return null; } var a = new Audio(); a.preload = 'auto'; a.loop = loop; a.volume = vol; a.src = src; return a; }
  function play(a) { if (a && !a.error && !muted) { var p = a.play(); if (p && p.catch) { p.catch(function () {}); } } }
  function stopA(a) { if (a) { try { a.pause(); a.currentTime = 0; } catch (e) { /* abaikan */ } } }

  // =====================================================================
  //  EFEK VISUAL
  // =====================================================================
  function flash() { var f = byId('ar-flash'); if (!f) { return; } f.classList.add('on'); wait(70, function () { f.classList.remove('on'); }); }
  function confetti(n) {
    var layer = byId('ar-confetti'); if (!layer) { return; }
    var pal = ['#f2d28b', '#34d399', '#38bdf8', '#a78bfa', '#f472b6', '#facc15'];
    for (var i = 0; i < n; i++) {
      var c = el('div', 'ar-piece');
      c.style.left = (Math.random() * 100) + '%'; c.style.backgroundColor = pal[i % pal.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's'; c.style.animationDelay = (Math.random() * 1.3) + 's';
      layer.appendChild(c);
    }
    wait(9500, function () { layer.textContent = ''; });
  }

  // =====================================================================
  //  KLASEMEN DINAMIS
  // =====================================================================
  var rows = [], opts = [], cur = null, counts = [], prevPos = [], rowH = 56, ready = false, lastOver = 0, overT = 0;

  function initial(o) { return (o.name || '?').charAt(0).toUpperCase(); }

  function buildBoard(c) {
    cur = c; opts = c.options; rows = [];
    var holder = byId('ar-board'); holder.textContent = ''; holder.classList.add('noanim');
    opts.forEach(function (o, i) {
      var r = el('div', 'ar-row');
      var rk = el('span', 'ar-rk', '#' + (i + 1));
      var ph = el('span', 'ar-ph'); ph.style.borderColor = o.color;
      if (o.photos && o.photos.length) {
        var img = el('img'); img.alt = '';
        img.addEventListener('error', function () { img.hidden = true; ph.textContent = initial(o); });
        img.src = o.photos[0]; ph.appendChild(img);
      } else { ph.textContent = initial(o); }
      var no = el('span', 'ar-no', pad(o.number)); no.style.background = o.color;
      var mid = el('div', 'ar-mid'), nm = el('div', 'ar-nm', o.name), bar = el('div', 'ar-bar'), fill = el('span');
      fill.style.background = o.color; bar.appendChild(fill); mid.appendChild(nm); mid.appendChild(bar);
      var v = el('span', 'ar-v', '0'), p = el('span', 'ar-p', '0.0%'), mv = el('span', 'ar-mv', '');
      [rk, ph, no, mid, v, p, mv].forEach(function (x) { r.appendChild(x); });
      holder.appendChild(r);
      rows.push({ r: r, rk: rk, v: v, p: p, fill: fill, mv: mv, t: 0 });
    });
    counts = opts.map(function () { return 0; });
    prevPos = opts.map(function (_, i) { return i; });
    ready = false;
    size();
    view(counts);
    raf(function () { raf(function () { holder.classList.remove('noanim'); }); });
  }

  function size() {
    var wrap = byId('ar-boardwrap'), n = rows.length; if (!n) { return; }
    var h = wrap.clientHeight || 400;
    rowH = Math.max(46, Math.floor(h / n));
    byId('ar-board').style.height = (rowH * n) + 'px';
    rows.forEach(function (x) { x.r.style.height = (rowH - 8) + 'px'; });
    if (counts.length) { view(counts); }
  }
  if (window.ResizeObserver) { new ResizeObserver(function () { raf(size); }).observe(byId('ar-boardwrap')); }
  window.addEventListener('resize', function () { raf(size); });

  function order(cs) {
    var ix = cs.map(function (_, i) { return i; });
    ix.sort(function (a, b) { return (cs[b] - cs[a]) || (opts[a].number - opts[b].number); });
    return ix;
  }
  function sum(a) { return a.reduce(function (s, x) { return s + x; }, 0); }

  function tension(diffPct) {
    if (diffPct <= 2) { return ['PERSAINGAN SENGIT!', 1]; }
    if (diffPct <= 5) { return ['SELISIH SEMAKIN TIPIS!', 2]; }
    if (diffPct <= 15) { return ['KANDIDAT MULAI UNGGUL!', 3]; }
    if (diffPct <= 30) { return ['DOMINASI MULAI TERLIHAT!', 4]; }
    return ['KEUNGGULAN SANGAT BESAR!', 5];
  }
  function setMode(diffPct) {
    var close = diffPct <= 5;
    root.classList.toggle('ar-closemode', close); root.classList.toggle('ar-dommode', !close);
    byId('ar-modebadge').textContent = close ? 'Close Race Mode' : 'Dominant Victory Mode';
  }
  function finalDiff(c) {
    var v = c.options.map(function (o) { return o.votes; }).sort(function (a, b) { return b - a; });
    var t = sum(v); if (v.length < 2 || t === 0) { return 100; }
    return (v[0] - v[1]) / t * 100;
  }

  function view(cs) {
    if (mystOn) { counts = cs; return; }   // NESTA-FASE34: papan dibekukan saat masa misterius
    counts = cs;
    var ix = order(cs), total = sum(cs), pos = [];
    ix.forEach(function (oi, p) { pos[oi] = p; });
    var topClear = cs.length < 2 || cs[ix[0]] > cs[ix[1]];
    rows.forEach(function (x, i) {
      var rank = 1; for (var j = 0; j < cs.length; j++) { if (cs[j] > cs[i]) { rank++; } }
      var pc = total ? cs[i] / total * 100 : 0;
      x.rk.textContent = '#' + rank;
      x.v.textContent = fmt(cs[i]);
      x.p.textContent = (Math.round(pc * 10) / 10).toFixed(1) + '%';
      x.fill.style.width = pc + '%';
      x.r.style.transform = 'translateY(' + (pos[i] * rowH) + 'px)';
      x.r.style.zIndex = String(100 - pos[i]);
      x.r.classList.toggle('lead', pos[i] === 0 && cs[i] > 0 && topClear);
      var dlt = prevPos[i] - pos[i];
      if (dlt !== 0 && ready) {
        x.mv.textContent = dlt > 0 ? '\u25B2' : '\u25BC'; x.mv.className = 'ar-mv ' + (dlt > 0 ? 'up' : 'down');
        window.clearTimeout(x.t); x.t = wait(1600, function () { x.mv.textContent = ''; });
      }
    });
    overtake(pos);
    prevPos = pos;

    var act = data.active || 0;
    byId('ar-total').textContent = fmt(total);
    byId('ar-part').textContent = 'dari ' + fmt(act) + ' pemilih';
    byId('ar-pct').textContent = (act ? Math.round(total / act * 1000) / 10 : 0) + '%';
    var second = ix.length > 1 ? cs[ix[1]] : 0;
    byId('ar-gap').textContent = fmt(Math.max(0, cs[ix[0]] - second));
    byId('ar-lead').textContent = (total > 0 && topClear) ? '#' + pad(opts[ix[0]].number) : (total > 0 ? 'Seri' : '-');

    var nr = byId('ar-narr'), lv = 0, txt = '\u00A0';
    if (opts.length < 2) { txt = 'CALON TUNGGAL'; }
    else if (total === 0) { txt = 'MENUNGGU SUARA MASUK...'; }
    else { var t = tension((cs[ix[0]] - second) / total * 100); txt = t[0]; lv = t[1]; if (mode === 'live') { setMode((cs[ix[0]] - second) / total * 100); } }
    nr.textContent = txt; nr.className = 'ar-narr' + (lv ? ' lv' + lv : '');
  }

  function overtake(pos) {
    if (!ready) { return; }
    var up = -1, dn = -1, i, j;
    for (i = 0; i < pos.length; i++) { if (pos[i] < prevPos[i] && pos[i] <= 2 && (up < 0 || pos[i] < pos[up])) { up = i; } }
    if (up < 0) { return; }
    for (j = 0; j < pos.length; j++) { if (pos[j] > prevPos[j] && prevPos[j] >= pos[up] && (dn < 0 || prevPos[j] < prevPos[dn])) { dn = j; } }
    var now = Date.now(); if (now - lastOver < 1900) { return; } lastOver = now;
    var box = byId('ar-over'); box.textContent = '';
    box.appendChild(el('div', 'ar-over-h', 'PERUBAHAN PERINGKAT!'));
    var u = el('div', 'ar-over-up', '\u2191 #' + pad(opts[up].number) + ' ' + opts[up].name);
    u.appendChild(el('small', null, 'Naik dari posisi ' + (prevPos[up] + 1) + ' ke posisi ' + (pos[up] + 1)));
    box.appendChild(u);
    if (dn >= 0) {
      var w = el('div', 'ar-over-dn', '\u2193 #' + pad(opts[dn].number) + ' ' + opts[dn].name);
      w.appendChild(el('small', null, 'Turun dari posisi ' + (prevPos[dn] + 1) + ' ke posisi ' + (pos[dn] + 1)));
      box.appendChild(w);
    }
    box.hidden = false; tone(660, 0.12, 0.05, 'triangle'); tone(990, 0.18, 0.05, 'triangle', 0.12);
    window.clearTimeout(overT); overT = wait(3300, function () { box.hidden = true; });
  }

  function setBadge(kind) {
    var b = byId('ar-badge');
    b.textContent = kind; b.className = 'ar-badge' + (kind === 'FINAL' ? ' final' : '');
  }
  function setHead(c) {
    byId('ar-title').textContent = data.election;
    byId('ar-catline').textContent = c.name + (N > 1 ? '  \u2022  Perhitungan ' + (idx + 1) + ' dari ' + N : '');
  }

  // =====================================================================
  //  MODE HASIL / SIMULASI: menghitung surat suara satu per satu
  // =====================================================================
  function startCat() {
    root.classList.remove('dark', 'hot');
    var c = cats[idx];
    endMyst(); show('board'); setHead(c); setMode(finalDiff(c)); setBadge('LIVE');
    byId('ar-bnext').hidden = true;
    buildBoard(c);
    var ballots = [];
    c.options.forEach(function (o, i) { for (var k = 0; k < o.votes; k++) { ballots.push(i); } });
    for (var i = ballots.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = ballots[i]; ballots[i] = ballots[j]; ballots[j] = t; }
    var T = ballots.length;
    if (T === 0) { wait(1200, function () { afterCount(c); }); return; }
    var cs = c.options.map(function () { return 0; }), shown = 0;
    var dur = Math.max(4000, Math.min(24000, Math.max(9000, T * 90)) * speedMul);
    var t0 = null, lastTick = 0, lastBeat = 0;
    function curve(p) { return p < 0.7 ? (p / 0.7) * 0.85 : 0.85 + ((p - 0.7) / 0.3) * 0.15; }
    function frame(ts) {
      if (t0 === null) { t0 = ts; }
      var p = Math.min(1, (ts - t0) / dur), target = p >= 1 ? T : Math.floor(curve(p) * T);
      while (shown < target) { cs[ballots[shown]]++; shown++; }
      if (p > 0.05) { ready = true; }
      if (p >= MYST) { startMyst(); } else { view(cs.slice()); }
      if (p < 1 && ts - lastTick > 90) { tone(240 + p * 700, 0.05, 0.02, 'triangle'); lastTick = ts; }
      if (p > 0.82 && p < 1 && ts - lastBeat > 600) { thump(0.3); thump(0.2, 0.17); lastBeat = ts; root.classList.add('hot'); }
      if (p < 1) { raf(frame); return; }
      root.classList.remove('hot'); ready = false;
      view(c.options.map(function (o) { return o.votes; }));
      setBadge(mystOn ? 'DIKUNCI' : 'FINAL'); boom(0.4);
      wait(1600, function () { afterCount(c); });
    }
    raf(frame);
  }

  // NESTA-FASE34: masa misterius - di bagian akhir hitungan angka disembunyikan dan urutan diacak
  var mystOn = false, mystTimer = 0;
  var MYST = (S.reveal === false) ? 2 : 0.8;   // 0.8 = misterius dimulai di 80% hitungan. Ubah angka ini bila perlu.
  function shuffleRows() {
    var n = rows.length, ix = [], i, j, t;
    for (i = 0; i < n; i++) { ix.push(i); }
    for (i = n - 1; i > 0; i--) { j = Math.floor(Math.random() * (i + 1)); t = ix[i]; ix[i] = ix[j]; ix[j] = t; }
    rows.forEach(function (x, k) {
      x.r.style.transform = 'translateY(' + (ix[k] * rowH) + 'px)';
      x.fill.style.width = (25 + Math.random() * 65) + '%';
    });
    tone(300 + Math.random() * 300, 0.08, 0.03, 'triangle');
  }
  function startMyst() {
    if (mystOn) { return; }
    mystOn = true;
    root.classList.add('ar-mystery');
    setBadge('???');
    var nr = byId('ar-narr'); nr.textContent = 'PERHITUNGAN DIKUNCI... TEBAK SIAPA PEMENANGNYA!'; nr.className = 'ar-narr lv3';
    byId('ar-lead').textContent = '?'; byId('ar-gap').textContent = '???'; byId('ar-over').hidden = true;
    rows.forEach(function (x) {
      x.v.textContent = '???'; x.p.textContent = '??%'; x.rk.textContent = '#?'; x.mv.textContent = '';
      x.r.classList.remove('lead');
    });
    flash(); boom(0.5);
    shuffleRows();
    mystTimer = window.setInterval(shuffleRows, 1100);
  }
  function stopShuffle() { window.clearInterval(mystTimer); }
  function endMyst() {
    stopShuffle();
    if (!mystOn) { return; }
    mystOn = false;
    root.classList.remove('ar-mystery');
  }

  function afterCount(c) {
    if (S.reveal === false) {
      var b = byId('ar-bnext'); b.textContent = labelNext(); b.hidden = false; return;
    }
    suspense(c);
  }
  function labelNext() { return idx < N - 1 ? 'Lanjut ke Perhitungan ' + (idx + 2) : 'Lihat Hasil Final'; }
  function goNext() { stopA(champ); idx++; if (idx < N) { startCat(); } else { showFinal(); } }
  byId('ar-bnext').addEventListener('click', goNext);
  byId('ar-next').addEventListener('click', goNext);

  // =====================================================================
  //  SUSPENSE
  // =====================================================================
  function suspense(c) {
    stopShuffle();   // NESTA-FASE34
    show('suspense'); root.classList.add('dark');
    var box = byId('ar-sil'); box.textContent = '';
    c.options.forEach(function () { box.appendChild(el('div', 'ar-sil-c', '?')); });
    var n = parseInt(S.countdown, 10) || 10, num = byId('ar-cd');
    function bump() { num.classList.remove('tick'); void num.offsetWidth; num.classList.add('tick'); }
    num.textContent = n; bump(); thump(0.35); thump(0.22, 0.16);
    var tm = window.setInterval(function () {
      n--; num.textContent = n; bump();
      if (n > 0) { thump(0.3 + 0.25 * (1 - n / (parseInt(S.countdown, 10) || 10))); thump(0.2, 0.16); return; }
      window.clearInterval(tm); boom(0.7); noise(1.2, 0.2, 'bandpass', 400, 5000, 0);
      wait(500, function () { grand(c); });
    }, 1000);
  }

  // =====================================================================
  //  GRAND REVEAL
  // =====================================================================
  function rankOf(list, o) { var r = 1; list.forEach(function (x) { if (x.votes > o.votes) { r++; } }); return r; }

  function buildPodium(n) {
    var box = byId('ar-podium'); box.textContent = '';
    var ids = n >= 3 ? ['p2', 'p1', 'p3'] : (n === 2 ? ['p2', 'p1'] : ['p1']);
    ids.forEach(function (k) {
      var p = el('div', 'ar-pod ' + k); p.id = 'pod-' + k;
      p.appendChild(el('div', 'ar-pod-name', '')); p.appendChild(el('div', 'ar-pod-bar', k.charAt(1)));
      box.appendChild(p);
    });
  }
  function fillPod(pos, name) {
    var p = byId('pod-p' + pos); if (!p) { return; }
    p.firstChild.textContent = name; p.classList.add('on');
  }
  function photoBlock(o, big) {
    var wrap = el('div', 'ar-w-phs'), ph = (o.photos || []).slice(0, 2);
    if (!ph.length) { wrap.appendChild(el('div', 'ar-w-init', initial(o))); return wrap; }
    ph.forEach(function (u) { var im = el('img', 'ar-w-ph'); im.alt = ''; im.addEventListener('error', function () { im.hidden = true; }); im.src = u; wrap.appendChild(im); });
    return wrap;
  }
  // NESTA-FASE37: mahkota emas beranimasi untuk Juara 1
  function crown() {
    var w = el('div', 'ar-crown');
    w.appendChild(el('span', 'ar-crown-shape'));
    for (var k = 0; k < 3; k++) { w.appendChild(el('i', 'ar-crown-gem')); }
    return w;
  }
  // NESTA-FASE37: mahkota yang jatuh dan nyangkut di pojok kanan atas foto
  function crownEl() {
    var w = el('span', 'crown-drop');
    w.appendChild(el('span', 'crown-shape'));
    return w;
  }
  function putCard(label, o, tieCls, champ) {
    var card = byId('ar-rcard'); card.textContent = '';
    card.classList.toggle('ar-champ', !!champ);
    if (champ) { card.appendChild(crown()); }
    var lb = el('div', 'ar-w-label' + (tieCls ? ' tie' : ''), label); card.appendChild(lb);
    var pb = photoBlock(o);
    if (label === 'PEMENANG') { pb.appendChild(crownEl()); }   // NESTA-FASE37
    card.appendChild(pb);
    card.appendChild(el('div', 'ar-w-name', 'No. ' + o.number + '  ' + o.name));
    var v = el('div', 'ar-w-votes'); v.appendChild(el('b', null, fmt(o.votes) + ' suara')); v.appendChild(document.createTextNode(' (' + o.pct + '%)'));
    card.appendChild(v);
    card.style.animation = 'none'; void card.offsetWidth; card.style.animation = '';
  }

  function grand(c) {
    show('reveal'); root.classList.add('dark');
    byId('ar-rcat').textContent = c.name;
    var card = byId('ar-rcard'); card.textContent = '';
    var nx = byId('ar-next'); nx.hidden = true;
    card.classList.remove('ar-champ');   // NESTA-FASE37
    var sorted = c.options.slice().sort(function (a, b) { return (b.votes - a.votes) || (a.number - b.number); });
    var n = sorted.length;
    buildPodium(n);
    if (c.total === 0) { card.appendChild(el('div', 'ar-w-name', 'Belum ada suara masuk')); finishReveal(); return; }
    var seq = []; for (var p = Math.min(n, 3); p >= 2; p--) { seq.push(p); }   // NESTA-FASE33: maksimal peringkat 3, 2, lalu juara 1
    if (n <= 2) { seq = []; }   // 2 kandidat: langsung ke juara 1
    var i = 0;
    function step() {
      if (i >= seq.length) { finale(); return; }
      var pos = seq[i++], o = sorted[pos - 1], r = rankOf(sorted, o);
      putCard('JUARA ' + pos, o, false);   // NESTA-FASE37: label mengikuti podium (posisi), bukan peringkat seri
      thump(0.4); tone(440 + (n - pos) * 60, 0.3, 0.08, 'triangle');
      if (pos <= 3) { fillPod(pos, o.name); boom(0.3); }
      wait(Math.max(900, (pos <= 3 ? 2800 : 1700) * speedMul), step);
    }
    function finale() {   // NESTA-FASE33: winner.mp3 + kata-kata yang pas dengan durasinya
      card.textContent = '';
      stopA(bgm);
      card.appendChild(el('div', 'ar-w-label', 'JUARA 1'));
      var wt = el('div', 'ar-w-words', '\u00A0'); card.appendChild(wt);
      var lines = [
        [0,    'Seluruh perjuangan berujung di sini...'],
        [0.20, 'Satu nama akan tercatat dalam sejarah sekolah...'],
        [0.42, 'Sorak sorai sudah menanti pemiliknya...'],
        [0.64, 'Jantung berdegup semakin kencang...'],
        [0.82, 'Inilah juara kita!']
      ];
      var timers = [], moved = false, safety = 0;
      function say(t, last) {
        wt.textContent = t;
        wt.classList.remove('say'); void wt.offsetWidth; wt.classList.add('say');
        thump(last ? 0.55 : 0.3);
        if (last) { flash(); }
      }
      function clearAll() { timers.forEach(function (x) { window.clearTimeout(x); }); timers = []; }
      function schedule(ms) {
        lines.forEach(function (l, i) {
          timers.push(wait(Math.round(ms * l[0]), function () { say(l[1], i === lines.length - 1); }));
        });
      }
      function go() { if (moved) { return; } moved = true; clearAll(); window.clearTimeout(safety); winner(); }
      function synth() {   // cadangan bila winner.mp3 tidak ada
        if (moved) { return; }
        clearAll(); roll(3400); schedule(3400);
        window.clearTimeout(safety); safety = wait(3500, go);
      }
      if (winA && !winA.error && !muted) {
        try { winA.currentTime = 0; } catch (e) { /* abaikan */ }
        winA.volume = 1; winA.onended = go; winA.onerror = synth;
        var pr = winA.play(); if (pr && pr.catch) { pr.catch(synth); }
        var len = (isFinite(winA.duration) && winA.duration > 0) ? winA.duration * 1000 : 10000;
        schedule(len);
        safety = wait(len + 2500, go);
      } else { synth(); }
    }
    function winner() {
      var ws = sorted.filter(function (o) { return o.winner; });
      card.textContent = '';
      if (c.tie || ws.length > 1) {
        card.classList.add('ar-champ'); card.appendChild(crown());   // NESTA-FASE37
        card.appendChild(el('div', 'ar-w-label tie', 'SERI'));
        var ph = el('div', 'ar-w-phs');
        ws.forEach(function (o) { ph.appendChild(photoBlock(o)); });
        card.appendChild(ph);
        card.appendChild(el('div', 'ar-w-name', ws.map(function (o) { return o.name; }).join(' / ')));
        card.appendChild(el('div', 'ar-w-votes', 'Perolehan suara sama'));
        fillPod(1, ws.map(function (o) { return o.name; }).join(' / '));
      } else {
        putCard('PEMENANG', sorted[0], false, true);   // NESTA-FASE37: foto besar + mahkota
        wait(1100, function () { thump(0.4); tone(1500, 0.12, 0.05, 'triangle'); });   // NESTA-FASE37: bunyi mahkota menumbuk
        fillPod(1, sorted[0].name);
        if (n === 2) { fillPod(2, sorted[1].name); }
      }
      flash(); boom(0.55); fanfare(); confetti(c.tie ? 50 : 170); play(champ);
      finishReveal();
    }
    function finishReveal() {
      wait(900, function () { nx.textContent = labelNext(); nx.hidden = false; try { nx.focus(); } catch (e) { /* abaikan */ } });
    }
    wait(700, step);
  }

  // =====================================================================
  //  FINAL RESULT
  // =====================================================================
  function showFinal() {
    endMyst();   // NESTA-FASE34
    stopA(champ); root.classList.remove('dark', 'hot');
    show('final');
    byId('ar-final-badge').textContent = mode === 'demo' ? 'SIMULASI' : 'FINAL RESULT';
    byId('ar-final-title').textContent = data.election;
    var meta = [];
    meta.push('Status: ' + (mode === 'demo' ? 'SIMULASI (bukan hasil resmi)' : 'FINAL'));
    meta.push('Pemilihan ditutup: ' + data.closed);
    if (data.opened) { meta.push('Hasil dibuka: ' + data.opened); }
    meta.push('Pemilih ikut memilih: ' + fmt(data.voted) + ' dari ' + fmt(data.active) + ' (' + data.pct + '%)');
    byId('ar-final-meta').textContent = meta.join('  \u2022  ');
    var body = byId('ar-final-body'); body.textContent = '';
    cats.forEach(function (c) {
      var h = el('div', 'ar-fcat', c.name); h.appendChild(el('small', null, fmt(c.total) + ' suara sah')); body.appendChild(h);
      var tb = el('table', 'ar-ft'), th = el('thead'), hr = el('tr');
      ['Peringkat', 'No.', 'Kandidat', 'Suara', '%'].forEach(function (t, k) { hr.appendChild(el('th', k > 2 ? 'num' : null, t)); });
      th.appendChild(hr); tb.appendChild(th);
      var tbody = el('tbody'), sorted = c.options.slice().sort(function (a, b) { return (b.votes - a.votes) || (a.number - b.number); });
      sorted.forEach(function (o) {
        var tr = el('tr', o.winner && c.total > 0 ? 'w' : null);
        tr.appendChild(el('td', null, String(rankOf(sorted, o)))); tr.appendChild(el('td', null, pad(o.number)));
        var td = el('td');
        if (o.photos && o.photos.length) { var im = el('img', 'mini'); im.alt = ''; im.addEventListener('error', function () { im.hidden = true; }); im.src = o.photos[0]; td.appendChild(im); }
        td.appendChild(document.createTextNode(o.name)); tr.appendChild(td);
        tr.appendChild(el('td', 'num', fmt(o.votes))); tr.appendChild(el('td', 'num', o.pct + '%'));
        tbody.appendChild(tr);
      });
      tb.appendChild(tbody); body.appendChild(tb);
    });
  }
  byId('ar-print').addEventListener('click', function () { window.print(); });
  byId('ar-again').addEventListener('click', function () { window.location.reload(); });

  // =====================================================================
  //  MODE LIVE (opsional): polling tiap 5 detik
  // =====================================================================
  var liveTimer = 0, tweenId = 0;
  function tweenTo(target) {
    var from = counts.slice(), t0 = null, id = ++tweenId;
    function f(ts) {
      if (id !== tweenId) { return; }
      if (t0 === null) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / 1800), e = 1 - Math.pow(1 - k, 3);
      view(from.map(function (v, i) { return Math.round(v + (target[i] - v) * e); }));
      if (k < 1) { raf(f); }
    }
    raf(f);
  }
  function selectCat(i) {
    idx = i; var c = cats[i];
    setHead(c); setBadge('LIVE'); buildBoard(c); ready = true;
    view(c.options.map(function (o) { return o.votes; }));
    setMode(finalDiff(c));
    byId('ar-tabs').querySelectorAll('.ar-tab').forEach(function (b, k) { b.classList.toggle('active', k === i); });
  }
  function stopLive(msg) {
    window.clearInterval(liveTimer);
    var nr = byId('ar-narr'); nr.textContent = msg; nr.className = 'ar-narr lv2'; setBadge('FINAL');
  }
  function poll() {
    fetch(d.liveUrl, { credentials: 'same-origin', cache: 'no-store' })
      .then(function (r) { if (!r.ok) { throw new Error('x'); } return r.json(); })
      .then(function (j) {
        if (!j.ok || j.status !== 'active') { stopLive('VOTING DITUTUP. HASIL TERKUNCI SAMPAI DIBUKA KEPALA SEKOLAH.'); return; }
        data.active = j.active; data.voted = j.voted;
        var m = (j.counts || {})[cur.id] || {};
        tweenTo(opts.map(function (o) { return m[o.id] || 0; }));
      })
      .catch(function () { stopLive('LIVE COUNTING DIHENTIKAN (akses ditutup atau koneksi terputus).'); });
  }
  function startLive() {
    show('board');
    var tabs = byId('ar-tabs');
    if (N > 1) {
      tabs.hidden = false; tabs.textContent = '';
      cats.forEach(function (c, i) { var b = el('button', 'ar-tab', c.name); b.type = 'button'; b.addEventListener('click', function () { selectCat(i); }); tabs.appendChild(b); });
    }
    selectCat(0);
    liveTimer = window.setInterval(poll, 5000);
  }

  // =====================================================================
  //  Kontrol umum
  // =====================================================================
  byId('ar-start').addEventListener('click', function () {
    audio();
    try { if (!document.fullscreenElement && sessionStorage.getItem('nesta_fs') === '1' && document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); } } catch (e) { /* abaikan */ }   // NESTA-FASE33
    champ = mk(d.champSrc, true, 0.9);
    winA = mk(d.winSrc, false, 1);
    if (S.music !== false && mode !== 'live') { bgm = mk(d.musicSrc, true, 0.3); play(bgm); }
    if (mode === 'live') { startLive(); } else { startCat(); }
  });
  var mu = byId('ar-mute');
  mu.addEventListener('click', function () {
    muted = !muted; mu.textContent = muted ? 'Suara: Mati' : 'Suara: Hidup';
    [bgm, champ, winA].forEach(function (a) { if (a) { a.muted = muted; } });
  });
  var fs = byId('ar-full');
  fs.addEventListener('click', function () {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  });
  document.addEventListener('fullscreenchange', function () { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; raf(size); });
  window.addEventListener('pagehide', function () { stopA(bgm); stopA(champ); stopA(winA); window.clearInterval(liveTimer); });

  show('intro');
});