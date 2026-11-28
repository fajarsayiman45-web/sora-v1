<#
.SYNOPSIS
    NESTA E-VOTING - Fase 24: Scan tangan "tahan layar", suara dramatis, lagu pemenang, susunan calon presisi

.DESCRIPTION
    1. SCAN TANGAN (layar Pembukaan Hasil): progres 0-100% hanya berjalan SELAMA layar/tangan ditekan dan ditahan.
       Jika sentuhan dilepas, progres kembali ke 0%. Lama progres sekitar 8 detik (tidak cepat).
    2. SUARA lebih dramatis (dibuat otomatis, tanpa berkas): dengung rendah yang naik saat scan,
       detak jantung saat countdown, dentuman, riser, drumroll, simbal.
    3. SUARA PEMENANG: saat pemenang diumumkan memutar berkas winner.mp3 (efek suara), lalu lagu
       champions.mp3 DIULANG TERUS sampai halaman ditutup. Berkas audio Anda taruh sendiri di
       public\assets\sounds\ (lihat BACA-SAYA.txt yang dibuat skrip ini). Jika berkas tidak ada,
       dipakai suara buatan otomatis.
    4. LAYAR PERHITUNGAN: calon dibagi PRESISI atas-bawah (6 = 3+3, 4 = 2+2, 5 = 3+2, 8 = 4+4),
       kartu elegan (emas), semua muat satu layar.

    TIDAK ADA perubahan database dan rute.
    File lama dicadangkan ke storage\cache\backup-fase24-...
    Aman dijalankan berulang kali. Syarat: Fase 22 dan Fase 23 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-4])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase24-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Written  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/5 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
}
function Find-Tool { param([string]$Name,[string[]]$Patterns)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    foreach ($p in $Patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}
function Get-HttpStatus { param([string]$Url)
    try { return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop).StatusCode }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    $dest = Join-Path $BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
}
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        if (-not (($old -match $MARK_RE) -or $Force)) { Say-Warn "$Rel sudah Anda ubah sendiri, dilewati (pakai -Force)."; return }
        if (($old -replace "`r`n", "`n") -eq $c) { Write-Host "  [=] $Rel (sudah sama)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [~] $Rel (DIGANTI) - $Note" -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
    [void]$script:Written.Add($full)
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex,[string]$Guard='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn "$Rel tidak ditemukan."; return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) { Say-Warn "$Rel sudah Anda ubah sendiri, tidak ditambal (pakai -Force)."; return }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if (($Guard -ne '' -and $text.Contains($Guard)) -or $text.Contains($newN)) {
        Write-Host "  [=] $Rel (tambalan sudah terpasang)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya."; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya."; return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
    [void]$script:Written.Add($full)
}

# =====================================================================
#  CSS: scan tahan layar
# =====================================================================
$A_ScanHoldCss = @'
/* NESTA-FASE24 - scan tangan "tahan layar". Tanpa style="" di HTML karena diblokir CSP. */
.hx-wrap {
  cursor: pointer; touch-action: none; user-select: none; -webkit-user-select: none;
  -webkit-touch-callout: none; -webkit-tap-highlight-color: transparent;
}
/* Sebelum ditekan: tangan redup + cincin berdenyut sebagai petunjuk */
.hx-wrap:not(.holding) .hx-hand { opacity: .4; animation: none; }
.hx-wrap:not(.holding) .hx-line { opacity: 0; }
.hx-wrap::after {
  content: ''; position: absolute; inset: 18%; border-radius: 50%; pointer-events: none;
  border: 3px solid rgba(125, 211, 252, .7); animation: hxcue 1.6s ease-out infinite;
}
.hx-wrap.holding::after { animation: none; opacity: 0; }
@keyframes hxcue { 0% { transform: scale(.7); opacity: .9; } 100% { transform: scale(1.25); opacity: 0; } }

