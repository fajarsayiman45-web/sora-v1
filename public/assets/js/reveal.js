// NESTA-FASE24 - layar perhitungan: susunan presisi, suara dramatis, lagu pemenang diulang
document.addEventListener('DOMContentLoaded', function () {
  var root = document.getElementById('reveal');
  if (!root) { return; }
  var d = root.dataset;
  var data = null;
  try { data = JSON.parse(d.json || 'null'); } catch (e) { data = null; }
  if (!data || !data.cats || !data.cats.length) { window.location.href = d.final; return; }

  var effects = d.effects === '1', sound = d.sound === '1', music = d.music === '1';
  var cats = data.cats, N = cats.length, idx = 0;
  var muted = false, bgm = null, winA = null, champA = null;

  var panels = {};
  root.querySelectorAll('[data-step]').forEach(function (p) { panels[p.getAttribute('data-step')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }
  function byId(id) { return document.getElementById(id); }
  function el(tag, cls, text) {
    var x = document.createElement(tag);
    if (cls) { x.className = cls; }
    if (text !== undefined) { x.textContent = text; }
    return x;
  }
  function wait(ms, fn) { return window.setTimeout(fn, ms); }

  // =====================================================================
  //  SUARA BUATAN (WebAudio)
  // =====================================================================
  var ctx = null, noiseBuf = null;
  function audio() {
    if (!ctx) {
      var C = window.AudioContext || window.webkitAudioContext;
      if (C) { try { ctx = new C(); } catch (e) { ctx = null; } }
    }
    if (ctx && ctx.state === 'suspended') { try { ctx.resume(); } catch (e) { /* abaikan */ } }
    return ctx;
  }
  function on() { return sound && !muted; }
  function tone(freq, dur, vol, type, delay, endFreq) {
    if (!on()) { return; }
    var c = audio();
    if (!c) { return; }
    try {
      var t = c.currentTime + (delay || 0);
      var o = c.createOscillator(), g = c.createGain();
      o.type = type || 'sine';
      o.frequency.setValueAtTime(freq, t);
      if (endFreq) { o.frequency.exponentialRampToValueAtTime(endFreq, t + dur); }
      g.gain.setValueAtTime(vol || 0.08, t);
      g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      o.connect(g); g.connect(c.destination);
      o.start(t); o.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function noise(dur, vol, ftype, f0, f1, delay) {
    if (!on()) { return; }
    var c = audio();
    if (!c) { return; }
    try {
      if (!noiseBuf) {
        noiseBuf = c.createBuffer(1, c.sampleRate * 2, c.sampleRate);
        var ch = noiseBuf.getChannelData(0);
        for (var i = 0; i < ch.length; i++) { ch[i] = Math.random() * 2 - 1; }
      }
      var t = c.currentTime + (delay || 0);
      var s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
      s.buffer = noiseBuf; s.loop = true;
      f.type = ftype; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(f1, t + dur);
      g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      s.connect(f); f.connect(g); g.connect(c.destination);
      s.start(t); s.stop(t + dur + 0.03);
    } catch (e) { /* abaikan */ }
  }
  function thump(vol, delay) { tone(80, 0.25, vol || 0.35, 'sine', delay, 40); }
  function boom(vol) { var v = vol || 0.5; tone(90, 1.4, v, 'sine', 0, 28); noise(1.1, v * 0.7, 'lowpass', 1200, 60, 0); }
  function crash() { noise(2.2, 0.28, 'highpass', 3500, 8000, 0); tone(1200, 1.5, 0.05, 'triangle', 0, 600); }
  function riser(sec) { noise(sec, 0.12, 'bandpass', 200, 4500, 0); tone(110, sec, 0.06, 'sawtooth', 0, 440); }
  function snareRoll(ms) {
    var n = Math.floor(ms / 62);
    for (var i = 0; i < n; i++) {
      var v = 0.05 + 0.25 * (i / n);
      noise(0.07, v, 'highpass', 1800, 1800, i * 0.062);
      if (i % 2 === 0) { thump(v * 0.8, i * 0.062); }
    }
  }
  function fanfare() {
    [523, 659, 784, 1047].forEach(function (f, i) { tone(f, 0.55, 0.12, 'triangle', i * 0.17); });
    tone(1047, 1.6, 0.1, 'triangle', 0.7); tone(784, 1.6, 0.08, 'triangle', 0.7); tone(523, 1.6, 0.08, 'triangle', 0.7);
  }
  function startDrone() {
    var c = audio();
    if (!on() || !c) { return { stop: function () {} }; }
    var o1 = c.createOscillator(), o2 = c.createOscillator(), f = c.createBiquadFilter(), g = c.createGain();
    o1.type = 'sawtooth'; o2.type = 'sawtooth';
    o1.frequency.value = 55; o2.frequency.value = 55.7;
    f.type = 'lowpass'; f.frequency.value = 260;
    g.gain.value = 0.0001;
    o1.connect(f); o2.connect(f); f.connect(g); g.connect(c.destination);
    o1.start(); o2.start();
    g.gain.setTargetAtTime(0.05, c.currentTime, 0.3);
    return { stop: function () {
      g.gain.setTargetAtTime(0.0001, c.currentTime, 0.1);
      setTimeout(function () { try { o1.stop(); o2.stop(); } catch (e) { /* abaikan */ } }, 600);
    } };
  }

  // =====================================================================
  //  BERKAS AUDIO (opsional, taruh di public\assets\sounds\)
  //    winner.mp3    : efek suara saat pemenang diumumkan
  //    champions.mp3 : lagu pemenang, DIULANG sampai halaman ditutup
  // =====================================================================
  function mk(src, loop, vol) {
    if (!src) { return null; }
    var a = new Audio();
    a.preload = 'auto'; a.loop = loop; a.volume = vol;
    a.src = src;
    return a;
  }
  function usable(a) { return !!a && !a.error; }
  var inWinner = false;   // NESTA-FASE25: true hanya saat layar PEMENANG tampil
  function stopChamp() {
    inWinner = false;
    if (champA) { try { champA.pause(); champA.currentTime = 0; } catch (e) { /* abaikan */ } }
    if (winA) { try { winA.pause(); } catch (e) { /* abaikan */ } }
  }
  // Nama lama dipertahankan: dulu hanya mengecilkan volume, sekarang menghentikan lagu.
  function setChampVol() { stopChamp(); }
  function startChamp() {
    if (!inWinner) { return; }
    if (!usable(champA)) { return; }
    if (bgm) { try { bgm.pause(); } catch (e) { /* abaikan */ } }
    champA.volume = 0.9;
    if (champA.paused) {
      var p = champA.play();
      if (p && p.catch) { p.catch(function () {}); }
    }
  }
  function playWinnerSfx() {
    if (usable(winA) && !muted) {
      try { winA.currentTime = 0; } catch (e) { /* abaikan */ }
      winA.volume = 1;
      var p = winA.play();
      if (p && p.catch) { p.catch(function () { crash(); fanfare(); }); }
    } else {
      crash(); fanfare();
    }
  }
  function startBgm() {
    if (!music || muted) { return; }
    try {
      bgm = new Audio(d.musicSrc);
      bgm.loop = true; bgm.volume = 0.3;
      var p = bgm.play();
      if (p && p.catch) { p.catch(function () {}); }
    } catch (e) { /* berkas musik opsional */ }
  }

  // Tombol bisukan suara
  var tools = root.querySelector('.rv-tools');
  var muteBtn = el('button', 'btn btn-sm btn-outline-light', 'Suara: Hidup');
  muteBtn.type = 'button';
  if (tools) { tools.insertBefore(muteBtn, tools.firstChild); }
  muteBtn.addEventListener('click', function () {
    muted = !muted;
    muteBtn.textContent = muted ? 'Suara: Mati' : 'Suara: Hidup';
    [bgm, winA, champA].forEach(function (a) { if (a) { a.muted = muted; } });
  });

  // =====================================================================
  //  EFEK VISUAL
  // =====================================================================
  function flash() {
    var f = byId('rv-flash');
    if (!f || !effects) { return; }
    f.classList.add('on');
    wait(70, function () { f.classList.remove('on'); });
  }
  function confetti(n) {
    if (!effects) { return; }
    var layer = byId('rv-confetti');
    if (!layer) { return; }
    var pal = ['#f2d28b', '#34d399', '#38bdf8', '#a78bfa', '#f472b6', '#facc15'];
    for (var i = 0; i < n; i++) {
      var c = el('div', 'rv-piece');
      c.style.left = (Math.random() * 100) + '%';
      c.style.backgroundColor = pal[i % pal.length];
      c.style.animationDuration = (3 + Math.random() * 3) + 's';
      c.style.animationDelay = (Math.random() * 1.3) + 's';
      layer.appendChild(c);
    }
    wait(9500, function () { layer.textContent = ''; });
  }

  // =====================================================================
  //  BABAK: judul kategori
  // =====================================================================
  function startCat() {
    var cat = cats[idx];
    root.classList.remove('hot');
    setChampVol(0.15);   // lagu pemenang (jika sudah mulai) dikecilkan saat menghitung
    byId('rv-round').textContent = N > 1 ? 'PERHITUNGAN ' + (idx + 1) + ' DARI ' + N : 'PERHITUNGAN SUARA';
    byId('rv-title').textContent = cat.name;
    byId('rv-title-sub').textContent = cat.total + ' suara sah akan dihitung';
    show('title');
    boom(0.5); thump(0.4, 0.7);
    riser(3);
    wait(3200, function () { runCount(cat); });
  }

  // =====================================================================
  //  BABAK: menghitung (susunan presisi atas-bawah)
  // =====================================================================
  function runCount(cat) {
    show('count');
    byId('rv-round2').textContent = N > 1 ? 'PERHITUNGAN ' + (idx + 1) + ' DARI ' + N : 'PERHITUNGAN SUARA';
    byId('rv-cat').textContent = cat.name;

    var box = byId('rv-cands');
    box.textContent = '';

    // 1-3 calon: satu baris. 4 atau lebih: dua baris (4 = 2+2, 5 = 3+2, 6 = 3+3, 7 = 4+3, 8 = 4+4)
    var n = cat.options.length;
    var topN = n <= 3 ? n : Math.ceil(n / 2);
    box.style.setProperty('--cols', String(Math.max(topN, 3)));
    var rowA = el('div', 'rv-row');
    var rowB = n > 3 ? el('div', 'rv-row') : null;
    box.appendChild(rowA);
    if (rowB) { box.appendChild(rowB); }

    var rows = [];
    cat.options.forEach(function (o, i) {
      var card = el('div', 'rv-c');
      card.appendChild(el('span', 'rv-c-no', String(o.number)));
      var phs = el('div', 'rv-c-phs');
      var ph = o.photos || [];
      ph.slice(0, 2).forEach(function (u) {
        var im = el('img', 'rv-c-ph');
        im.alt = '';
        im.addEventListener('error', function () { im.hidden = true; });
        im.src = u;
        phs.appendChild(im);
      });
      if (!ph.length) { phs.appendChild(el('div', 'rv-c-ph rv-c-ph-empty', (o.name || '?').charAt(0).toUpperCase())); }
      card.appendChild(phs);
      card.appendChild(el('div', 'rv-c-name', o.name));
      var votes = el('div', 'rv-c-v', '0');
      card.appendChild(votes);
      var bar = el('div', 'rv-bar'), fill = el('span');
      bar.appendChild(fill);
      card.appendChild(bar);
      var pct = el('div', 'rv-c-pct', '0%');
      card.appendChild(pct);
      (i < topN ? rowA : rowB).appendChild(card);
      rows.push({ card: card, votes: votes, fill: fill, pct: pct, o: o });
    });

    // Surat suara dihitung berurutan acak (urutan asli tidak disimpan); jumlah akhir PERSIS sama dengan hasil resmi.
    var ballots = [];
    cat.options.forEach(function (o, i) { for (var k = 0; k < o.votes; k++) { ballots.push(i); } });
    for (var i = ballots.length - 1; i > 0; i--) {
      var j = Math.floor(Math.random() * (i + 1)), t = ballots[i];
      ballots[i] = ballots[j]; ballots[j] = t;
    }
    var T = ballots.length;
    var counts = rows.map(function () { return 0; });
    var shown = 0;
    byId('rv-all').textContent = String(T);
    byId('rv-counted').textContent = '0';
    byId('rv-prog').style.width = '0%';
    if (T === 0) { wait(1500, function () { announce(cat); }); return; }

    var dur = Math.max(9000, Math.min(24000, T * 90));
    var drone = startDrone();
    var t0 = null, lastTick = 0, lastBeat = 0;
    function curve(p) { return p < 0.7 ? (p / 0.7) * 0.85 : 0.85 + ((p - 0.7) / 0.3) * 0.15; }

    function paint() {
      var max = 0;
      counts.forEach(function (c) { if (c > max) { max = c; } });
      var leaders = counts.filter(function (c) { return c === max; }).length;
      rows.forEach(function (r, k) {
        var p = counts[k] / T * 100;
        r.votes.textContent = String(counts[k]);
        r.fill.style.width = p + '%';
        r.pct.textContent = (Math.round(p * 10) / 10) + '%';
        r.card.classList.toggle('lead', max > 0 && counts[k] === max && leaders === 1);
      });
      byId('rv-counted').textContent = String(shown);
      byId('rv-prog').style.width = (shown / T * 100) + '%';
    }

    function frame(ts) {
      if (t0 === null) { t0 = ts; }
      var p = Math.min(1, (ts - t0) / dur);
      var target = p >= 1 ? T : Math.floor(curve(p) * T);
      while (shown < target) { counts[ballots[shown]]++; shown++; }
      paint();
      if (p < 1 && ts - lastTick > 90) { tone(240 + p * 700, 0.05, 0.02, 'triangle'); lastTick = ts; }
      if (p > 0.82 && p < 1 && ts - lastBeat > 600) { thump(0.32); thump(0.22, 0.17); lastBeat = ts; root.classList.add('hot'); }
      if (p < 1) { window.requestAnimationFrame(frame); }
      else {
        drone.stop();
        root.classList.remove('hot');
        rows.forEach(function (r) { r.pct.textContent = r.o.pct + '%'; });
        wait(1000, function () { announce(cat); });
      }
    }
    window.requestAnimationFrame(frame);
  }

  // =====================================================================
  //  BABAK: drumroll
  // =====================================================================
  function announce(cat) {   // NESTA-FASE27: kata-kata berganti mengikuti irama winner.mp3
    byId('rv-drum-cat').textContent = cat.name;
    var tx = byId('rv-drum-text');
    var lines = [
      [0,    'Seluruh suara telah dihitung...'],
      [0.17, 'Tibalah saat yang dinantikan...'],
      [0.34, 'Siapakah yang akan terpilih?'],
      [0.52, 'Tahan napas Anda...'],
      [0.70, 'Dan pemenangnya adalah...']
    ];
    var timers = [];
    function say(t, hard) {
      if (!tx) { return; }
      tx.textContent = t;
      tx.classList.remove('rv-say'); void tx.offsetWidth; tx.classList.add('rv-say');
      thump(hard ? 0.5 : 0.3);
      if (hard) { flash(); }
    }
    function schedule(ms) {
      lines.forEach(function (l, i) {
        timers.push(wait(Math.round(ms * l[0]), function () { say(l[1], i === lines.length - 1); }));
      });
    }
    function clearAll() { timers.forEach(function (t) { window.clearTimeout(t); }); timers = []; }
    if (tx) { tx.textContent = lines[0][1]; }
    show('drum');
    var moved = false, safety = 0;
    function go() {
      if (moved) { return; }
      moved = true;
      clearAll();
      window.clearTimeout(safety);
      showWinner(cat);
    }
    function synth() {   // cadangan bila winner.mp3 tidak ada / diblokir
      if (moved) { return; }
      clearAll();
      snareRoll(3400);
      riser(3.4);
      schedule(3400);
      window.clearTimeout(safety);
      safety = wait(3500, go);
    }
    if (usable(winA) && !muted) {
      try { winA.currentTime = 0; } catch (e) { /* abaikan */ }
      winA.volume = 1;
      winA.onended = go;
      winA.onerror = synth;
      var p = winA.play();
      if (p && p.catch) { p.catch(synth); }
      var len = (isFinite(winA.duration) && winA.duration > 0) ? winA.duration * 1000 : 12000;
      schedule(len);
      safety = wait(len + 2500, go);
    } else {
      synth();
    }
  }

  // =====================================================================
  //  BABAK: pemenang
  // =====================================================================
  function showWinner(cat) {
    var box = byId('rv-win');
    box.textContent = '';
    box.appendChild(el('div', 'rv-win-cat', cat.name));

    if (cat.total === 0) {
      box.appendChild(el('div', 'rv-win-label', 'TIDAK ADA SUARA'));
      box.appendChild(el('div', 'rv-win-name', 'Belum ada suara masuk'));
    } else if (cat.tie) {
      box.appendChild(el('div', 'rv-win-label tie', 'SERI'));
      box.appendChild(el('div', 'rv-win-name', cat.winners.join(' / ')));
      box.appendChild(el('div', 'rv-win-votes', 'Perolehan suara sama'));
    } else {
      var w = cat.options.filter(function (o) { return o.winner; })[0];
      box.appendChild(el('div', 'rv-win-label', 'PEMENANG'));
      if (w && w.photos && w.photos.length) {
        var phs = el('div', 'rv-win-phs');
        w.photos.slice(0, 2).forEach(function (u) {
          var im = el('img', 'rv-win-ph');
          im.alt = '';
          im.addEventListener('error', function () { im.hidden = true; });
          im.src = u;
          phs.appendChild(im);
        });
        var cr = el('span', 'crown-drop'); cr.appendChild(el('span', 'crown-shape')); phs.appendChild(cr);   // NESTA-FASE37
        box.appendChild(phs);
      }
      box.appendChild(el('div', 'rv-win-name', w ? ('No. ' + w.number + '  ' + w.name) : cat.winners[0]));
      if (w) {
        var v = el('div', 'rv-win-votes');
        v.appendChild(el('b', null, w.votes + ' suara'));
        v.appendChild(document.createTextNode(' (' + w.pct + '%)'));
        box.appendChild(v);
      }
    }

    var mini = el('div', 'rv-mini');
    cat.options.slice().sort(function (a, b) { return b.votes - a.votes; }).forEach(function (o) {
      var row = el('div', 'rv-mini-row' + (o.winner && cat.total > 0 ? ' w' : ''));
      row.appendChild(el('span', null, 'No. ' + o.number + '  ' + o.name));
      row.appendChild(el('span', null, o.votes + ' suara (' + o.pct + '%)'));
      mini.appendChild(row);
    });
    box.appendChild(mini);

    var next = byId('rv-next');
    next.textContent = (idx < N - 1) ? 'Lanjut ke Perhitungan ' + (idx + 2) : 'Lihat Ringkasan Akhir';
    inWinner = true;
    show('winner');
    flash();
    boom(0.5);
    if (!usable(winA) || muted) { crash(); fanfare(); }   // winner.mp3 sudah diputar di layar sebelumnya
    wait(700, startChamp);       // lalu lagu champions.mp3, DIULANG terus sampai halaman ditutup
    confetti(cat.total > 0 && !cat.tie ? 150 : 40);
    wait(900, function () { try { next.focus(); } catch (e) { /* abaikan */ } });
  }

  byId('rv-next').addEventListener('click', function () {
    idx++;
    if (idx < N) { startCat(); } else { showFinal(); }
  });

  // =====================================================================
  //  Ringkasan akhir
  // =====================================================================
  function showFinal() {
    var box = byId('rv-summary');
    box.textContent = '';
    cats.forEach(function (c, ci) {   // NESTA-FASE29: kartu pemenang dengan foto dan bingkai emas
      var wins = c.total > 0 ? c.options.filter(function (o) { return o.winner; }) : [];
      var card = el('div', 'rv-wc' + (c.tie ? ' tie' : '') + (wins.length ? '' : ' none'));
      card.style.animationDelay = (ci * 0.3) + 's, ' + (1 + ci * 0.3) + 's';
      card.appendChild(el('div', 'rv-wc-cat', c.name));
      if (!wins.length) {
        card.appendChild(el('div', 'rv-wc-label', 'TIDAK ADA SUARA'));
        card.appendChild(el('div', 'rv-wc-name', 'Belum ada suara masuk'));
        box.appendChild(card);
        return;
      }
      var crown = el('div', 'rv-crown-wrap');
      crown.appendChild(el('span', 'rv-crown'));
      card.appendChild(crown);
      card.appendChild(el('div', 'rv-wc-label', c.tie ? 'SERI' : 'PEMENANG'));
      var ones = el('div', 'rv-wc-ones' + (wins.length > 1 ? ' multi' : ''));
      wins.forEach(function (w) {
        var one = el('div', 'rv-wc-one');
        var phs = el('div', 'rv-wc-phs');
        var ph = w.photos || [];
        ph.slice(0, 2).forEach(function (u) {
          var fr = el('div', 'rv-wc-frame');
          var im = el('img', 'rv-wc-img');
          im.alt = '';
          im.addEventListener('error', function () { fr.hidden = true; });
          im.src = u;
          fr.appendChild(im);
          phs.appendChild(fr);
        });
        if (!ph.length) {
          var f0 = el('div', 'rv-wc-frame');
          f0.appendChild(el('div', 'rv-wc-img rv-wc-init', (w.name || '?').charAt(0).toUpperCase()));
          phs.appendChild(f0);
        }
        one.appendChild(phs);
        one.appendChild(el('div', 'rv-wc-name', 'No. ' + w.number + '  ' + w.name));
        var v = el('div', 'rv-wc-votes');
        v.appendChild(el('b', null, w.votes + ' suara'));
        v.appendChild(document.createTextNode(' (' + w.pct + '%)'));
        one.appendChild(v);
        ones.appendChild(one);
      });
      card.appendChild(ones);
      box.appendChild(card);
    });
    show('final');
    flash();
    boom(0.5);
    crash();
    setChampVol(0.95);
    startChamp();
    confetti(200);
  }

  byId('rv-again').addEventListener('click', function () { window.location.reload(); });

  // =====================================================================
  //  Mulai dan layar penuh
  // =====================================================================
  byId('rv-start').addEventListener('click', function () {
    audio();
    // Dibuat saat tombol diklik agar browser mengizinkan suara diputar nanti
    winA = mk(d.winSrc, false, 1);
    champA = mk(d.champSrc, true, 0.9);
    startBgm();
    startCat();
  });

  // NESTA-FASE28: layar penuh dipertahankan dari layar scan.
  // Browser keluar dari layar penuh setiap pindah halaman dan hanya mengizinkan masuk lagi lewat klik / sentuh / tombol.
  // Maka: bila tadi layar penuh, masuk lagi pada klik pertama (tombol "Mulai Perhitungan" termasuk).
  var fsKey = 'nesta_fs', fsUnloading = false;
  function fsWanted() { try { return sessionStorage.getItem(fsKey) === '1'; } catch (e) { return false; } }
  function nestaEnterFs() {
    if (document.fullscreenElement || !fsWanted()) { return; }
    var el = document.documentElement;
    try {
      var pr = el.requestFullscreen ? el.requestFullscreen() : (el.webkitRequestFullscreen ? el.webkitRequestFullscreen() : null);
      if (pr && pr.catch) { pr.catch(function () { /* ditolak browser, dicoba lagi pada klik berikutnya */ }); }
    } catch (e) { /* abaikan */ }
  }
  window.addEventListener('pagehide', function () { fsUnloading = true; });
  window.addEventListener('beforeunload', function () { fsUnloading = true; });
  document.addEventListener('fullscreenchange', function () {
    if (fsUnloading) { return; }
    try {
      if (document.fullscreenElement) { sessionStorage.setItem(fsKey, '1'); } else { sessionStorage.removeItem(fsKey); }
    } catch (e) { /* abaikan */ }
  });
  nestaEnterFs();   // dicoba langsung; biasanya ditolak browser sampai ada klik pertama
  ['pointerup', 'click', 'keydown', 'touchend'].forEach(function (name) {
    document.addEventListener(name, function (ev) {
      if (ev && ev.key === 'Escape') { return; }
      nestaEnterFs();
    }, true);
  });

  var fs = byId('rv-full');
  function toggleFull() {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  }
  if (fs) { fs.addEventListener('click', toggleFull); }
  document.addEventListener('fullscreenchange', function () {
    if (fs) { fs.textContent = document.fullscreenElement ? 'Keluar layar penuh' : 'Layar penuh'; }
  });
  // Lagu berhenti hanya ketika halaman benar-benar ditutup / ditinggalkan
  window.addEventListener('pagehide', function () {
    [bgm, winA, champA].forEach(function (a) { if (a) { try { a.pause(); } catch (e) { /* abaikan */ } } });
  });

  show('intro');
});