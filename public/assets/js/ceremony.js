// NESTA-FASE24
document.addEventListener('DOMContentLoaded', function () {
  var stage = document.getElementById('stage');
  if (!stage) { return; }
  var d = stage.dataset;
  var sound = d.sound === '1', music = d.music === '1', effects = d.effects === '1';
  var seconds = parseInt(d.countdown, 10) || 10;
  if (effects) { stage.classList.add('fx'); }

  var panels = {};
  stage.querySelectorAll('[data-panel]').forEach(function (p) { panels[p.getAttribute('data-panel')] = p; });
  function show(name) { Object.keys(panels).forEach(function (k) { panels[k].hidden = (k !== name); }); }

  var form = document.getElementById('pin-form');
  var input = document.getElementById('pin');
  // NESTA-FASE27: bila browser tidak mendukung titik-titik pada teks biasa, pakai mode password
  if (input && !(window.CSS && CSS.supports && (CSS.supports('-webkit-text-security', 'disc') || CSS.supports('text-security', 'disc')))) {
    input.type = 'password';
    input.setAttribute('autocomplete', 'new-password');
  }
  var btn = document.getElementById('btn-auth');
  var errBox = document.getElementById('pin-error');
  var scanText = document.getElementById('scan-text');
  var hxPct = document.getElementById('hx-pct');
  var hxProg = document.getElementById('hx-prog');
  var num = document.getElementById('count-num');
  var label = document.getElementById('count-label');
  var failText = document.getElementById('fail-text');
  var token = form.elements['_token'].value;

  // =====================================================================
  //  SUARA (dibuat dengan WebAudio, tanpa berkas)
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
  function tone(freq, dur, vol, type, delay, endFreq) {
    if (!sound) { return; }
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
    if (!sound) { return; }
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
  function beep(freq, dur, vol) { tone(freq, dur, vol || 0.08, 'sine', 0); }
  function thump(vol, delay) { tone(80, 0.25, vol || 0.35, 'sine', delay, 40); }
  function boom(vol) {
    var v = vol || 0.5;
    tone(90, 1.4, v, 'sine', 0, 28);
    noise(1.1, v * 0.7, 'lowpass', 1200, 60, 0);
  }
  // Dengung rendah yang makin tinggi mengikuti progres (0-100)
  function startDrone() {
    var c = audio();
    if (!sound || !c) { return { set: function () {}, stop: function () {} }; }
    var o1 = c.createOscillator(), o2 = c.createOscillator(), f = c.createBiquadFilter(), g = c.createGain();
    o1.type = 'sawtooth'; o2.type = 'sawtooth';
    o1.frequency.value = 55; o2.frequency.value = 55.7;
    f.type = 'lowpass'; f.frequency.value = 220;
    g.gain.value = 0.0001;
    o1.connect(f); o2.connect(f); f.connect(g); g.connect(c.destination);
    o1.start(); o2.start();
    g.gain.setTargetAtTime(0.05, c.currentTime, 0.15);
    return {
      set: function (p) {
        var t = c.currentTime;
        o1.frequency.setTargetAtTime(55 + p * 1.3, t, 0.1);
        o2.frequency.setTargetAtTime(55.7 + p * 1.3, t, 0.1);
        f.frequency.setTargetAtTime(220 + p * 28, t, 0.1);
        g.gain.setTargetAtTime(0.05 + p * 0.0012, t, 0.1);
      },
      stop: function () {
        g.gain.setTargetAtTime(0.0001, c.currentTime, 0.06);
        setTimeout(function () { try { o1.stop(); o2.stop(); } catch (e) { /* abaikan */ } }, 400);
      }
    };
  }
  function fanfare() {
    [523, 659, 784, 1047].forEach(function (f, i) { tone(f, 0.55, 0.12, 'triangle', i * 0.17); });
    tone(1047, 1.4, 0.1, 'triangle', 0.7); tone(784, 1.4, 0.08, 'triangle', 0.7); tone(523, 1.4, 0.08, 'triangle', 0.7);
    noise(1.8, 0.2, 'highpass', 3000, 7000, 0.6);
  }
  function startMusic() {
    if (!music) { return; }
    try {
      var a = new Audio(d.musicSrc);
      a.loop = true; a.volume = 0.4;
      var p = a.play();
      if (p && p.catch) { p.catch(function () {}); }
    } catch (e) { /* berkas musik opsional */ }
  }

  // NESTA-FASE28: ingat layar penuh. Browser SELALU keluar dari layar penuh saat pindah halaman,
  // jadi halaman perhitungan membaca catatan ini lalu masuk layar penuh lagi pada klik pertama.
  var fsKey = 'nesta_fs', fsUnloading = false;
  window.addEventListener('pagehide', function () { fsUnloading = true; });
  window.addEventListener('beforeunload', function () { fsUnloading = true; });
  document.addEventListener('fullscreenchange', function () {
    if (fsUnloading) { return; }
    try {
      if (document.fullscreenElement) { sessionStorage.setItem(fsKey, '1'); } else { sessionStorage.removeItem(fsKey); }
    } catch (e) { /* abaikan */ }
  });

  // ---- Layar penuh ----
  var fsBtn = document.getElementById('btn-full');
  if (d.fullscreen === '1') { fsBtn.classList.remove('btn-outline-light'); fsBtn.classList.add('btn-nesta'); }
  fsBtn.addEventListener('click', function () {
    if (document.fullscreenElement) { document.exitFullscreen(); }
    else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function () {}); }
  });

  // ---- Kirim ke server ----
  function post(url, fd) {
    return fetch(url, { method: 'POST', body: fd, credentials: 'same-origin', headers: { 'Accept': 'application/json' } })
      .then(function (r) { return r.json().then(function (j) { return { status: r.status, data: j }; }); });
  }
  function showError(msg) {
    errBox.textContent = msg;
    errBox.hidden = false;
    errBox.classList.remove('shake');
    void errBox.offsetWidth;
    errBox.classList.add('shake');
  }
  function resetButton() { btn.disabled = false; btn.textContent = 'Otorisasi'; }
  function fail(msg) { failText.textContent = msg; show('fail'); }

  form.addEventListener('submit', function (ev) {
    ev.preventDefault();
    errBox.hidden = true;
    var pin = input.value.trim();
    if (!/^\d{6}$/.test(pin)) { showError('PIN harus 6 angka.'); return; }
    audio();
    btn.disabled = true;
    btn.textContent = 'Memeriksa...';
    post(d.authorizeUrl, new FormData(form)).then(function (res) {
      if (res.data && res.data.ok) {
        input.value = '';
        if (res.data.countdown) { seconds = parseInt(res.data.countdown, 10) || seconds; }
        startMusic();
        boom(0.35);
        runScan();
      } else {
        resetButton();
        input.value = '';
        showError((res.data && res.data.message) || 'Otorisasi gagal.');
      }
    }).catch(function () {
      resetButton();
      showError('Sesi berakhir atau koneksi bermasalah. Muat ulang halaman.');
    });
  });

  // =====================================================================
  //  SCAN TANGAN: progres hanya jalan saat layar/tangan DITAHAN.
  //  Dilepas -> kembali ke 0%.
  // =====================================================================
  function runScan() {   // NESTA-FASE25: bisa ditahan dengan jari / telapak tangan (layar sentuh) maupun mouse
    show('scan');
    stage.classList.add('scan-lock');
    var wrap = document.querySelector('.hx-wrap');
    var DUR = 1000;     // lama menahan sampai 100% (milidetik). 8000 = 8 detik.
    var GRACE = 1500;    // toleransi bila sentuhan terputus sebentar (milidetik) sebelum kembali ke 0%
    var steps = [
      [0,  'Membaca sidik jari...'],
      [25, 'Memindai pola sidik jari...'],
      [55, 'Mencocokkan identitas Kepala Sekolah...'],
      [85, 'Memverifikasi otorisasi...']
    ];
    var HINT = 'Tempelkan dan TAHAN jari di mana saja pada layar';
    var active = {}, holding = false, done = false;
    var elapsed = 0, startTs = 0, raf = 0, lastTen = -1, drone = null, resetTimer = 0;

    function setPct(p) {
      if (hxPct) { hxPct.textContent = String(p); }
      if (hxProg) { hxProg.value = p; }
    }
    function setMsg(p) {
      var m = steps[0][1];
      for (var i = 0; i < steps.length; i++) { if (p >= steps[i][0]) { m = steps[i][1]; } }
      if (scanText) { scanText.textContent = m; }
    }
    function isUi(t) { return !!(t && t.closest && t.closest('a, button, input, form')); }
    function activeCount() { return Object.keys(active).length; }

    setPct(0);
    if (scanText) { scanText.textContent = HINT; }

    function frame(ts) {
      if (!holding || done) { return; }
      if (!startTs) { startTs = ts - elapsed; }   // lanjut dari progres terakhir
      elapsed = ts - startTs;
      var k = Math.min(1, elapsed / DUR);
      var p = Math.floor(k * 100);
      setPct(p); setMsg(p);
      if (drone) { drone.set(p); }
      var ten = Math.floor(p / 10);
      if (ten !== lastTen && p < 100) { lastTen = ten; beep(380 + ten * 55, 0.1, 0.05); }
      if (k < 1) { raf = window.requestAnimationFrame(frame); return; }
      complete();
    }

    function press() {
      if (done) { return; }
      window.clearTimeout(resetTimer);
      if (holding) { return; }
      holding = true; startTs = 0;
      audio();
      wrap.classList.add('holding');
      if (!drone) { drone = startDrone(); }
      tone(300, 0.25, 0.08, 'sine', 0, 600);
      raf = window.requestAnimationFrame(frame);
    }

    function release() {
      if (done || !holding) { return; }
      holding = false;
      window.cancelAnimationFrame(raf);
      wrap.classList.remove('holding');
      if (drone) { drone.stop(); drone = null; }
      if (scanText) { scanText.textContent = 'Tahan terus, jangan dilepas...'; }
      // Beri toleransi singkat: jika disentuh lagi dalam GRACE, progres dilanjutkan. Jika tidak, kembali ke 0%.
      resetTimer = window.setTimeout(function () {
        if (holding || done) { return; }
        elapsed = 0; lastTen = -1;
        setPct(0);
        if (scanText) { scanText.textContent = 'Sentuhan dilepas. Diulang dari 0%. ' + HINT; }
        tone(300, 0.35, 0.08, 'sawtooth', 0, 90);
      }, GRACE);
    }

    function complete() {
      done = true; holding = false;
      window.clearTimeout(resetTimer);
      wrap.classList.remove('holding');
      stage.classList.remove('scan-lock');
      if (drone) { drone.stop(); drone = null; }
      setPct(100);
      if (scanText) { scanText.textContent = 'Identitas terverifikasi'; }
      boom(0.55);
      tone(880, 0.6, 0.1, 'triangle', 0.1); tone(1320, 0.8, 0.08, 'triangle', 0.3);
      setTimeout(runCount, 500);
    }

    // ---- Sentuhan / klik di MANA SAJA pada layar (selain tombol) ----
    function down(ev) {
      if (done || panels.scan.hidden || isUi(ev.target)) { return; }
      if (ev.cancelable) { ev.preventDefault(); }
      active[ev.pointerId] = true;
      press();
    }
    function up(ev) {
      delete active[ev.pointerId];
      if (activeCount() === 0) { release(); }
    }
    stage.addEventListener('pointerdown', down);
    document.addEventListener('pointerup', up);
    document.addEventListener('pointercancel', up);

    // Cadangan untuk layar sentuh: jangan biarkan browser menganggap tahan lama = menu / seleksi / geser
    stage.addEventListener('touchstart', function (ev) {
      if (!done && !panels.scan.hidden && !isUi(ev.target) && ev.cancelable) { ev.preventDefault(); }
    }, { passive: false });
    document.addEventListener('touchend', function (ev) {
      if (ev.touches && ev.touches.length === 0) { active = {}; release(); }
    });
    ['contextmenu', 'selectstart', 'dragstart'].forEach(function (name) {
      stage.addEventListener(name, function (ev) { if (!done && !panels.scan.hidden) { ev.preventDefault(); } });
    });

    window.addEventListener('blur', function () { active = {}; release(); });
    var keyDown = false;
    document.addEventListener('keydown', function (ev) {
      if ((ev.key === ' ' || ev.key === 'Enter') && !ev.repeat && !panels.scan.hidden && !isUi(ev.target)) {
        ev.preventDefault(); keyDown = true; press();
      }
    });
    document.addEventListener('keyup', function (ev) {
      if ((ev.key === ' ' || ev.key === 'Enter') && keyDown) { keyDown = false; if (activeCount() === 0) { release(); } }
    });
  }

  // =====================================================================
  //  COUNTDOWN: detak jantung makin tegang, dentuman di akhir
  // =====================================================================
  function runCount() {
    show('count');
    var n = seconds;
    num.textContent = n;
    function bump() { num.classList.remove('tick'); void num.offsetWidth; num.classList.add('tick'); }
    function beat(left) {
      thump(0.3 + 0.25 * (1 - left / seconds));
      thump(0.22, 0.16);
      tone(500 + (seconds - left) * 60, 0.12, 0.03, 'triangle', 0.02);
    }
    bump(); beat(n);
    var timer = setInterval(function () {
      n--;
      num.textContent = n;
      bump();
      if (n > 0) { beat(n); return; }
      clearInterval(timer);
      boom(0.7);
      noise(1.2, 0.2, 'bandpass', 400, 5000, 0);
      label.textContent = 'MEMBUKA HASIL...';
      openResult();
    }, 1000);
  }

  function chooseMode(classicUrl) {   // NESTA-FASE33
    var a = document.getElementById('choose-classic');
    if (!panels.choose) { window.location.href = classicUrl; return; }
    if (a) { a.setAttribute('href', classicUrl); }
    show('choose');
  }

  function openResult() {
    var fd = new FormData();
    fd.append('_token', token);
    post(d.openUrl, fd).then(function (res) {
      if (res.data && res.data.ok) {
        show('open');
        fanfare();
        setTimeout(function () {   // NESTA-FASE33: setelah hasil dibuka, Kepala Sekolah memilih tampilan
          try { if (document.fullscreenElement) { sessionStorage.setItem('nesta_fs', '1'); } } catch (e) { /* abaikan */ }
          chooseMode(res.data.url);
        }, 2400);
      } else {
        fail((res.data && res.data.message) || 'Hasil gagal dibuka.');
      }
    }).catch(function () { fail('Koneksi bermasalah saat membuka hasil. Ulangi dari awal.'); });
  }
});