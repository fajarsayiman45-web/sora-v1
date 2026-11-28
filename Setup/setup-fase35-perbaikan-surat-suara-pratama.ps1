<#
.SYNOPSIS
    NESTA E-VOTING - Fase 35: Perbaikan tampilan Surat Suara Pratama
    (kartu calon potret + foto penuh, nomor urut di tengah atas, judul rata tengah,
     deskripsi sama besar dengan judul, logo besar dan simetris).

.DESCRIPTION
    FILE BARU (tidak menimpa file lama):
      1. public/assets/css/ballot-nx.css   : semua aturan tampilan baru
      2. public/assets/js/ballot-nx.js     : mengukur logo (sebesar kotak judul) dan menyamakan huruf deskripsi

    FILE LAMA YANG DITAMBAL (hanya MENAMBAH 2 baris, dan dicadangkan dulu):
      3. app/Views/layouts/vote.php        : memuat ballot-nx.css (di <head>) dan ballot-nx.js (di bawah vote.js)

    TIDAK ADA perubahan database. Dibuatkan RESTORE-FASE35.ps1 untuk membatalkan.
    Aman dijalankan berulang kali. Syarat: Fase 34 (atau yang terbaru) sudah dijalankan.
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
$script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase35-' + $Stamp)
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
# Menulis file BARU (atau memperbarui file milik Fase 35 sendiri)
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
    [void]$L.Add('# Dibuat otomatis oleh setup-fase35 - mengembalikan file ke kondisi SEBELUM Fase 35')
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
    $p = Join-Path $script:BackupDir 'RESTORE-FASE35.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

# =====================================================================
#  CSS BARU: ballot-nx.css
# =====================================================================
$A_Css = @'
/* NESTA-FASE35 - perbaikan tampilan Surat Suara Pratama.
   Semua aturan diawali "body #ballot" supaya lebih kuat daripada CSS lama, dan tanpa style="" di HTML (CSP).
   Cara mengubah ukuran/posisi: cari bagian bertanda "UBAH DI SINI". */
@import url('https://cdn.jsdelivr.net/npm/@fontsource/cinzel@5/700.css');

/* ===================================================================
   1. KARTU CALON: semua POTRET + foto mengisi penuh (autofit)
   =================================================================== */
/* Area kartu: kartu berjajar di tengah, tingginya mengikuti ruang yang tersedia */
body #ballot .bl-grid {
  display: flex !important; flex-wrap: nowrap !important; justify-content: center !important; align-items: center !important;
  gap: clamp(6px, 1vw, 16px) !important; padding: 0 !important;
}
/* UBAH DI SINI: aspect-ratio 3 / 4 = potret biasa. Lebih ramping: 2 / 3. Lebih lebar: 4 / 5. */
body #ballot .cand:not(:has(.cand-photos.pair)) {
  height: 100% !important; width: auto !important; aspect-ratio: 3 / 4 !important;
  flex: 0 1 auto !important; min-width: 0 !important; max-width: 100% !important; margin: 0 !important;
}
/* Foto: penuh, boleh terpotong sedikit di pinggir (seperti foto resmi) */
body #ballot .cand-card { position: absolute !important; inset: 0 !important; }
body #ballot .cand-photos:not(.pair) { position: absolute !important; inset: 0 !important; display: block !important; }
body #ballot .cand-photos:not(.pair) .cand-ph { position: absolute !important; inset: 0 !important; width: 100% !important; height: 100% !important; }
body #ballot .cand-photos:not(.pair) .cand-ph img {
  position: absolute !important; inset: 0 !important; width: 100% !important; height: 100% !important;
  object-fit: cover !important; object-position: center 22% !important; /* UBAH DI SINI: 22% = kepala agak ke atas */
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
   3. JUDUL SURAT SUARA: semuanya rata tengah
   =================================================================== */
body #ballot .bl-head {
  justify-content: center !important; align-items: center !important; gap: clamp(8px, 1.4vw, 22px) !important;
}
body #ballot .bl-head-main {
  flex: 1 1 0 !important; min-width: 0 !important; text-align: center !important;
  display: flex !important; flex-direction: column !important; align-items: center !important; justify-content: center !important;
}
body #ballot .bl-kicker,
body #ballot .bl-title,
body #ballot .bl-desc { width: 100% !important; max-width: none !important; text-align: center !important; margin-left: auto !important; margin-right: auto !important; }
body #ballot .bl-title { white-space: normal !important; text-overflow: clip !important; text-wrap: balance; }