/* Saat ditahan: tangan menyala, cincin lebih cepat */
.hx-wrap.holding .hx-hand { opacity: 1; filter: drop-shadow(0 0 14px rgba(125, 211, 252, .9)); }
.hx-wrap.holding .hx-line { animation-duration: .9s; }
.hx-wrap.holding .hx-r1 { animation-duration: 2.6s; }
.hx-wrap.holding .hx-r3 { animation-duration: 1.8s; }
.hx-wrap.holding .hx-circuit { animation-duration: .8s; }
@media (prefers-reduced-motion: reduce) { .hx-wrap::after { animation: none !important; } }
'@

# =====================================================================
#  JS: ceremony.js (diganti utuh)
# =====================================================================
$A_CeremonyJs = @'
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
  function runScan() {
    show('scan');
    var wrap = document.querySelector('.hx-wrap');
    var DUR = 8000;   // lama menahan sampai 100% (milidetik). 8000 = 8 detik. Ubah angka ini bila perlu.
    var steps = [
      [0,  'Membaca telapak tangan...'],
      [25, 'Memindai pola telapak tangan...'],
      [55, 'Mencocokkan identitas Kepala Sekolah...'],
      [85, 'Memverifikasi otorisasi...']
    ];
    var HINT = 'Tekan dan TAHAN tangan di layar untuk memindai';
    var holding = false, done = false, t0 = 0, raf = 0, lastTen = -1, drone = null;

    function setPct(p) {
      if (hxPct) { hxPct.textContent = String(p); }
      if (hxProg) { hxProg.value = p; }
    }
    function setMsg(p) {
      var m = steps[0][1];
      for (var i = 0; i < steps.length; i++) { if (p >= steps[i][0]) { m = steps[i][1]; } }
      if (scanText) { scanText.textContent = m; }
    }
    setPct(0);
    if (scanText) { scanText.textContent = HINT; }

    function frame(ts) {
      if (!holding || done) { return; }
      if (!t0) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / DUR);
      var p = Math.floor(k * 100);
      setPct(p); setMsg(p);
      if (drone) { drone.set(p); }
      var ten = Math.floor(p / 10);
      if (ten !== lastTen && p < 100) { lastTen = ten; beep(380 + ten * 55, 0.1, 0.05); }
      if (k < 1) { raf = window.requestAnimationFrame(frame); return; }
      complete();
    }

    function begin(ev) {
      if (done || holding) { return; }
      if (ev && ev.preventDefault) { ev.preventDefault(); }
      if (ev && ev.pointerId !== undefined && wrap.setPointerCapture) { try { wrap.setPointerCapture(ev.pointerId); } catch (e) { /* abaikan */ } }
      audio();
      holding = true; t0 = 0; lastTen = -1;
      wrap.classList.add('holding');
      drone = startDrone();
      tone(300, 0.25, 0.08, 'sine', 0, 600);
      raf = window.requestAnimationFrame(frame);
    }

    function end() {
      if (done || !holding) { return; }
      holding = false;
      window.cancelAnimationFrame(raf);
      wrap.classList.remove('holding');
      if (drone) { drone.stop(); drone = null; }
      setPct(0);
      if (scanText) { scanText.textContent = 'Sentuhan dilepas. Pemindaian diulang dari 0%. ' + HINT + '.'; }
      tone(300, 0.35, 0.08, 'sawtooth', 0, 90);
    }

    function complete() {
      done = true; holding = false;
      wrap.classList.remove('holding');
      if (drone) { drone.stop(); drone = null; }
      setPct(100);
      if (scanText) { scanText.textContent = 'Identitas terverifikasi'; }
      boom(0.55);
      tone(880, 0.6, 0.1, 'triangle', 0.1); tone(1320, 0.8, 0.08, 'triangle', 0.3);
      setTimeout(runCount, 1300);
    }

    wrap.addEventListener('pointerdown', begin);
    wrap.addEventListener('pointerup', end);
    wrap.addEventListener('pointercancel', end);
    wrap.addEventListener('lostpointercapture', end);
    wrap.addEventListener('contextmenu', function (ev) { ev.preventDefault(); });
    window.addEventListener('blur', end);
    document.addEventListener('keydown', function (ev) {
      if ((ev.key === ' ' || ev.key === 'Enter') && !ev.repeat && !panels.scan.hidden) { ev.preventDefault(); begin(null); }
    });
    document.addEventListener('keyup', function (ev) {
      if (ev.key === ' ' || ev.key === 'Enter') { end(); }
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

  function openResult() {
    var fd = new FormData();
    fd.append('_token', token);
    post(d.openUrl, fd).then(function (res) {
      if (res.data && res.data.ok) {
        show('open');
        fanfare();
        setTimeout(function () { window.location.href = res.data.url; }, 2400);
      } else {
        fail((res.data && res.data.message) || 'Hasil gagal dibuka.');
      }
    }).catch(function () { fail('Koneksi bermasalah saat membuka hasil. Ulangi dari awal.'); });
  }
});
'@

