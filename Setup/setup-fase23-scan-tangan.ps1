<#
.SYNOPSIS
    NESTA E-VOTING - Fase 23: Scan tangan bergaya hologram + progres 0-100% sebelum countdown

.DESCRIPTION
    Mengubah HANYA tahap "HAND SCAN" pada layar Pembukaan Hasil (Kepala Sekolah):
      1. Tampilan tangan hologram biru: lingkaran cahaya berputar, garis sirkuit, titik bercahaya.
      2. Progres 0% sampai 100% (angka besar + bar) selama sekitar 5 detik.
      3. Setelah 100% baru masuk countdown 10 sampai 1 (bagian ini tidak berubah).

    File:
      BARU    public/assets/css/scanhand.css
      GANTI   public/assets/js/ceremony.js            (urutan scan + progres)
      TAMBAL  app/Views/ceremony/stage.php            (blok panel scan)
      TAMBAL  app/Views/layouts/stage.php             (ceremony.js diberi ?v=23)

    TIDAK ADA perubahan database dan rute.
    File lama dicadangkan ke storage\cache\backup-fase23-...
    Aman dijalankan berulang kali. Syarat: Fase 07 sudah dijalankan.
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-3])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase23-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
#  CSS BARU
# =====================================================================
$A_ScanHandCss = @'
/* NESTA-FASE23 - scan tangan hologram. Tanpa style="" di HTML karena diblokir CSP. */
.hx-wrap {
  position: relative; width: min(80vw, 52vh, 380px); aspect-ratio: 1 / 1; margin: 0 auto;
}
.hx-svg { width: 100%; height: 100%; display: block; overflow: visible; }

