<#
.SYNOPSIS
    NESTA E-VOTING - Fase 28: HAND SCAN menjadi FINGER SCAN (sidik jari), layar scan muat satu layar
    (tidak menabrak tulisan copyright), dan layar penuh dipulihkan di halaman perhitungan.

.DESCRIPTION
    1. Tulisan "HAND SCAN" menjadi "FINGER SCAN". Gambar tangan diganti sidik jari. Kalimat petunjuk
       ("tangan" -> "jari") ikut diganti.
    2. Layar scan dibuat muat satu layar: ukuran lingkaran mengikuti tinggi layar dan ada ruang di bawah,
       sehingga kalimat "Tempelkan dan TAHAN jari..." tidak lagi bertumpuk dengan tulisan copyright.
    3. Layar penuh: browser SELALU keluar dari layar penuh ketika halaman berpindah (dari layar scan ke
       layar perhitungan). Itu aturan browser, tidak bisa dimatikan oleh website. Solusinya: layar scan
       mencatat "tadi layar penuh", lalu halaman perhitungan otomatis masuk layar penuh lagi pada klik
       pertama (tombol "Mulai Perhitungan" sudah termasuk klik pertama itu).

    TIDAK ADA perubahan database, rute, maupun PHP controller.
    File lama dicadangkan ke storage\cache\backup-fase28-...
    Aman dijalankan berulang kali. Syarat: Fase 22 - 27 sudah dijalankan.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-8])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase28-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Warnings = New-Object System.Collections.ArrayList

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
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
        if (($old -replace "`r`n", "`n") -eq $c) { Write-Host "  [=] $Rel (sudah sama)" -ForegroundColor DarkGray; return }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [~] $Rel (DIGANTI) - $Note" -ForegroundColor Yellow
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
    }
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
        Write-Host "  [=] $Rel (tambalan sudah terpasang: $Note)" -ForegroundColor DarkGray; return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
}
function Test-Contains { param([string]$Rel,[string]$Needle)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { return $false }
    return ([System.IO.File]::ReadAllText($full)).Contains($Needle)
}

# =====================================================================
#  CSS BARU: scanfinger.css
# =====================================================================
$A_FingerCss = @'
/* NESTA-FASE28 - FINGER SCAN.
   (1) Layar scan dibuat muat satu layar supaya tulisan di bawah tidak menabrak copyright.
   (2) Animasi sidik jari. Dimuat SETELAH scanquiet.css. */

/* ---- 1. Muat satu layar: ukuran lingkaran mengikuti TINGGI layar ----
   Angka 460px = tinggi semua elemen lain (judul, persen, bar, kalimat petunjuk, ruang copyright).
   Lingkaran jadi lebih kecil pada layar yang pendek. Ingin lingkaran lebih besar? Kecilkan 460px. */
.stage .stage-main { padding-bottom: 56px; }
.stage .stage-election { margin-bottom: clamp(8px, 2vh, 26px); }
.stage .panel[data-panel="scan"] { gap: clamp(6px, 1.5vh, 16px); }
.stage .stage-state.scanning { font-size: clamp(1.5rem, 5.2vh, 3.2rem); }
.stage .hx-wrap { width: min(80vw, max(150px, calc(100vh - 460px)), 380px); }
@supports (height: 100dvh) {
  .stage .hx-wrap { width: min(80vw, max(150px, calc(100dvh - 460px)), 380px); }
}
.stage .hx-pct { font-size: clamp(2.2rem, 7vh, 4.6rem); }

/* ---- 2. Sidik jari: garis-garis bergerak pelan, lebih cepat saat ditahan ---- */
.hx-fp path { animation: fpflow 7s linear infinite; }
.hx-fp path:nth-child(1) { animation-delay: 0s; }
.hx-fp path:nth-child(2) { animation-delay: -1.1s; }
.hx-fp path:nth-child(3) { animation-delay: -2.3s; }
.hx-fp path:nth-child(4) { animation-delay: -3.2s; }
.hx-fp path:nth-child(5) { animation-delay: -4.4s; }
.hx-fp path:nth-child(6) { animation-delay: -5.1s; }
.hx-fp path:nth-child(7) { animation-delay: -6.2s; }
.hx-fp path:nth-child(even) { animation-direction: reverse; }
.hx-wrap:not(.holding) .hx-fp path { animation-play-state: paused; }
.hx-wrap.holding .hx-fp path { animation-duration: 2.6s; }
@keyframes fpflow { from { stroke-dashoffset: 0; } to { stroke-dashoffset: -100; } }
@media (prefers-reduced-motion: reduce) { .hx-fp path { animation: none !important; } }
'@

# =====================================================================
#  Tambalan: app/Views/ceremony/stage.php
# =====================================================================
$P_TitleOld = '<div class="stage-state scanning">HAND SCAN</div>'
$P_TitleNew = '<div class="stage-state scanning">FINGER SCAN</div>'