# =====================================================================
#  CSS: susunan calon presisi + kartu elegan (dimuat setelah reveal.css)
# =====================================================================
$A_RevealGridCss = @'
/* NESTA-FASE24 - susunan calon presisi (atas-bawah) dan kartu elegan. Dimuat SETELAH reveal.css. */
.rv-cands {
  display: flex; flex-direction: column; gap: 14px; overflow: hidden; padding: 6px 4px;
  grid-template-columns: none; align-content: normal; justify-content: stretch;
}
.rv-row { flex: 1 1 0; min-height: 0; display: flex; justify-content: center; gap: 14px; }

/* Lebar kartu SAMA di semua baris: (100% - jarak) / jumlah kolom. Baris yang calonnya lebih sedikit otomatis di tengah. */
.rv-c {
  flex: 0 0 calc((100% - (var(--cols, 3) - 1) * 14px) / var(--cols, 3));
  min-width: 0; min-height: 0; height: 100%; box-sizing: border-box;
  padding: 16px 10px 10px; gap: 6px; border-radius: 22px; justify-content: flex-start;
  background: linear-gradient(160deg, rgba(20, 28, 58, .92), rgba(6, 9, 22, .94));
  border: 1.5px solid rgba(242, 210, 139, .28); box-shadow: 0 12px 30px rgba(0, 0, 0, .45);
}
.rv-c.lead {
  border-color: #f2d28b; transform: translateY(-3px);
  box-shadow: 0 0 0 3px rgba(242, 210, 139, .3), 0 0 44px rgba(242, 210, 139, .4), 0 14px 34px rgba(0, 0, 0, .5);
}
.rv-c-no { top: -10px; left: -6px; width: 38px; height: 38px; font-size: 1.15rem; border-color: rgba(242, 210, 139, .75); }

/* Foto mengisi sisa tinggi kartu */
.rv-c-phs { flex: 1 1 0; min-height: 0; width: 100%; gap: 6px; }
.rv-c-phs .rv-c-ph + .rv-c-ph { margin-left: 0; }
.rv-c-ph { flex: 1 1 0; min-width: 0; width: auto; height: 100%; object-fit: cover; object-position: center 20%; border-radius: 14px; border: 1.5px solid rgba(242, 210, 139, .45); }
.rv-c-ph-empty { flex: 1 1 0; min-width: 0; height: 100%; }

.rv-c-name { font-size: clamp(.8rem, 2.1vh, 1.2rem); line-height: 1.2; flex: 0 0 auto; }
.rv-c-v { font-size: clamp(1.7rem, 5.4vh, 3.4rem); flex: 0 0 auto; }
.rv-bar { flex: 0 0 auto; height: 10px; }
.rv-c-pct { flex: 0 0 auto; font-size: clamp(.7rem, 1.8vh, .95rem); }

