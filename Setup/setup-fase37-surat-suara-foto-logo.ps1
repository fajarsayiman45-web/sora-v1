<#
.SYNOPSIS
    NESTA E-VOTING - Fase 37: Lanjutan perbaikan Surat Suara Pratama
    (foto calon digeser turun agar kepala tidak mepet atas, header dirampingkan, foto lebih besar, logo berkilau).

.DESCRIPTION
    FILE YANG DIPERBARUI (milik Fase 35/36, dicadangkan dulu):
      1. public/assets/css/ballot-nx.css   : aturan tampilan (foto, nomor, judul ramping, logo + kilatan, panel lebih rapat)
      2. public/assets/js/ballot-nx.js     : judul auto-fit ramping, pemisah deskripsi, logo + kilatan, warna atas foto

    FILE LAMA:
      3. app/Views/layouts/vote.php        : hanya nomor versi ballot-nx menjadi ?v=37 (agar browser memuat yang baru).
         Kalau Fase 35/36 belum pernah dijalankan, 2 baris pemuat ditambahkan.

    TIDAK ADA perubahan database. Dibuatkan RESTORE-FASE37.ps1 untuk membatalkan.
    Aman dijalankan berulang kali. Boleh dijalankan langsung tanpa Fase 35/36.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$Stamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase37-' + $Stamp)
$script:Written  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:NewFiles = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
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
    $r = ($Rel -replace '/', '\')
    $dest = Join-Path $script:BackupDir $r
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $FullPath $dest -Force }
    [void]$script:Backed.Add($r)
}
# Menulis file BARU (atau memperbarui file milik Fase 37 sendiri)
function Write-Full { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)
    $c   = $Content -replace "`r`n", "`n"
    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        if (($old -replace "`r`n", "`n") -eq $c) { Write-Host "  [=] $Rel (sudah sama)" -ForegroundColor DarkGray; [void]$script:Written.Add($full); return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [~] $Rel (DIGANTI) - $Note" -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        [void]$script:NewFiles.Add(($Rel -replace '/', '\'))
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
    [void]$script:Written.Add($full)
}
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}
function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Dibuat otomatis oleh setup-fase37 - mengembalikan file ke kondisi SEBELUM Fase 37')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($f in ($script:Backed | Select-Object -Unique)) {
        [void]$L.Add('Copy-Item -LiteralPath (Join-Path $bak ''' + $f + ''') -Destination (Join-Path $root ''' + $f + ''') -Force')
        [void]$L.Add('Write-Host ''  dikembalikan: ' + $f + '''')
    }
    foreach ($f in ($script:NewFiles | Select-Object -Unique)) {
        [void]$L.Add('Remove-Item -LiteralPath (Join-Path $root ''' + $f + ''') -Force -ErrorAction SilentlyContinue')
        [void]$L.Add('Write-Host ''  dihapus     : ' + $f + '''')
    }
    [void]$L.Add('Write-Host ''SELESAI. Tekan Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE37.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# =====================================================================
#  CSS BARU: ballot-nx.css
# =====================================================================
$A_Css = @'
/* NESTA-FASE37 - perbaikan tampilan Surat Suara Pratama (lanjutan Fase 37).
   Semua aturan diawali "body #ballot" supaya lebih kuat daripada CSS lama, dan tanpa style="" di HTML (CSP).
   Cara mengubah ukuran/posisi: cari bagian bertanda "UBAH DI SINI". */
@import url('https://cdn.jsdelivr.net/npm/@fontsource/cinzel@5/700.css');

/* ===================================================================
   1. KARTU CALON: semua POTRET + foto mengisi penuh (autofit)
   =================================================================== */
body #ballot .bl-grid {
  display: flex !important; flex-wrap: nowrap !important; justify-content: center !important; align-items: center !important;
  gap: clamp(4px, .7vw, 12px) !important; padding: 0 !important;
}
/* UBAH DI SINI: aspect-ratio 3 / 4 = potret biasa. Lebih ramping: 2 / 3. Lebih lebar: 4 / 5. */
body #ballot .cand:not(:has(.cand-photos.pair)) {
  height: 100% !important; width: auto !important; aspect-ratio: 3 / 4 !important;
  flex: 0 1 auto !important; min-width: 0 !important; max-width: 100% !important; margin: 0 !important;
}
body #ballot .cand-card { position: absolute !important; inset: 0 !important; }
body #ballot .cand-photos:not(.pair) { position: absolute !important; inset: 0 !important; display: block !important; }
/* Foto: penuh (boleh terpotong di pinggir). Digeser sedikit ke BAWAH supaya kepala tidak mepet atas / tertutup nomor.
   Celah di atas diisi warna merah latar foto (diambil otomatis oleh ballot-nx.js) dan disamarkan halus. */