/* Deskripsi: tinggi huruf SAMA dengan nama pemilihan (angkanya diisi ballot-nx.js lewat --nx-title-fs) */
body #ballot .bl-desc {
  font-size: var(--nx-title-fs, clamp(1.05rem, 2.4vw, 1.8rem)) !important; line-height: 1.2 !important;
  display: block !important; overflow: visible !important; -webkit-line-clamp: unset !important; line-clamp: unset !important;
  margin-top: 4px !important; text-wrap: balance;
}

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
body #ballot .bl-voter { flex: 0 0 auto !important; }

/* ---------- HP ---------- */
@media (max-width: 575.98px) {
  body #ballot .bl-head { gap: 6px !important; }
}
'@

# =====================================================================
#  JAVASCRIPT BARU: ballot-nx.js
# =====================================================================
$A_Js = @'
/* NESTA-FASE35 - merapikan header surat suara:
   - logo kiri dan kanan dibuat sama besar = tinggi kotak judul
   - huruf deskripsi disamakan dengan huruf nama pemilihan
   Tidak memakai atribut style="" di HTML, hanya CSSOM (diizinkan CSP). */
(function () {
  'use strict';
  var head = document.querySelector('#ballot .bl-head');
  if (!head) { return; }
  var main  = head.querySelector('.bl-head-main');
  var title = head.querySelector('.bl-title');
  var voter = head.querySelector('.bl-voter');
  if (!main || !title) { return; }

  // anak langsung header yang membungkus elemen tertentu
  function topChild(el) {
    var n = el;
    while (n && n.parentElement && n.parentElement !== head) { n = n.parentElement; }
    return (n && n.parentElement === head) ? n : null;
  }
  var mainTop  = topChild(main) || main;
  var voterTop = voter ? topChild(voter) : null;

  // ---- 1. cari logo (gambar/ikon di header yang bukan kotak judul dan bukan kotak pemilih) ----
  var logos = [];
  Array.prototype.forEach.call(head.children, function (ch) {
    if (ch === mainTop || ch === voterTop) { return; }
    var isLogo = ch.matches('img, svg, canvas, picture') ||
                 !!ch.querySelector('img, svg, canvas') ||
                 /logo|brand|emblem|badge/i.test(ch.className || '');
    var hasText = (ch.textContent || '').replace(/\s+/g, '').length > 0 && !ch.querySelector('img, svg, canvas');
    if (isLogo && !hasText) { ch.classList.add('nx-logo'); logos.push(ch); }
  });

  // ---- 2. kalau hanya ada SATU logo, buat cermin di sisi lain supaya simetris ----
  if (logos.length === 1) {
    var one = logos[0];
    var mirror = one.cloneNode(true);
    mirror.classList.add('nx-logo-mirror');
    mirror.setAttribute('aria-hidden', 'true');
    var mainIsBefore = !!(mainTop.compareDocumentPosition(one) & Node.DOCUMENT_POSITION_FOLLOWING);
    if (mainIsBefore) { head.insertBefore(mirror, mainTop); } else { mainTop.parentNode.insertBefore(mirror, mainTop.nextSibling); }
    logos.push(mirror);
  }

  // ---- 3. ukuran ----
  function sync() {
    // a. huruf deskripsi = huruf nama pemilihan
    var fs = window.getComputedStyle(title).fontSize;
    if (fs) { head.style.setProperty('--nx-title-fs', fs); }
    // b. logo = tinggi kotak judul (dibatasi supaya tidak menelan layar HP)
    var h = Math.round(mainTop.getBoundingClientRect().height);
    var cap = Math.round(window.innerWidth * (window.innerWidth < 576 ? 0.14 : 0.16));
    var s = Math.max(32, Math.min(h || 0, cap));
    logos.forEach(function (el) {
      el.style.setProperty('width', s + 'px', 'important');
      el.style.setProperty('height', s + 'px', 'important');
    });
  }

  sync();
  window.addEventListener('resize', sync);
  window.addEventListener('orientationchange', sync);
  window.addEventListener('load', sync);
  if (document.fonts && document.fonts.ready) { document.fonts.ready.then(sync); }
  if (typeof ResizeObserver === 'function') {
    var ro = new ResizeObserver(sync);
    ro.observe(main);
    ro.observe(title);
  }
}());
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 35 | Perbaikan Surat Suara Pratama' -ForegroundColor Cyan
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
    $cssTag = '<link rel="stylesheet" href="<?= e(url(''/assets/css/ballot-nx.css'')) ?>?v=35">'
    $jsTag  = '<script src="<?= e(url(''/assets/js/ballot-nx.js'')) ?>?v=35"></script>'
    $changed = $false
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
    Write-Host '  FASE 35 SELESAI. Tekan Ctrl+F5 di browser (HP: tutup tab lalu buka lagi).' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
