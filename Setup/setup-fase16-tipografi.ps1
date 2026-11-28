<#
.SYNOPSIS
    NESTA E-VOTING - Fase 16: Perbaikan Tulisan Judul / Peran dan Gaya Huruf Modern

.DESCRIPTION
    - Memperbaiki tulisan "NESTA E-VOTING" yang tampak berbayang gelap (bayangan Fase 15 ikut tampil di balik huruf
      bergradasi). Judul dibuat tegas, terang, huruf kapital berjarak, dengan cahaya lembut.
    - Nama sekolah diberi garis hias; tagline lebih jelas.
    - Label peran (Super Admin, Admin / Panitia, Kepala Sekolah) menjadi lencana gradasi yang rapi.
    - Tab login, judul halaman, menu atas, kartu angka, dan tabel dirapikan.
    - Memakai huruf Poppins dari jsDelivr (butuh internet; jika offline otomatis memakai huruf bawaan sistem).

    Hanya 1 file CSS baru dan 1 baris tambalan. TIDAK ADA perubahan database, rute, atau PHP lain.
    Aman dijalankan berulang kali.
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 16' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-6])'
$script:Written  = New-Object System.Collections.ArrayList
$script:Changes  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList
$script:BackupDir = $null

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/5 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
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
function Invoke-Native { param([string]$Exe,[string[]]$Arguments)
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $out = & $Exe @Arguments 2>&1 | ForEach-Object { "$_" }
        return [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n") }
    }
    finally { $ErrorActionPreference = $old }
}
function Get-HttpStatus { param([string]$Url)
    try {
        $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop
        return [int]$r.StatusCode
    }
    catch { try { return [int]$_.Exception.Response.StatusCode } catch { return 0 } }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase16-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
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
        if (-not (($old -match $MARK_RE) -or $Force)) {
            Write-Host ('  [=] {0}  (sudah Anda ubah sendiri, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak diganti. Gunakan -Force jika ingin diganti.")
            return
        }
        if (($old -replace "`r`n", "`n") -eq $c) {
            Write-Host ('  [=] {0}  (sudah sama)' -f $Rel) -ForegroundColor DarkGray
            [void]$script:Written.Add($full); return
        }
        Backup-ProjectFile $full $Rel
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host ('  [~] {0}  (DIGANTI)' -f $Rel) -ForegroundColor Yellow
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIGANTI'; Rel = $Rel; Note = $Note })
    }
    else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host ('  [+] {0}  (baru)' -f $Rel) -ForegroundColor Green
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'BARU'; Rel = $Rel; Note = $Note })
    }
    [void]$script:Written.Add($full)
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch $MARK_RE) -and -not $Force) {
        Say-Warn ($Rel + ' sudah Anda ubah sendiri, tidak ditambal. Gunakan -Force untuk memaksa.'); return
    }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if ($text.Contains($newN)) {
        Write-Host ('  [=] {0}  (tambalan sudah terpasang)' -f $Rel) -ForegroundColor DarkGray
        [void]$script:Written.Add($full); return
    }
    $idx = $text.IndexOf($oldN)
    if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) {
        Say-Warn ($Rel + ': bagian yang akan diganti tidak ditemukan tepat 1 kali (pastikan Fase 15 sudah dijalankan). Dilewati, kirim pesan ini ke saya.'); return
    }
    $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('  [~] {0}  (DITAMBAL)' -f $Rel) -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
}

# =====================================================================
$A_PolishCss = @'
/* NESTA-FASE16 - tipografi dan judul. Dimuat setelah readable.css. Tanpa style="" di HTML karena diblokir CSP.
   Huruf Poppins dari jsDelivr; jika offline otomatis memakai huruf bawaan sistem. */
@import url('https://cdn.jsdelivr.net/npm/@fontsource/poppins@5/400.css');
@import url('https://cdn.jsdelivr.net/npm/@fontsource/poppins@5/600.css');
@import url('https://cdn.jsdelivr.net/npm/@fontsource/poppins@5/700.css');
@import url('https://cdn.jsdelivr.net/npm/@fontsource/poppins@5/800.css');

:root { --nesta-font: 'Poppins', system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif; }
body { font-family: var(--nesta-font); }
.btn, .form-control, .form-select, .form-label, .badge, .table { font-family: inherit; }

/* ---- Perbaikan: huruf bergradasi tidak boleh punya bayangan (bayangan tampil di balik huruf transparan) ---- */
.brand-title, .grad, .bd-timer-time, .count-num, .error-code, .stat-value { text-shadow: none; }