body #ballot .cand-photos:not(.pair) .cand-ph {
  position: absolute !important; inset: 0 !important; width: 100% !important; height: 100% !important; overflow: hidden !important;
  background: var(--nx-top, #e30000) !important;
}
body #ballot .cand-photos:not(.pair) .cand-ph img {
  position: absolute !important; left: 0 !important; right: auto !important; bottom: auto !important;
  top: var(--nx-shift, 7%) !important;                       /* UBAH DI SINI: 7% = foto turun 7%. Lebih besar = kepala lebih ke bawah */
  width: 100% !important; height: 100% !important;
  object-fit: cover !important; object-position: center top !important;
  -webkit-mask-image: linear-gradient(to bottom, transparent 0, #000 5%); mask-image: linear-gradient(to bottom, transparent 0, #000 5%);
}

/* ===================================================================
   2. NOMOR URUT: paling atas tengah foto, huruf elegan, tepat di tengah bulatan
   =================================================================== */
body #ballot .cand-no {
  --nx-no: clamp(30px, min(15cqw, 11cqh), 60px);            /* UBAH DI SINI: ukuran bulatan */
  --nx-no-shift: 0em;                                         /* UBAH DI SINI: angka naik/turun, mis. .06em */
  position: absolute !important; top: clamp(6px, 3cqh, 16px) !important; left: 50% !important; right: auto !important; bottom: auto !important;
  transform: translateX(-50%) !important;
  width: var(--nx-no) !important; height: var(--nx-no) !important; aspect-ratio: 1 !important;
  border-radius: 50% !important; padding: var(--nx-no-shift) 0 0 0 !important; margin: 0 !important;
  display: flex !important; align-items: center !important; justify-content: center !important;
  text-align: center !important; line-height: 1 !important; letter-spacing: 0 !important; text-indent: 0 !important;
  font-family: 'Cinzel', 'Cormorant Garamond', 'Times New Roman', Times, serif !important;
  font-weight: 700 !important; font-size: calc(var(--nx-no) * .56) !important;
  font-variant-numeric: lining-nums !important; font-feature-settings: 'lnum' 1 !important;
}

/* ===================================================================
   3. KOTAK JUDUL: rata tengah, judul memanjang ke pinggir (ukuran dihitung ballot-nx.js),
      lalu Gugus Depan / sekolah / tahun di bawahnya, besar ke kecil
   =================================================================== */
body #ballot .bl-head {
  justify-content: center !important; align-items: center !important; gap: clamp(8px, 1.4vw, 22px) !important;
  padding: 5px 14px 7px !important;
}
body #ballot .bl-head-main {
  flex: 1 1 0 !important; min-width: 0 !important; text-align: center !important;
  display: flex !important; flex-direction: column !important; align-items: center !important; justify-content: center !important;
  padding-top: clamp(3px, .6vh, 8px) !important; padding-bottom: clamp(4px, .8vh, 10px) !important; /* UBAH DI SINI: jarak atas-bawah dalam kotak judul */
}
body #ballot .bl-kicker { width: 100% !important; max-width: none !important; text-align: center !important; margin: 0 auto !important; font-size: clamp(.46rem, .75vw, .6rem) !important; line-height: 1.2 !important; }
body #ballot .bl-title {
  width: 100% !important; max-width: none !important; text-align: center !important; margin: 0 auto !important;
  white-space: nowrap !important; overflow: visible !important; text-overflow: clip !important; line-height: 1.05 !important;
}
body #ballot .bl-desc {
  width: 100% !important; max-width: none !important; text-align: center !important; margin: .12em auto 0 !important;
  display: block !important; overflow: visible !important; -webkit-line-clamp: unset !important; line-clamp: unset !important; line-height: 1.2 !important;
}
body #ballot .nx-sub {
  display: block !important; width: 100% !important; text-align: center !important; white-space: nowrap !important;
  line-height: 1.12 !important; margin: .06em 0 0 !important; font-size: .8rem; /* ukuran pasti diisi ballot-nx.js */
}
body #ballot .nx-sub.nx-s1 { font-weight: 700 !important; letter-spacing: .06em !important; }
body #ballot .nx-sub.nx-s2 { font-weight: 600 !important; letter-spacing: .05em !important; }
body #ballot .nx-sub.nx-s3 { font-weight: 500 !important; letter-spacing: .08em !important; opacity: .92; }

