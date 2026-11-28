<#
.SYNOPSIS
    NESTA E-VOTING - Fase 21: Surat suara auto-fit di HP (tombol Kirim Suara selalu terlihat)

.DESCRIPTION
    Gejala : di HP, bilah bawah (progres + tombol Kirim Suara) terpotong sekitar setinggi bilah alamat Chrome.

    Penyebab: halaman dikunci satu layar dengan tinggi 100vh/100dvh. Di HP, tinggi itu lebih besar daripada
             area yang terlihat, sehingga bagian bawah tertutup dan tidak bisa digeser.

    Perbaikan: khusus layar sentuh / layar sempit, halaman dipasang "menempel" pada layar yang terlihat
             (position: fixed dengan top/bottom 0). Browser sendiri yang menghitung tingginya, jadi pasti pas,
             tidak bergantung pada JavaScript maupun cache. Footer kecil disembunyikan di HP agar kartu lebih besar.

    Yang dilakukan:
      1. BARU   public/assets/css/ballot-phone.css  (aturan khusus HP, dimuat paling akhir)
      2. TAMBAL app/Views/voting/ballot.php         (menambah 1 baris yang memuat ballot-phone.css)

    TIDAK ADA perubahan database / rute / controller / JavaScript. Komputer (layar lebar, mouse) tidak berubah.
    Aman dijalankan berulang kali. File lama dicadangkan ke storage\cache\backup-fase21-...
    Syarat: Fase 17 (dan 18, 19) sudah dijalankan. Fase 20 boleh sudah atau belum.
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
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-9]|2[0-1])'
$BackupDir   = Join-Path $ProjectRoot ('storage\cache\backup-fase21-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:Written  = New-Object System.Collections.ArrayList
$script:Changes  = New-Object System.Collections.ArrayList
$script:Warnings = New-Object System.Collections.ArrayList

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
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIGANTI'; Rel = $Rel; Note = $Note })
    } else {
        [System.IO.File]::WriteAllText($full, $c, $enc)
        Write-Host "  [+] $Rel (baru) - $Note" -ForegroundColor Green
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'BARU'; Rel = $Rel; Note = $Note })
    }
    [void]$script:Written.Add($full)
}
function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[string]$Guard='')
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
    $idx = $text.IndexOf($oldN)
    if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya."; return }
    $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL) - $Note" -ForegroundColor Yellow
    [void]$script:Written.Add($full)
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
}

# =====================================================================
#  ISI FILE
# =====================================================================

$A_PhoneCss = @'
/* NESTA-FASE21 - Surat suara auto-fit di HP / tablet (layar sentuh atau layar sempit).
   Dimuat PALING AKHIR supaya menang atas ballot-fit.css dan ballot-vis.css.
   Inti: body "menempel" pada area layar yang benar-benar terlihat (top 0 + bottom 0), sehingga bilah bawah
   (tombol Kirim Suara) tidak mungkin tertutup bilah alamat browser. Browser yang menghitung tingginya. */
@media (pointer: coarse), (max-width: 767.98px) {
  html:has(#ballot) { height: 100%; overflow: hidden; }

  html body:has(#ballot) {
    position: fixed !important;
    top: 0; right: 0; bottom: 0; left: 0;
    width: auto !important; height: auto !important;
    min-height: 0 !important; max-height: none !important;
    margin: 0 !important; overflow: hidden;
  }

  /* Ruang sekecil mungkin untuk hal di luar kartu */
  body:has(#ballot) .app-foot { display: none; }
  body:has(#ballot) .vote-top { padding: 4px 10px; }
  body:has(#ballot) .vote-wrap { gap: 6px; padding-bottom: calc(6px + env(safe-area-inset-bottom, 0px)); }
  .bl, .bl-form, .bl-cats { gap: 6px; }

  /* Bilah kirim selalu di paling bawah dan di atas lapisan lain */
  .bl-bar { position: relative; z-index: 5; }
}
'@

$P_LinkOld = @'
<div id="ballot" class="bl" data-total="<?= (int) $total ?>">
'@
$P_LinkNew = @'
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-phone.css')) ?>?v=21">
<div id="ballot" class="bl" data-total="<?= (int) $total ?>">
'@
$A_PhoneCss = $A_PhoneCss.TrimEnd("`r","`n") + "`n"
$P_LinkOld  = $P_LinkOld.TrimEnd("`r","`n")
$P_LinkNew  = $P_LinkNew.TrimEnd("`r","`n")

# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING | FASE 21 | Surat suara auto-fit di HP' -ForegroundColor Cyan
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    Show-Step 1 'Memeriksa project'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    foreach ($need in @('app\Views\voting\ballot.php','public\assets\css\ballot-fit.css')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { throw ($need + ' tidak ditemukan. Jalankan dulu Fase 17.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }

    Show-Step 2 'Menulis file CSS khusus HP dan menautkannya'
    Write-Full  'public/assets/css/ballot-phone.css' $A_PhoneCss 'aturan khusus HP: halaman menempel pada layar yang terlihat'
    Patch-File  'app/Views/voting/ballot.php' $P_LinkOld $P_LinkNew 'memuat ballot-phone.css' -Guard 'ballot-phone.css'
    if (Test-Path $BackupDir) { Write-Host ('  [i] File lama dicadangkan di: ' + $BackupDir) -ForegroundColor Cyan }

    Show-Step 3 'Memeriksa hasil dan sintaks PHP'
    $bp = Join-Path $ProjectRoot 'app\Views\voting\ballot.php'
    if (Test-Path $bp) {
        if (([System.IO.File]::ReadAllText($bp)).Contains('ballot-phone.css')) { Say-Ok 'ballot.php sudah memuat ballot-phone.css' }
        else { Say-Warn 'ballot.php BELUM memuat ballot-phone.css (lihat pesan [!] di atas).' }
    }
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan sintaks dilewati.' }
    else {
        $fail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $o = & $php -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Write-Host ('  [+] ' + $f.Substring($ProjectRoot.Length + 1)) -ForegroundColor Green }
            else { $fail++; Write-Host ('  [x] ' + $f + ' : ' + ($o -join ' ')) -ForegroundColor Red }
        }
        if ($fail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' } else { Say-Warn "$fail file PHP bermasalah. Kirim pesan di atas ke saya." }
    }

    Show-Step 4 'Uji cepat lewat Apache'
    $baseUrl = $null
    foreach ($u in @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        $c = Get-HttpStatus ($baseUrl + '/assets/css/ballot-phone.css')
        if ($c -eq 200) { Say-Ok 'ballot-phone.css dapat dimuat' } else { Say-Warn ("ballot-phone.css memberi kode $c") }
    } else { Say-Warn 'Apache belum terdeteksi. Pastikan Start All di Laragon.' }

    if ($script:Changes.Count -gt 0) {
        Write-Host ''
        Write-Host '  RINGKASAN PERUBAHAN:' -ForegroundColor Yellow
        foreach ($c in $script:Changes) {
            Write-Host ('   ' + $c.Kind + ' : ' + $c.Rel) -ForegroundColor Yellow
            Write-Host ('       ' + $c.Note) -ForegroundColor Gray
        }
    }
    Write-Host ''
    Write-Host '  FASE 21 SELESAI.' -ForegroundColor Green
    Write-Host '  Di HP: tutup tab surat suara lalu buka lagi lewat QR / tautan.' -ForegroundColor Green
    if ($script:Warnings.Count -gt 0) {
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