/* ---- Judul besar NESTA E-VOTING (login) ---- */
.brand-title {
  margin: 4px 0 0; font-size: clamp(1.45rem, 5.4vw, 1.9rem); font-weight: 800; line-height: 1.15;
  letter-spacing: .1em; text-transform: uppercase;
  background-image: linear-gradient(90deg, #ffffff 0%, #7dd3fc 45%, #c4b5fd 75%, #ffffff 100%);
  background-size: 200% auto; -webkit-background-clip: text; background-clip: text;
  color: transparent; -webkit-text-fill-color: transparent;
  filter: drop-shadow(0 2px 12px rgba(56, 189, 248, .45));
}
.brand-school {
  display: block; margin: 12px 0 0; font-size: .92rem; font-weight: 700; letter-spacing: .16em;
  text-transform: uppercase; color: #ffffff;
}
.brand-school::after {
  content: ''; display: block; width: 64px; height: 3px; margin: 10px auto 0; border-radius: 99px;
  background: linear-gradient(90deg, #38bdf8, #a78bfa);
}
.brand-sub { margin: 10px 0 0; font-size: .98rem; font-weight: 500; color: #bae6fd; }
.brand-sub-s {
  display: inline-block; margin-top: 8px; padding: 3px 12px; border-radius: 99px; font-size: .7rem; font-weight: 700;
  letter-spacing: .16em; text-transform: uppercase; color: #e0f2fe; background: rgba(56, 189, 248, .18);
  border: 1px solid rgba(125, 211, 252, .5); opacity: 1;
}

/* ---- Tab login Pemilih / Admin ---- */
.role-tabs { background: rgba(8, 13, 30, .88); border: 1px solid rgba(255, 255, 255, .14); }
.role-tab { font-size: .95rem; font-weight: 700; color: #dbe4f5; }

/* ---- Label peran (Super Admin, Admin / Panitia, Kepala Sekolah) ---- */
.badge-role {
  padding: .4em .85em; border-radius: 99px; font-size: .7rem; font-weight: 700; letter-spacing: .06em; color: #e0f2fe;
  background: linear-gradient(135deg, rgba(37, 99, 235, .6), rgba(124, 58, 237, .6));
  border: 1px solid rgba(125, 211, 252, .55);
}
.user-name { font-weight: 600; }

/* ---- Menu atas ---- */
.navbar-brand { font-weight: 800; letter-spacing: .1em; color: #ffffff; }

/* ---- Judul halaman ---- */
main h2.h3, .dash-title { font-weight: 800; letter-spacing: -.01em; }
main h3.h5, main h3.h4 { font-weight: 700; }
.dash-title .grad { background-image: linear-gradient(90deg, #ffffff, #7dd3fc, #c4b5fd); filter: drop-shadow(0 2px 10px rgba(56, 189, 248, .35)); }
.bd-kicker, .res-kicker, .ballot-kicker, .stage-kicker { font-weight: 600; }

/* ---- Kartu angka, tabel, footer ---- */
.stat-value { font-weight: 800; }
.stat-label, .tile-title { font-weight: 700; }
.table-nesta thead th { font-weight: 700; letter-spacing: .06em; }
.app-foot { font-weight: 500; letter-spacing: .03em; }
'@

$P_HeadOld = @'
$h .= '<link href="' . e(url('/assets/css/readable.css')) . '?v=15" rel="stylesheet">' . "\n";
'@
$P_HeadOld = $P_HeadOld.TrimEnd("`r","`n")
$P_HeadNew = @'
$h .= '<link href="' . e(url('/assets/css/readable.css')) . '?v=15" rel="stylesheet">' . "\n";
        $h .= '<link href="' . e(url('/assets/css/polish.css')) . '?v=16" rel="stylesheet">' . "\n";
'@
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 16  |  Tulisan Judul, Peran, dan Gaya Huruf' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 66)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project dan Fase 15'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Services\BrandService.php','public\assets\css\readable.css','public\assets\css\brand.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Jalankan dulu setup-fase15-keterbacaan.ps1.'); throw ('File hilang: ' + $need) }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file CSS'
    Write-Full 'public/assets/css/polish.css' $A_PolishCss 'Gaya judul NESTA E-VOTING, nama sekolah, lencana peran, tab login, huruf Poppins'

    Show-Step 3 'Menambal BrandService.php'
    Patch-File 'app/Services/BrandService.php' $P_HeadOld $P_HeadNew 'Method head(): memuat polish.css setelah readable.css'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    Show-Step 4 'Memeriksa sintaks PHP dan uji lewat Apache'
    if ($php) {
        $r = Invoke-Native $php @('-l', (Join-Path $ProjectRoot 'app\Services\BrandService.php'))
        if ($r.Code -eq 0) { Say-Ok 'BrandService.php bebas kesalahan sintaks' } else { Say-Fail 'BrandService.php ada kesalahan sintaks'; Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
    } else { Say-Warn 'PHP tidak ditemukan, pemeriksaan sintaks dilewati.' }
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        $c = Get-HttpStatus ($baseUrl + '/assets/css/polish.css')
        if ($c -eq 200) { Say-Ok '/assets/css/polish.css dapat dimuat' } else { Say-Warn ('/assets/css/polish.css memberi kode ' + $c) }
        try {
            $lp = Invoke-WebRequest -Uri ($baseUrl + '/login') -UseBasicParsing -TimeoutSec 8
            if ($lp.Content -match 'polish\.css') { Say-Ok 'polish.css dimuat di halaman login' } else { Say-Warn 'polish.css belum dimuat di login (tambalan dilewati?).' }
        } catch { Say-Warn 'Isi halaman login tidak bisa diperiksa.' }
    } else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All).'
        $baseUrl = $candidates[0]
    }

    Show-Step 5 'Ringkasan'
    foreach ($c in $script:Changes) { Write-Host ('   ' + $c.Kind + ' : ' + $c.Rel) -ForegroundColor Green; Write-Host ('       ' + $c.Note) -ForegroundColor Gray }
    Write-Host ''
    Write-Host '  FASE 16 SELESAI. Tekan Ctrl+F5 di browser agar tampilan baru terpakai.' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    $ans = Read-Host '  Buka halaman login di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process ($baseUrl + '/login') }
}
catch {
    Write-Host ''
    Say-Fail ('Terjadi kesalahan: ' + $_.Exception.Message)
    Say-Info 'Salin pesan di atas dan kirim ke saya agar bisa dibantu perbaiki.'
}
finally {
    Write-Host ''
    [void](Read-Host '  Tekan ENTER untuk menutup jendela ini')
}