@media (max-width: 575.98px) {
  .rv-cands, .rv-row { gap: 8px; }
  .rv-c { flex-basis: calc((100% - (var(--cols, 3) - 1) * 8px) / var(--cols, 3)); padding: 12px 6px 8px; border-radius: 16px; }
  .rv-c-no { width: 30px; height: 30px; font-size: .95rem; }
  .rv-c-name { font-size: .7rem; }
}
'@

# =====================================================================
#  JS: reveal.js (diganti utuh)
# =====================================================================
$A_RevealJs = @'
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
  function setChampVol(v) { if (usable(champA)) { champA.volume = v; } }
  function startChamp() {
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
  function announce(cat) {
    byId('rv-drum-cat').textContent = cat.name;
    show('drum');
    snareRoll(3400);
    riser(3.4);
    wait(3500, function () { showWinner(cat); });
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
    show('winner');
    flash();
    boom(0.5);
    playWinnerSfx();              // efek suara pemenang (winner.mp3, atau suara buatan)
    wait(1700, startChamp);       // lalu lagu champions.mp3, DIULANG terus sampai halaman ditutup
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
    cats.forEach(function (c) {
      var row = el('div', 'rv-sum-row');
      var left = el('div');
      left.appendChild(el('div', 'rv-sum-cat', c.name));
      var nm = c.total === 0 ? 'Belum ada suara' : (c.tie ? 'SERI: ' + c.winners.join(' / ') : c.winners[0]);
      left.appendChild(el('div', 'rv-sum-name', nm));
      row.appendChild(left);
      var top = c.options.filter(function (o) { return o.winner; })[0];
      row.appendChild(el('div', 'rv-sum-v', (top && c.total > 0) ? top.votes + ' suara' : ''));
      box.appendChild(row);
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
'@

# =====================================================================
#  Petunjuk berkas suara
# =====================================================================
$T_ReadMe = @'
NESTA-FASE24 - Berkas suara untuk layar pembukaan hasil
=======================================================

Taruh berkas di folder ini (public\assets\sounds\) dengan NAMA PERSIS:

  winner.mp3     Efek suara saat pemenang diumumkan
                 (unduh dari https://www.evolveaudiofx.com/soundfx , pilih yang pendek 2-6 detik,
                  mis. fanfare / applause / win, lalu ubah namanya menjadi winner.mp3)

  champions.mp3  Lagu pemenang. DIULANG terus sampai halaman ditutup.
                 (lagu "We Are The Champions" - Queen)

  ceremony.mp3   (opsional) musik latar tegang selama pembukaan, diulang. Berhenti saat lagu pemenang mulai.

Catatan:
- Jika berkas tidak ada, aplikasi memakai suara buatan otomatis (dentuman, drumroll, fanfare).
  Hanya lagu champions yang tidak ada penggantinya.
- Lagu dan efek suara berhak cipta. Pakai berkas yang Anda punya izin/lisensinya.
  Cek syarat pemakaian di situs penyedia efek suara.
- Format .mp3 paling aman di semua HP dan komputer.
- Setelah menaruh berkas, tekan Ctrl+F5 di browser.
'@

# =====================================================================
#  Tambalan
# =====================================================================
$P_ScanLinkOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanhand.css')) ?>?v=23">
'@
$P_ScanLinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanhand.css')) ?>?v=23">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanhold.css')) ?>?v=24">
'@

$P_StageVerRegex = @'
ceremony\.js'\)\) \?>(\?v=\d+)?
'@
$P_StageVerNew = @'
ceremony.js')) ?>?v=24
'@

$P_RvDataOld = @'
data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>">
'@
$P_RvDataNew = @'
data-music-src="<?= e(url('/assets/sounds/ceremony.mp3')) ?>"
     data-win-src="<?= e(url('/assets/sounds/winner.mp3')) ?>"
     data-champ-src="<?= e(url('/assets/sounds/champions.mp3')) ?>">
'@

$P_RvCssOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal.css')) ?>?v=22">
'@
$P_RvCssNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal.css')) ?>?v=22">
<link rel="stylesheet" href="<?= e(url('/assets/css/reveal-grid.css')) ?>?v=24">
'@

$P_RvJsOld = @'
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=22"></script>
'@
$P_RvJsNew = @'
<script src="<?= e(url('/assets/js/reveal.js')) ?>?v=24"></script>
'@

foreach ($n in 'P_ScanLinkOld','P_ScanLinkNew','P_StageVerRegex','P_StageVerNew','P_RvDataOld','P_RvDataNew','P_RvCssOld','P_RvCssNew','P_RvJsOld','P_RvJsNew') {
    Set-Variable -Name $n -Value ((Get-Variable -Name $n -ValueOnly).TrimEnd("`r","`n"))
}

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 24 | Scan tahan layar, suara dramatis, lagu pemenang, susunan presisi' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 22 / 23'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\results\reveal.php','public\assets\js\ceremony.js','public\assets\js\reveal.js','public\assets\css\scanhand.css','public\assets\css\reveal.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22 dan Fase 23.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file CSS, JavaScript, dan petunjuk suara'
    foreach ($d in @('public/assets/css','public/assets/js','public/assets/sounds')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
    }
    Write-Full 'public/assets/css/scanhold.css'      $A_ScanHoldCss   'gaya scan tahan layar (tangan redup lalu menyala)'
    Write-Full 'public/assets/js/ceremony.js'        $A_CeremonyJs    'scan hanya jalan saat ditahan, suara dramatis, countdown detak jantung'
    Write-Full 'public/assets/css/reveal-grid.css'   $A_RevealGridCss 'susunan calon atas-bawah presisi + kartu elegan'
    Write-Full 'public/assets/js/reveal.js'          $A_RevealJs      'perhitungan: susunan presisi, suara dramatis, winner.mp3 + champions.mp3 diulang'
    Write-Full 'public/assets/sounds/BACA-SAYA.txt'  $T_ReadMe        'petunjuk nama berkas suara'

    Show-Step 3 'Menambal tampilan'
    Patch-File 'app/Views/ceremony/stage.php' $P_ScanLinkOld $P_ScanLinkNew 'memuat scanhold.css' -Guard 'scanhold.css'
    Patch-File 'app/Views/layouts/stage.php'  $P_StageVerRegex $P_StageVerNew 'ceremony.js bernomor versi 24' -Regex -Guard '?v=24'
    Patch-File 'app/Views/results/reveal.php' $P_RvDataOld $P_RvDataNew 'alamat winner.mp3 dan champions.mp3' -Guard 'data-champ-src'
    Patch-File 'app/Views/results/reveal.php' $P_RvCssOld $P_RvCssNew 'memuat reveal-grid.css' -Guard 'reveal-grid.css'
    Patch-File 'app/Views/results/reveal.php' $P_RvJsOld  $P_RvJsNew  'reveal.js bernomor versi 24' -Guard 'reveal.js'')) ?>?v=24'
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa sintaks PHP'
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $o = & $php -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Write-Host ('  [x] ' + $f + ' : ' + ($o -join ' ')) -ForegroundColor Red }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
    }

    Show-Step 5 'Uji cepat lewat Apache'
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/scanhold.css','/assets/css/reveal-grid.css','/assets/js/ceremony.js','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    $snd = Join-Path $ProjectRoot 'public\assets\sounds'
    foreach ($f in @('winner.mp3','champions.mp3')) {
        if (Test-Path (Join-Path $snd $f)) { Say-Ok ($f + ' ditemukan') }
        else { Write-Host ('  [i] ' + $f + ' belum ada di public\assets\sounds (lihat BACA-SAYA.txt). Sementara dipakai suara buatan.') -ForegroundColor Cyan }
    }

    Write-Host ''
    Write-Host '  FASE 24 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Uji: Pembukaan Hasil > Ulangi > PIN > TAHAN tangan di layar sampai 100%.' -ForegroundColor Green
    Write-Host '  Lama menahan: public\assets\js\ceremony.js, cari "var DUR = 8000;".' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
