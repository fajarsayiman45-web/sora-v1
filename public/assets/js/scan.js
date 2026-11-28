// NESTA-FASE10
document.addEventListener('DOMContentLoaded', function () {
  var card = document.getElementById('login-card');
  if (!card) { return; }

  var base = (card.getAttribute('data-base') || '').replace(/\/+$/, '');
  var tabs = card.querySelectorAll('[data-tab]');
  var panels = card.querySelectorAll('[data-tab-panel]');

  var box = document.getElementById('scan-box');
  var video = document.getElementById('scan-video');
  var canvas = document.getElementById('scan-canvas');
  var msg = document.getElementById('scan-msg');
  var startBtn = document.getElementById('scan-start');
  var stopBtn = document.getElementById('scan-stop');
  var fileInput = document.getElementById('scan-file');
  var codeInput = document.getElementById('scan-code');
  var goBtn = document.getElementById('scan-go');
  var ctx = canvas.getContext('2d', { willReadFrequently: true });
  var stream = null, raf = 0, scanning = false;

  function setMsg(text, kind) {
    msg.textContent = text;
    msg.className = 'scan-msg' + (kind ? ' ' + kind : '');
  }

  function showTab(name) {
    tabs.forEach(function (b) {
      var on = b.getAttribute('data-tab') === name;
      b.classList.toggle('active', on);
      b.setAttribute('aria-selected', on ? 'true' : 'false');
    });
    panels.forEach(function (p) { p.hidden = (p.getAttribute('data-tab-panel') !== name); });
    if (name !== 'voter') { stopCamera(); }
  }
  tabs.forEach(function (b) {
    b.addEventListener('click', function () { showTab(b.getAttribute('data-tab')); });
  });
  if (location.hash === '#admin') { showTab('admin'); }
  else if (location.hash === '#pemilih') { showTab('voter'); }

  // Mengambil kode token dari isi QR. Hanya bentuk /v/{kode heksadesimal} atau kodenya saja yang diterima.
  function extract(text) {
    text = String(text || '').trim();
    var m = text.match(/\/v\/([A-Fa-f0-9]{32,128})(?:[\/?#]|$)/);
    if (m) { return m[1].toLowerCase(); }
    if (/^[A-Fa-f0-9]{32,128}$/.test(text)) { return text.toLowerCase(); }
    return null;
  }

  // Selalu diarahkan ke website ini sendiri, bukan ke alamat yang tertulis di QR.
  function goToken(text) {
    var t = extract(text);
    if (!t) { return false; }
    stopCamera();
    setMsg('QR dikenali. Membuka surat suara...', 'ok');
    window.location.href = base + '/v/' + t;
    return true;
  }

  function stopCamera() {
    scanning = false;
    if (raf) { cancelAnimationFrame(raf); raf = 0; }
    if (stream) {
      stream.getTracks().forEach(function (t) { t.stop(); });
      stream = null;
    }
    if (video) { video.srcObject = null; }
    if (box) { box.hidden = true; }
    if (startBtn) { startBtn.hidden = false; }
    if (stopBtn) { stopBtn.hidden = true; }
  }

  function tick() {
    if (!scanning) { return; }
    if (video.readyState === video.HAVE_ENOUGH_DATA && video.videoWidth) {
      var scale = Math.min(1, 640 / video.videoWidth);
      var w = Math.round(video.videoWidth * scale);
      var h = Math.round(video.videoHeight * scale);
      canvas.width = w;
      canvas.height = h;
      ctx.drawImage(video, 0, 0, w, h);
      var img = ctx.getImageData(0, 0, w, h);
      var code = window.jsQR(img.data, w, h, { inversionAttempts: 'dontInvert' });
      if (code && code.data) {
        if (goToken(code.data)) { return; }
        setMsg('QR terbaca, tetapi bukan QR kartu pemilih NESTA.', 'bad');
      }
    }
    raf = requestAnimationFrame(tick);
  }

  function startCamera() {
    if (!window.jsQR) {
      setMsg('Pemindai belum termuat (butuh internet). Gunakan "Pilih / foto gambar QR" atau tempel kode.', 'bad');
      return;
    }
    if (!window.isSecureContext || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      setMsg('Kamera hanya bisa dibuka lewat HTTPS atau localhost. Gunakan "Pilih / foto gambar QR" di bawah.', 'bad');
      return;
    }
    setMsg('Meminta izin kamera...', '');
    navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' } }, audio: false })
      .then(function (s) {
        stream = s;
        video.srcObject = s;
        box.hidden = false;
        startBtn.hidden = true;
        stopBtn.hidden = false;
        var p = video.play();
        if (p && p.catch) { p.catch(function () {}); }
        scanning = true;
        setMsg('Arahkan kamera ke QR Code...', '');
        tick();
      })
      .catch(function () {
        setMsg('Kamera tidak bisa dibuka. Izinkan akses kamera di browser, atau pakai "Pilih / foto gambar QR".', 'bad');
      });
  }

  startBtn.addEventListener('click', startCamera);
  stopBtn.addEventListener('click', function () { stopCamera(); setMsg('', ''); });
  window.addEventListener('pagehide', stopCamera);

  // Baca QR dari gambar / foto
  fileInput.addEventListener('change', function () {
    var f = fileInput.files && fileInput.files[0];
    if (!f) { return; }
    if (!window.jsQR) {
      setMsg('Pemindai belum termuat (butuh internet). Tempel kode secara manual.', 'bad');
      fileInput.value = '';
      return;
    }
    if (!window.createImageBitmap) {
      setMsg('Browser ini tidak bisa membaca gambar. Tempel kode secara manual.', 'bad');
      fileInput.value = '';
      return;
    }
    setMsg('Membaca gambar...', '');
    window.createImageBitmap(f).then(function (bmp) {
      var scale = Math.min(1, 1600 / Math.max(bmp.width, bmp.height));
      var w = Math.max(1, Math.round(bmp.width * scale));
      var h = Math.max(1, Math.round(bmp.height * scale));
      canvas.width = w;
      canvas.height = h;
      ctx.drawImage(bmp, 0, 0, w, h);
      if (bmp.close) { bmp.close(); }
      var img = ctx.getImageData(0, 0, w, h);
      var code = window.jsQR(img.data, w, h, { inversionAttempts: 'attemptBoth' });
      if (code && code.data && goToken(code.data)) { return; }
      setMsg('QR tidak terbaca pada gambar ini. Coba foto yang lebih dekat dan terang.', 'bad');
    }).catch(function () {
      setMsg('Gambar tidak dapat dibaca.', 'bad');
    });
    fileInput.value = '';
  });

  // Tempel kode manual
  function manual() {
    if (!goToken(codeInput.value)) {
      setMsg('Kode tidak dikenali. Tempel alamat lengkap atau kode dari kartu.', 'bad');
    }
  }
  goBtn.addEventListener('click', manual);
  codeInput.addEventListener('keydown', function (ev) {
    if (ev.key === 'Enter') { ev.preventDefault(); manual(); }
  });
});