/* ===================================================================
   4. LOGO: sebesar kotak judul, kiri dan kanan sama besar (ukuran pasti diisi ballot-nx.js)
   =================================================================== */
body #ballot .nx-logo {
  flex: 0 0 auto !important; display: flex !important; align-items: center !important; justify-content: center !important;
  margin: 0 !important; padding: 0 !important; background: none !important; border: 0 !important; overflow: visible !important;
}
body #ballot .nx-logo img, body #ballot .nx-logo svg, body #ballot .nx-logo canvas {
  width: 100% !important; height: 100% !important; max-width: 100% !important; max-height: 100% !important; object-fit: contain !important; display: block !important;
}

/* ===================================================================
   5. NAMA PEMILIH: pindah ke baris yang sama dengan "CALON ... Perorangan - pilih satu - Belum dipilih"
   =================================================================== */
body #ballot .nx-voter-moved { display: none !important; }
body #ballot .bl-cat-head .nx-voter-inline {
  flex: 0 0 auto !important; display: inline-flex !important; flex-wrap: nowrap !important; align-items: center !important;
  margin: 0 0 0 10px !important; padding: 3px 14px !important; white-space: nowrap !important;
}
body #ballot .bl-cat-head .nx-voter-inline .bl-voter-n { font-size: clamp(.8rem, 1.2vw, 1rem); }

/* Panel kategori lebih rapat supaya foto dapat ruang lebih banyak */
body #ballot .bl, body #ballot .bl-form, body #ballot .bl-cats { gap: 6px !important; }
body #ballot .bl-cat { padding: 5px 10px 7px !important; gap: 5px !important; }
body #ballot .bl-cat-head { padding-bottom: 3px !important; }

/* ===================================================================
   6. LOGO: animasi kilatan cahaya seperti kaca (menyapu dari kiri ke kanan, berulang)
   =================================================================== */
@keyframes nx-glint {
  0%, 38%   { background-position: 90% 0; }
  70%, 100% { background-position: 10% 0; }
}
@keyframes nx-glow {
  0%, 36%  { filter: drop-shadow(0 0 0 rgba(255, 226, 160, 0)); }
  56%      { filter: drop-shadow(0 0 9px rgba(255, 226, 160, .6)); }
  80%, 100% { filter: drop-shadow(0 0 0 rgba(255, 226, 160, 0)); }
}
body #ballot .nx-logo { position: relative !important; animation: nx-glow 4.2s ease-in-out infinite; }
body #ballot .nx-logo.nx-d2 { animation-delay: .7s; }
body #ballot .nx-logo[data-nx-src]::after {
  content: ''; position: absolute; inset: 0; pointer-events: none;
  background: linear-gradient(105deg, rgba(255,255,255,0) 42%, rgba(255,255,255,.95) 50%, rgba(255,255,255,0) 58%);
  background-size: 300% 100%; background-repeat: no-repeat; background-position: 90% 0;
  -webkit-mask-image: var(--nx-src); mask-image: var(--nx-src);
  -webkit-mask-size: contain; mask-size: contain; -webkit-mask-repeat: no-repeat; mask-repeat: no-repeat;
  -webkit-mask-position: center; mask-position: center;
  animation: nx-glint 4.2s ease-in-out infinite;
}
body #ballot .nx-logo.nx-d2[data-nx-src]::after { animation-delay: .7s; }
@media (prefers-reduced-motion: reduce) {
  body #ballot .nx-logo, body #ballot .nx-logo::after { animation: none !important; }
}