$P_HandRegex = '(?s)<defs>\s*<linearGradient id="hxHandG".*?</g>\s*</defs>\s*<g class="hx-handg" filter="url\(#hxGlow\)">.*?</g>'
$P_HandNew = @'
<defs>
            <linearGradient id="hxHandG" gradientUnits="userSpaceOnUse" x1="0" y1="100" x2="0" y2="320">
              <stop offset="0" stop-color="#bae6fd"/>
              <stop offset="1" stop-color="#0ea5e9"/>
            </linearGradient>
          </defs>
          <g class="hx-handg hx-fp" filter="url(#hxGlow)" fill="none" stroke="url(#hxHandG)" stroke-width="5" stroke-linecap="round">
            <path pathLength="100" stroke-dasharray="78 22" d="M212 205 A12 15 0 1 1 188 205 A12 15 0 1 1 212 205"/>
            <path pathLength="100" stroke-dasharray="84 16" d="M225 205 A25 31 0 1 1 175 205 A25 31 0 1 1 225 205"/>
            <path pathLength="100" stroke-dasharray="72 28" d="M238 205 A38 47 0 1 1 162 205 A38 47 0 1 1 238 205"/>
            <path pathLength="100" stroke-dasharray="88 12" d="M251 205 A51 64 0 1 1 149 205 A51 64 0 1 1 251 205"/>
            <path pathLength="100" stroke-dasharray="70 30" d="M264 205 A64 80 0 1 1 136 205 A64 80 0 1 1 264 205"/>
            <path pathLength="100" stroke-dasharray="82 18" d="M277 205 A77 96 0 1 1 123 205 A77 96 0 1 1 277 205"/>
            <path pathLength="100" stroke-dasharray="76 24" d="M290 205 A90 112 0 1 1 110 205 A90 112 0 1 1 290 205"/>
          </g>
'@
$P_HandNew = $P_HandNew.TrimEnd("`r","`n")

$P_DotsRegex = '(?s)<g>\s*<circle class="hx-dot".*?</g>'
$P_DotsNew = @'
<g>
            <circle class="hx-dot" cx="200" cy="84" r="5"/>
            <circle class="hx-dot" cx="112" cy="132" r="5"/>
            <circle class="hx-dot" cx="288" cy="132" r="5"/>
            <circle class="hx-dot" cx="104" cy="250" r="5"/>
            <circle class="hx-dot" cx="296" cy="250" r="5"/>
            <circle class="hx-dot" cx="200" cy="326" r="5"/>
          </g>
'@
$P_DotsNew = $P_DotsNew.TrimEnd("`r","`n")

$P_HintOld = 'Memulai pemindaian tangan...'
$P_HintNew = 'Tempelkan dan TAHAN jari di mana saja pada layar'

$P_QuietLinkOld = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanquiet.css')) ?>?v=27">
'@
$P_QuietLinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/scanquiet.css')) ?>?v=27">
      <link rel="stylesheet" href="<?= e(url('/assets/css/scanfinger.css')) ?>?v=28">
'@
$P_QuietLinkOld = $P_QuietLinkOld.TrimEnd("`r","`n")
$P_QuietLinkNew = $P_QuietLinkNew.TrimEnd("`r","`n")

# =====================================================================
#  Tambalan: public/assets/js/ceremony.js
# =====================================================================
$P_Txt1Old = 'Membaca telapak tangan...'
$P_Txt1New = 'Membaca sidik jari...'
$P_Txt2Old = 'Memindai pola telapak tangan...'
$P_Txt2New = 'Memindai pola sidik jari...'
$P_Txt3Old = 'Tempelkan dan TAHAN tangan di mana saja pada layar'
$P_Txt3New = 'Tempelkan dan TAHAN jari di mana saja pada layar'

$P_FsOld = '// ---- Layar penuh ----'
$P_FsNew = @'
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
'@
$P_FsNew = $P_FsNew.TrimEnd("`r","`n")

$P_NavOld = 'setTimeout(function () { window.location.href = res.data.url; }, 2400);'
$P_NavNew = @'
setTimeout(function () {
          try { if (document.fullscreenElement) { sessionStorage.setItem(fsKey, '1'); } } catch (e) { /* abaikan */ }   // NESTA-FASE28
          window.location.href = res.data.url;
        }, 2400);
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# =====================================================================
#  Tambalan: public/assets/js/reveal.js
# =====================================================================
$P_RvFsOld = "var fs = byId('rv-full');"
$P_RvFsNew = @'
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
'@
$P_RvFsNew = $P_RvFsNew.TrimEnd("`r","`n")