/* Cincin cahaya berputar */
.hx-ring { fill: none; stroke: #38bdf8; stroke-linecap: round; transform-box: fill-box; transform-origin: center; }
.hx-r1 { stroke-width: 5; stroke-opacity: .85; animation: hxspin 9s linear infinite; }
.hx-r2 { stroke-width: 2; stroke-opacity: .55; animation: hxspin 14s linear infinite reverse; }
.hx-r3 { stroke-width: 3; stroke-opacity: .7; animation: hxspin 6s linear infinite; }
.hx-r4 { stroke-width: 1.5; stroke-opacity: .35; }
@keyframes hxspin { to { transform: rotate(360deg); } }

/* Garis sirkuit di sekeliling */
.hx-circuit { fill: none; stroke: #38bdf8; stroke-width: 1.6; stroke-opacity: .55; animation: hxflick 3s ease-in-out infinite; }
.hx-node { fill: #7dd3fc; stroke: none; }
@keyframes hxflick { 0%, 100% { stroke-opacity: .3; } 50% { stroke-opacity: .85; } }

/* Tangan */
.hx-hand { fill: url(#hxHand); stroke: #bae6fd; stroke-width: 2; stroke-opacity: .8; animation: hxbreath 2.2s ease-in-out infinite; transform-box: fill-box; transform-origin: center; }
@keyframes hxbreath { 0%, 100% { opacity: .85; } 50% { opacity: 1; } }

/* Titik bercahaya di ujung jari dan telapak */
.hx-dot { fill: #e0f2fe; animation: hxdot 1.4s ease-in-out infinite; transform-box: fill-box; transform-origin: center; }
.hx-dot:nth-child(2) { animation-delay: .2s; } .hx-dot:nth-child(3) { animation-delay: .4s; }
.hx-dot:nth-child(4) { animation-delay: .6s; } .hx-dot:nth-child(5) { animation-delay: .8s; }
.hx-dot:nth-child(6) { animation-delay: 1s; }
@keyframes hxdot { 0%, 100% { transform: scale(.7); opacity: .6; } 50% { transform: scale(1.5); opacity: 1; } }

/* Garis pemindai naik-turun di atas tangan */
.hx-line {
  position: absolute; left: 24%; right: 24%; top: 22%; height: 3px; border-radius: 3px;
  background: linear-gradient(90deg, transparent, #e0f2fe, transparent);
  box-shadow: 0 0 16px 5px rgba(125, 211, 252, .85);
  animation: hxscan 1.5s ease-in-out infinite alternate;
}
@keyframes hxscan { from { top: 22%; } to { top: 78%; } }

/* Persen dan bar progres */
.hx-pct { font-size: clamp(2.6rem, 9vw, 4.6rem); font-weight: 900; line-height: 1; color: #fff; font-variant-numeric: tabular-nums; text-shadow: 0 0 28px rgba(56, 189, 248, .8); }
.hx-pct small { font-size: .5em; font-weight: 700; color: #7dd3fc; }
progress.hx-prog {
  display: block; width: min(86vw, 380px); height: 12px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.hx-prog::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.hx-prog::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #67e8f9); border-radius: 99px; box-shadow: 0 0 14px rgba(103, 232, 249, .8); }
progress.hx-prog::-moz-progress-bar { background: linear-gradient(90deg, #38bdf8, #67e8f9); border-radius: 99px; }

@media (prefers-reduced-motion: reduce) {
  .hx-ring, .hx-circuit, .hx-hand, .hx-dot, .hx-line { animation: none !important; }
}
'@

# =====================================================================
#  JS (diganti utuh)
# =====================================================================
$A_CeremonyJs = @'
// NESTA-FASE23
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

  // ---- Suara (dibuat dengan WebAudio, tanpa berkas) ----
  var ctx = null;
  function audio() {
    if (!ctx) {
      var C = window.AudioContext || window.webkitAudioContext;
      if (C) { try { ctx = new C(); } catch (e) { ctx = null; } }
    }
    return ctx;
  }
  function beep(freq, dur, vol) {
    if (!sound) { return; }
    var c = audio();
    if (!c) { return; }
    try {
      var o = c.createOscillator(), g = c.createGain();
      o.type = 'sine';
      o.frequency.value = freq;
      g.gain.setValueAtTime(vol || 0.08, c.currentTime);
      g.gain.exponentialRampToValueAtTime(0.0001, c.currentTime + dur);
      o.connect(g);
      g.connect(c.destination);
      o.start();
      o.stop(c.currentTime + dur);
    } catch (e) { /* abaikan */ }
  }
  function startMusic() {
    if (!music) { return; }
    try {
      var a = new Audio(d.musicSrc);
      a.loop = true;
      a.volume = 0.5;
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

  // ---- Urutan upacara ----
  // Scan tangan: progres 0% sampai 100%, baru lanjut ke countdown.
  function runScan() {
    show('scan');
    var DUR = 5200;            // lama progres (milidetik). Ubah angka ini bila ingin lebih cepat / lambat.
    var steps = [
      [0,  'Memulai pemindaian tangan...'],
      [25, 'Membaca pola telapak tangan...'],
      [55, 'Mencocokkan identitas Kepala Sekolah...'],
      [85, 'Memverifikasi otorisasi...']
    ];
    var t0 = null, lastTen = -1;

    function setPct(p) {
      if (hxPct) { hxPct.textContent = String(p); }
      if (hxProg) { hxProg.value = p; }
      var msg = steps[0][1];
      for (var i = 0; i < steps.length; i++) { if (p >= steps[i][0]) { msg = steps[i][1]; } }
      if (scanText) { scanText.textContent = msg; }
    }
    setPct(0);

    function frame(ts) {
      if (t0 === null) { t0 = ts; }
      var k = Math.min(1, (ts - t0) / DUR);
      var eased = k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;   // pelan di awal dan akhir
      var p = Math.round(eased * 100);
      setPct(p);
      var ten = Math.floor(p / 10);
      if (ten !== lastTen && p < 100) { lastTen = ten; beep(420 + ten * 60, 0.12, 0.05); }
      if (k < 1) { window.requestAnimationFrame(frame); return; }
      setPct(100);
      if (scanText) { scanText.textContent = 'Identitas terverifikasi'; }
      beep(880, 0.5, 0.1);
      setTimeout(runCount, 1100);
    }
    window.requestAnimationFrame(frame);
  }

  function runCount() {
    show('count');
    var n = seconds;
    num.textContent = n;
    function bump() { num.classList.remove('tick'); void num.offsetWidth; num.classList.add('tick'); }
    bump();
    beep(660, 0.15);
    var timer = setInterval(function () {
      n--;
      num.textContent = n;
      bump();
      if (n > 0) { beep(660, 0.15); return; }
      clearInterval(timer);
      beep(990, 0.6, 0.12);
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
        beep(523, 0.4, 0.1); setTimeout(function () { beep(659, 0.4, 0.1); }, 250); setTimeout(function () { beep(784, 0.7, 0.1); }, 500);
        setTimeout(function () { window.location.href = res.data.url; }, 2400);
      } else {
        fail((res.data && res.data.message) || 'Hasil gagal dibuka.');
      }
    }).catch(function () { fail('Koneksi bermasalah saat membuka hasil. Ulangi dari awal.'); });
  }
});
'@

# =====================================================================
#  Tambalan
# =====================================================================
$P_ScanRegex = '(?s)<section class="panel" data-panel="scan" hidden>.*?</section>'
$P_ScanNew = @'
<section class="panel" data-panel="scan" hidden>
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanhand.css')) ?>?v=23">
      <div class="stage-state scanning">HAND SCAN</div>
      <div class="hx-wrap">
        <svg class="hx-svg" viewBox="0 0 400 400" aria-hidden="true">
          <defs>
            <radialGradient id="hxBg" cx="50%" cy="50%" r="50%">
              <stop offset="0" stop-color="#1d4ed8" stop-opacity=".6"/>
              <stop offset="1" stop-color="#050816" stop-opacity="0"/>
            </radialGradient>
            <linearGradient id="hxHand" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stop-color="#7dd3fc"/>
              <stop offset="1" stop-color="#0ea5e9"/>
            </linearGradient>
            <filter id="hxGlow" x="-30%" y="-30%" width="160%" height="160%">
              <feGaussianBlur stdDeviation="6" result="b"/>
              <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
            </filter>
          </defs>
          <circle cx="200" cy="200" r="198" fill="url(#hxBg)"/>

          <g class="hx-circuit">
            <polyline points="4,70 60,70 88,98 150,98"/>
            <polyline points="4,120 40,120 62,142"/>
            <polyline points="396,60 340,60 312,88 262,88"/>
            <polyline points="396,330 350,330 322,302"/>
            <polyline points="4,330 56,330 84,302 130,302"/>
            <polyline points="396,150 366,150 346,170"/>
            <polyline points="120,396 120,360 150,336"/>
            <polyline points="290,396 290,364 262,338"/>
            <circle class="hx-node" cx="150" cy="98" r="3"/>
            <circle class="hx-node" cx="62" cy="142" r="3"/>
            <circle class="hx-node" cx="262" cy="88" r="3"/>
            <circle class="hx-node" cx="322" cy="302" r="3"/>
            <circle class="hx-node" cx="130" cy="302" r="3"/>
            <circle class="hx-node" cx="346" cy="170" r="3"/>
          </g>

          <circle class="hx-ring hx-r1" cx="200" cy="200" r="178" stroke-dasharray="560 560"/>
          <circle class="hx-ring hx-r2" cx="200" cy="200" r="160" stroke-dasharray="14 10"/>
          <circle class="hx-ring hx-r3" cx="200" cy="200" r="142" stroke-dasharray="300 600"/>
          <circle class="hx-ring hx-r4" cx="200" cy="200" r="124"/>

          <g filter="url(#hxGlow)">
            <rect class="hx-hand" x="150" y="205" width="102" height="98" rx="40"/>
            <rect class="hx-hand" x="152" y="140" width="22" height="100" rx="11"/>
            <rect class="hx-hand" x="178" y="116" width="22" height="124" rx="11"/>
            <rect class="hx-hand" x="204" y="124" width="22" height="116" rx="11"/>
            <rect class="hx-hand" x="230" y="160" width="21" height="80" rx="10.5"/>
            <rect class="hx-hand" x="114" y="214" width="22" height="78" rx="11" transform="rotate(-38 125 253)"/>
          </g>

          <g>
            <circle class="hx-dot" cx="163" cy="150" r="5"/>
            <circle class="hx-dot" cx="189" cy="126" r="5"/>
            <circle class="hx-dot" cx="215" cy="134" r="5"/>
            <circle class="hx-dot" cx="240" cy="170" r="5"/>
            <circle class="hx-dot" cx="108" cy="236" r="5"/>
            <circle class="hx-dot" cx="201" cy="262" r="7"/>
          </g>
        </svg>
        <div class="hx-line"></div>
      </div>
      <div class="hx-pct"><span id="hx-pct">0</span><small>%</small></div>
      <progress id="hx-prog" class="hx-prog" max="100" value="0"></progress>
      <p id="scan-text" class="stage-sub">Memulai pemindaian tangan...</p>
    </section>
'@
$P_ScanNew = $P_ScanNew.TrimEnd("`r","`n")

$P_VerOld = "ceremony.js')) ?>`"></script>"
$P_VerNew = "ceremony.js')) ?>?v=23`"></script>"

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 23 | Scan tangan hologram dan progres 0-100%' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 07'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','public\assets\js\ceremony.js','public\assets\css\ceremony.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 07.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file CSS dan JavaScript'
    Write-Full 'public/assets/css/scanhand.css' $A_ScanHandCss 'gaya tangan hologram, cincin, sirkuit, bar progres'
    Write-Full 'public/assets/js/ceremony.js'   $A_CeremonyJs  'scan tangan: progres 0-100% sebelum countdown'

    Show-Step 3 'Menambal tampilan'
    Patch-File 'app/Views/ceremony/stage.php' $P_ScanRegex $P_ScanNew 'panel scan tangan diganti tampilan hologram + progres' -Regex -Guard 'hx-wrap'
    Patch-File 'app/Views/layouts/stage.php'  $P_VerOld $P_VerNew 'ceremony.js bernomor versi 23 (menghindari cache lama)' -Guard '?v=23'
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
        foreach ($a in @('/assets/css/scanhand.css','/assets/js/ceremony.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 23 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Uji: Pembukaan Hasil > Ulangi (atau Buka Hasil) > masukkan PIN > lihat scan tangan.' -ForegroundColor Green
    Write-Host '  Mengatur lama progres: buka public\assets\js\ceremony.js, cari "var DUR = 5200;".' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