/* ---------- HP ---------- */
@media (max-width: 575.98px) {
  body #ballot .bl-head { gap: 6px !important; }
  body #ballot .bl-cat-head .nx-voter-inline { margin-left: 0 !important; padding: 2px 10px !important; }
}
'@

# =====================================================================
#  JAVASCRIPT BARU: ballot-nx.js
# =====================================================================
$A_Js = @'
/* NESTA-FASE37 - merapikan header surat suara dan foto calon:
   - judul pemilihan auto-fit (ramping, memanjang ke pinggir dengan jarak huruf)
   - deskripsi dipisah per baris: Gugus Depan, sekolah, tahun (besar ke kecil)
   - logo kiri dan kanan sama besar = tinggi kotak judul, plus kilatan cahaya
   - nama pemilih dipindah ke baris judul kategori
   - warna latar atas tiap foto diambil otomatis (untuk celah saat foto digeser turun)
   Tidak memakai atribut style="" di HTML, hanya CSSOM (diizinkan CSP). */
(function () {
  'use strict';
  var head = document.querySelector('#ballot .bl-head');
  if (!head) { return; }
  var main  = head.querySelector('.bl-head-main');
  var title = head.querySelector('.bl-title');
  var voter = head.querySelector('.bl-voter');
  var desc  = head.querySelector('.bl-desc');
  if (!main || !title) { return; }

  /* UBAH DI SINI */
  var RATIO     = [0.52, 0.44, 0.38]; // ukuran Gugus Depan, sekolah, tahun dibanding judul
  var MAX_PX    = 40;                 // judul tidak lebih besar dari ini
  var MAX_VH    = 0.034;              // dan tidak lebih dari 3,4% tinggi layar
  var MIN_PX    = 10;                 // dan tidak lebih kecil dari ini
  var FILL      = 0.94;               // judul memakai 94% lebar kotak
  var MAX_TRACK = 0.07;               // jarak antarhuruf tambahan maksimum (x ukuran huruf) agar judul tetap memanjang

  function topChild(el) {
    var n = el;
    while (n && n.parentElement && n.parentElement !== head) { n = n.parentElement; }
    return (n && n.parentElement === head) ? n : null;
  }
  var mainTop  = topChild(main) || main;
  var voterTop = voter ? topChild(voter) : null;

  /* ---- 1. nama pemilih pindah ke baris judul kategori ---- */
  var catHeads = document.querySelectorAll('#ballot .bl-cat-head');
  if (voter && catHeads.length) {
    Array.prototype.forEach.call(catHeads, function (h) {
      if (h.querySelector('.nx-voter-inline')) { return; }
      var c = voter.cloneNode(true);
      c.classList.add('nx-voter-inline');
      c.removeAttribute('id');
      Array.prototype.forEach.call(c.querySelectorAll('[id]'), function (x) { x.removeAttribute('id'); });
      h.appendChild(c);
    });
    (voterTop || voter).classList.add('nx-voter-moved');
  }

  /* ---- 2. pisahkan deskripsi menjadi baris-baris ---- */
  var subs = [];
  if (desc) {
    if (desc.getAttribute('data-nx') !== '1') {
      var raw = (desc.textContent || '').replace(/\s+/g, ' ').trim();
      var lines = ((desc.innerText || desc.textContent || '').split(/\n+/)).map(function (s) { return s.replace(/\s+/g, ' ').trim(); }).filter(Boolean);
      if (lines.length < 2) {
        var iy = raw.search(/\bTAHUN\b/i);
        var is = raw.search(/\b(SMPN|SMP|SMAN|SMA|SMKN|SMK|MTSN|MTS|MAN|MA|SDN|SD|MIN|MI)\b/i);
        if (is > 0 && iy > is) { lines = [raw.slice(0, is), raw.slice(is, iy), raw.slice(iy)]; }
        else if (iy > 0)        { lines = [raw.slice(0, iy), raw.slice(iy)]; }
        else                    { lines = [raw]; }
        lines = lines.map(function (s) { return s.trim(); }).filter(Boolean);
      }
      desc.textContent = '';
      lines.forEach(function (t, i) {
        var s = document.createElement('span');
        s.className = 'nx-sub nx-s' + Math.min(i + 1, 3);
        s.textContent = t;
        desc.appendChild(s);
      });
      desc.setAttribute('data-nx', '1');
    }
    subs = Array.prototype.slice.call(desc.querySelectorAll('.nx-sub'));
  }

  /* ---- 3. logo: bungkus gambar supaya bisa diberi kilatan, lalu buat cermin bila hanya satu ---- */
  function isReplaced(el) { return el.matches('img, svg, canvas, picture, video'); }
  var logos = [];
  Array.prototype.slice.call(head.children).forEach(function (ch) {
    if (ch === mainTop || ch === voterTop) { return; }
    var isLogo = isReplaced(ch) || !!ch.querySelector('img, svg, canvas') || /logo|brand|emblem|badge/i.test(ch.className || '');
    var hasText = (ch.textContent || '').replace(/\s+/g, '').length > 0 && !ch.querySelector('img, svg, canvas');
    if (!isLogo || hasText) { return; }
    var box = ch;
    if (isReplaced(ch)) {
      box = document.createElement('span');
      head.insertBefore(box, ch);
      box.appendChild(ch);
    }
    box.classList.add('nx-logo');
    logos.push(box);
  });
  if (logos.length === 1) {
    var one = logos[0];
    var mirror = one.cloneNode(true);
    mirror.classList.add('nx-logo-mirror');
    mirror.removeAttribute('data-nx-src');
    mirror.setAttribute('aria-hidden', 'true');
    var mainIsBefore = !!(mainTop.compareDocumentPosition(one) & Node.DOCUMENT_POSITION_FOLLOWING);
    if (mainIsBefore) { head.insertBefore(mirror, mainTop); } else { mainTop.parentNode.insertBefore(mirror, mainTop.nextSibling); }
    logos.push(mirror);
  }
  // logo di sisi kanan kotak judul mulai kilatannya sedikit terlambat
  logos.forEach(function (el) {
    var after = !!(mainTop.compareDocumentPosition(el) & Node.DOCUMENT_POSITION_FOLLOWING);
    if (after) { el.classList.add('nx-d2'); }
  });
  // sumber gambar untuk topeng kilatan (kilatan hanya tampil di bentuk logo)
  function setGlint(el) {
    var src = '';
    var img = el.querySelector('img');
    var svg = el.querySelector('svg');
    if (img) { src = img.currentSrc || img.src || ''; }
    else if (svg) {
      try {
        var cl = svg.cloneNode(true);
        if (!cl.getAttribute('xmlns')) { cl.setAttribute('xmlns', 'http://www.w3.org/2000/svg'); }
        src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(cl));
      } catch (e) { src = ''; }
    }
    if (!src) { return; }
    el.style.setProperty('--nx-src', 'url("' + src.replace(/"/g, '%22') + '")');
    el.setAttribute('data-nx-src', '1');
  }
  logos.forEach(setGlint);
  Array.prototype.forEach.call(head.querySelectorAll('.nx-logo img'), function (im) {
    if (!im.complete) { im.addEventListener('load', function () { var b = im.closest('.nx-logo'); if (b) { setGlint(b); } }); }
  });

  /* ---- 4. warna latar atas tiap foto calon (untuk celah saat foto digeser turun) ---- */
  function topColor(img) {
    try {
      var w = img.naturalWidth, h = img.naturalHeight;
      if (!w || !h) { return null; }
      var c = document.createElement('canvas'); c.width = 24; c.height = 4;
      var x = c.getContext('2d');
      x.drawImage(img, 0, 0, w, Math.max(2, Math.round(h * 0.02)), 0, 0, 24, 4);
      var d = x.getImageData(0, 0, 24, 4).data, r = 0, g = 0, b = 0, n = d.length / 4;
      for (var i = 0; i < d.length; i += 4) { r += d[i]; g += d[i + 1]; b += d[i + 2]; }
      return 'rgb(' + Math.round(r / n) + ',' + Math.round(g / n) + ',' + Math.round(b / n) + ')';
    } catch (e) { return null; }
  }
  function tintPhoto(img) {
    var box = img.closest('.cand-ph');
    if (!box) { return; }
    var col = topColor(img);
    if (col) { box.style.setProperty('--nx-top', col); }
  }
  Array.prototype.forEach.call(document.querySelectorAll('#ballot .cand-ph img'), function (im) {
    if (im.complete && im.naturalWidth) { tintPhoto(im); }
    else { im.addEventListener('load', function () { tintPhoto(im); }); }
  });

  /* ---- 5. ukuran huruf auto-fit ---- */
  function setPx(el, px) { el.style.setProperty('font-size', px + 'px', 'important'); }
  function textWidthAt100(el) {
    setPx(el, 100);
    var r = document.createRange();
    r.selectNodeContents(el);
    return r.getBoundingClientRect().width || 1;
  }
  function availWidth() {
    var cs = window.getComputedStyle(main);
    var w = main.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
    return Math.max(40, w * FILL);
  }
  function fitText() {
    var avail = availWidth();
    var cap = Math.max(MIN_PX, Math.min(MAX_PX, window.innerHeight * MAX_VH));
    title.style.setProperty('letter-spacing', '0px', 'important');
    title.style.setProperty('padding-left', '0px', 'important');
    var w100 = textWidthAt100(title);
    var S = Math.max(MIN_PX, Math.min(cap, 100 * avail / w100));
    setPx(title, S);
    // jika huruf sudah mentok batas tinggi tetapi masih ada sisa lebar, lebarkan dengan jarak huruf
    var n = Math.max(1, (title.textContent || '').length);
    var extra = avail - w100 * S / 100;
    var ls = Math.max(0, Math.min(MAX_TRACK * S, extra / n));
    if (ls > 0.2) {
      title.style.setProperty('letter-spacing', ls + 'px', 'important');
      title.style.setProperty('padding-left', ls + 'px', 'important'); // menyeimbangkan jarak di huruf terakhir
    }
    subs.forEach(function (el, i) {
      var target = S * (RATIO[i] || RATIO[RATIO.length - 1]);
      var fit = 100 * avail / textWidthAt100(el);
      setPx(el, Math.max(8, Math.min(target, fit)));
    });
  }
  function sizeLogos() {
    var h = Math.round(mainTop.getBoundingClientRect().height);
    var cap = Math.round(window.innerWidth * (window.innerWidth < 576 ? 0.14 : 0.16));
    var s = Math.max(32, Math.min(h || 0, cap));
    logos.forEach(function (el) {
      el.style.setProperty('width', s + 'px', 'important');
      el.style.setProperty('height', s + 'px', 'important');
    });
  }
  var busy = false;
  function sync() {
    if (busy) { return; }
    busy = true;
    for (var i = 0; i < 3; i++) { fitText(); sizeLogos(); }
    busy = false;
  }

  sync();
  window.addEventListener('resize', sync);
  window.addEventListener('orientationchange', sync);
  window.addEventListener('load', sync);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(sync); }
}());
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 37 | Surat Suara Pratama (foto, header ramping, logo berkilau)' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\voting\ballot.php','app\Views\layouts\vote.php','public\assets\css\ballot-fit.css','public\assets\js\vote.js')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Pastikan Fase 17 sampai 34 sudah dijalankan.') }
    }
    # periksa apakah nama kelas yang dipakai perbaikan ini memang ada di surat suara Anda
    $ballotTxt = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'app\Views\voting\ballot.php'))
    foreach ($cls in @('bl-head-main','bl-title','cand-no','cand-photos','bl-grid')) {
        if ($ballotTxt.Contains($cls)) { Say-Ok ('ballot.php memakai kelas ' + $cls) }
        else { Say-Warn ('ballot.php TIDAK memuat kelas "' + $cls + '". Sebagian perbaikan mungkin tidak berpengaruh; kirim screenshot hasilnya ke saya.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    New-Item -ItemType Directory -Path $script:BackupDir -Force | Out-Null

    Show-Step 2 'Menulis file CSS dan JavaScript baru'
    Write-Full 'public/assets/css/ballot-nx.css' $A_Css 'kartu potret, nomor tengah atas, judul rata tengah, deskripsi, logo'
    Write-Full 'public/assets/js/ballot-nx.js'   $A_Js  'ukuran logo = kotak judul, huruf deskripsi = huruf judul'

    Show-Step 3 'Menyambungkan ke halaman memilih (layouts/vote.php)'
    $rel  = 'app/Views/layouts/vote.php'
    $full = Join-Path $ProjectRoot ($rel -replace '/', '\')
    $raw  = [System.IO.File]::ReadAllText($full)
    $text = $raw -replace "`r`n", "`n"
    $cssTag = '<link rel="stylesheet" href="<?= e(url(''/assets/css/ballot-nx.css'')) ?>?v=37">'
    $jsTag  = '<script src="<?= e(url(''/assets/js/ballot-nx.js'')) ?>?v=37"></script>'
    $changed = $false
    $bumped = $text -replace "ballot-nx\.(css|js)'\)\) \?>\?v=\d+", 'ballot-nx.$1'')) ?>?v=37'
    if ($bumped -ne $text) {
        $text = $bumped; $changed = $true
        Write-Host '  [~] layouts/vote.php: nomor versi ballot-nx menjadi ?v=37' -ForegroundColor Yellow
    }
    if ($text.Contains('ballot-nx.css')) {
        Write-Host '  [=] layouts/vote.php (ballot-nx.css sudah terpasang)' -ForegroundColor DarkGray
    } elseif ($text.Contains('</head>')) {
        $i = $text.IndexOf('</head>')
        $text = $text.Substring(0, $i) + $cssTag + "`n" + $text.Substring($i)
        $changed = $true
        Write-Host '  [~] layouts/vote.php: baris ballot-nx.css ditambah tepat di atas </head>' -ForegroundColor Yellow
    } else { Say-Warn 'layouts/vote.php tidak punya </head>. Kirim file ini ke saya.' }
    if ($text.Contains('ballot-nx.js')) {
        Write-Host '  [=] layouts/vote.php (ballot-nx.js sudah terpasang)' -ForegroundColor DarkGray
    } else {
        $m = [regex]::Match($text, '<script[^\r\n]*vote\.js[^\r\n]*?</script>')
        if ($m.Success) {
            $text = $text.Substring(0, $m.Index + $m.Length) + "`n" + $jsTag + $text.Substring($m.Index + $m.Length)
            $changed = $true
            Write-Host '  [~] layouts/vote.php: baris ballot-nx.js ditambah tepat di bawah vote.js' -ForegroundColor Yellow
        } elseif ($text.Contains('</body>')) {
            $i = $text.IndexOf('</body>')
            $text = $text.Substring(0, $i) + $jsTag + "`n" + $text.Substring($i)
            $changed = $true
            Write-Host '  [~] layouts/vote.php: baris ballot-nx.js ditambah di atas </body>' -ForegroundColor Yellow
        } else { Say-Warn 'layouts/vote.php: tempat memasang ballot-nx.js tidak ditemukan. Kirim file ini ke saya.' }
    }
    if ($changed) {
        Backup-ProjectFile $full $rel
        [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
        [void]$script:Written.Add($full)
    }
    if (Test-Path $script:BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $script:BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa hasil'
    if ($php) {
        $o = & $php -l $full 2>&1
        if ($LASTEXITCODE -eq 0) { Say-Ok 'layouts/vote.php sintaks PHP baik' } else { Say-Warn ('Sintaks layouts/vote.php bermasalah: ' + ($o -join ' ')) }
    }
    $node = Find-Tool 'node' @()
    if ($node) {
        & $node --check (Join-Path $ProjectRoot 'public\assets\js\ballot-nx.js') 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Say-Ok 'ballot-nx.js bebas kesalahan sintaks' } else { Say-Warn 'ballot-nx.js bermasalah sintaks.' }
    }
    foreach ($c in @(
        @('app/Views/layouts/vote.php', 'ballot-nx.css', 'halaman memilih memuat ballot-nx.css'),
        @('app/Views/layouts/vote.php', 'ballot-nx.js',  'halaman memilih memuat ballot-nx.js')
    )) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/ballot-nx.css','/assets/js/ballot-nx.js')) {
            $code = Get-HttpStatus ($baseUrl + $a)
            if ($code -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $code) }
        }
    }
    $rs = New-RestoreScript
    Say-Ok ('Skrip pemulihan: ' + $rs)
    Write-Host ''
    Write-Host '  FASE 37 SELESAI. Tekan Ctrl+F5 di browser (HP: tutup tab lalu buka lagi).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