# =====================================================================
#  Nomor versi (menghindari cache lama)
# =====================================================================
$P_StageVerRegex = 'ceremony\.js''\)\) \?>(\?v=\d+)?'
$P_StageVerNew   = 'ceremony.js'')) ?>?v=28'
$P_RvVerRegex    = 'reveal\.js''\)\) \?>\?v=\d+'
$P_RvVerNew      = 'reveal.js'')) ?>?v=28'

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 28 | FINGER SCAN, tidak menabrak copyright, layar penuh bertahan' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan hasil Fase 22 - 27'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\ceremony\stage.php','app\Views\layouts\stage.php','app\Views\results\reveal.php','public\assets\js\ceremony.js','public\assets\js\reveal.js','public\assets\css\scanfix.css','public\assets\css\scanquiet.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 22 sampai 27.') }
    }

    Show-Step 2 'Menulis file CSS baru'
    Write-Full 'public/assets/css/scanfinger.css' $A_FingerCss 'layar scan muat satu layar + animasi sidik jari'

    Show-Step 3 'Menambal tampilan dan JavaScript'
    # stage.php (layar scan)
    Patch-File 'app/Views/ceremony/stage.php' $P_TitleOld $P_TitleNew 'HAND SCAN menjadi FINGER SCAN' -Guard 'FINGER SCAN'
    Patch-File 'app/Views/ceremony/stage.php' $P_HandRegex $P_HandNew 'gambar tangan diganti sidik jari' -Regex -Guard 'hx-fp'
    Patch-File 'app/Views/ceremony/stage.php' $P_DotsRegex $P_DotsNew 'titik cahaya dipindah ke sekeliling sidik jari' -Regex -Guard 'cx="112" cy="132"'
    Patch-File 'app/Views/ceremony/stage.php' $P_HintOld $P_HintNew 'kalimat awal: tangan menjadi jari' -Guard 'Tempelkan dan TAHAN jari'
    Patch-File 'app/Views/ceremony/stage.php' $P_QuietLinkOld $P_QuietLinkNew 'memuat scanfinger.css' -Guard 'scanfinger.css'
    # layouts/stage.php (nomor versi)
    Patch-File 'app/Views/layouts/stage.php' $P_StageVerRegex $P_StageVerNew 'ceremony.js versi 28' -Regex -Guard "ceremony.js')) ?>?v=28"
    # ceremony.js (layar scan)
    Patch-File 'public/assets/js/ceremony.js' $P_Txt1Old $P_Txt1New 'pesan scan: telapak tangan menjadi sidik jari' -Guard 'Membaca sidik jari'
    Patch-File 'public/assets/js/ceremony.js' $P_Txt2Old $P_Txt2New 'pesan scan: pola telapak tangan menjadi pola sidik jari' -Guard 'Memindai pola sidik jari'
    Patch-File 'public/assets/js/ceremony.js' $P_Txt3Old $P_Txt3New 'kalimat petunjuk: tangan menjadi jari' -Guard 'Tempelkan dan TAHAN jari'
    Patch-File 'public/assets/js/ceremony.js' $P_FsOld $P_FsNew 'mencatat status layar penuh' -Guard 'NESTA-FASE28: ingat layar penuh'
    Patch-File 'public/assets/js/ceremony.js' $P_NavOld $P_NavNew 'mencatat layar penuh tepat sebelum pindah halaman' -Guard "/* abaikan */ }   // NESTA-FASE28"
    # reveal.php dan reveal.js (layar perhitungan)
    Patch-File 'app/Views/results/reveal.php' $P_RvVerRegex $P_RvVerNew 'reveal.js versi 28' -Regex -Guard "reveal.js')) ?>?v=28"
    Patch-File 'public/assets/js/reveal.js'   $P_RvFsOld $P_RvFsNew 'masuk layar penuh lagi pada klik pertama' -Guard 'NESTA-FASE28: layar penuh dipertahankan'
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 4 'Memeriksa hasil'
    $checks = @(
        @('app/Views/ceremony/stage.php', 'FINGER SCAN',                          'judul FINGER SCAN terpasang'),
        @('app/Views/ceremony/stage.php', 'hx-fp',                                'gambar sidik jari terpasang'),
        @('app/Views/ceremony/stage.php', 'scanfinger.css',                       'stage.php memuat scanfinger.css'),
        @('public/assets/js/ceremony.js', 'Tempelkan dan TAHAN jari',             'kalimat petunjuk memakai kata jari'),
        @('public/assets/js/ceremony.js', 'NESTA-FASE28: ingat layar penuh',      'layar scan mencatat layar penuh'),
        @('public/assets/js/reveal.js',   'NESTA-FASE28: layar penuh dipertahankan', 'layar perhitungan masuk layar penuh lagi')
    )
    foreach ($c in $checks) {
        if (Test-Contains $c[0] $c[1]) { Say-Ok $c[2] } else { Say-Warn ($c[2] + ' : BELUM terpasang (lihat pesan [!] di atas).') }
    }
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        foreach ($a in @('/assets/css/scanfinger.css','/assets/js/ceremony.js','/assets/js/reveal.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    Write-Host ''
    Write-Host '  FASE 28 SELESAI. Tekan Ctrl+F5 di browser.' -ForegroundColor Green
    Write-Host '  Uji: Pembukaan Hasil > Ulangi > klik Layar penuh > PIN > TAHAN > tunggu sampai tombol Mulai Perhitungan > klik tombolnya.' -ForegroundColor Green
    Write-Host '  Ukuran lingkaran scan : public\assets\css\scanfinger.css, angka 460px pada ".stage .hx-wrap".' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
