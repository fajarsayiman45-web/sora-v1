<#
.SYNOPSIS
    NESTA E-VOTING - Fase 39: QR Code di kartu login lebih besar, jarak putih di sekelilingnya lebih tipis,
    dan pratinjau di editor kartu sama persis dengan hasil cetak di "Pemilih dan QR".

.DESCRIPTION
    FILE YANG DIUBAH (dicadangkan dulu, hanya baris yang perlu yang diganti):
      1. app/Services/QRService.php   : pinggiran putih di dalam gambar QR menjadi 1 kotak (sebelumnya 3)
      2. config/security.php          : token QR 16 byte = 32 karakter heks (sebelumnya 32 byte = 64 karakter).
                                        Tetap 128-bit acak. QR lama yang sudah dicetak TETAP berlaku.
      3. app/Models/CardDesign.php    : pratinjau editor kartu memakai QR sungguhan (bukan gambar contoh 25x25)
      4. public/assets/css/card.css   : padding putih kotak QR .35em -> .2em
      5. app/Views/layouts/print.php  : versi card.css menjadi ?v=39 (agar browser memuat yang baru)
      6. app/Views/cards/edit.php     : versi card.css menjadi ?v=39

    Hasil per sisi QR: putih sekitar 1,3 mm (sebelumnya sekitar 2,2-3 mm), kotak QR sekitar 10-25% lebih besar.

    TIDAK ADA perubahan database. Dibuatkan RESTORE-FASE39.ps1 untuk membatalkan.
    Aman dijalankan berulang kali (langkah yang sudah terpasang dilewati).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase39-qr-lebih-besar.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase39-qr-lebih-besar.ps1 -ProjectName sora
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = '',
    [string]$PhpPath     = ''
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 39 QR' } catch {}

$script:Warnings = New-Object System.Collections.ArrayList
$script:Backed   = New-Object System.Collections.ArrayList
$script:Changed  = 0

function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Same { param([string]$T) Write-Host ('  [=] ' + $T) -ForegroundColor DarkGray }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/4 ' -f $N) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
}
function Find-Tool { param([string]$Name,[string[]]$Patterns)
    if ($Name) {
        $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    foreach ($p in $Patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}

# ---------------------------------------------------------------------
#  Membaca / menulis file (UTF-8 TANPA BOM: BOM merusak declare(strict_types) di PHP)
# ---------------------------------------------------------------------
function Read-Text { param([string]$Full)
    $t = [System.IO.File]::ReadAllText($Full, (New-Object System.Text.UTF8Encoding($false)))
    if ($t.Length -gt 0 -and $t[0] -eq [char]0xFEFF) { $t = $t.Substring(1) }
    return $t
}
function Backup-ProjectFile { param([string]$Full,[string]$Rel)
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $dd = Split-Path $dest -Parent
    if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
    if (-not (Test-Path $dest)) { Copy-Item $Full $dest -Force; [void]$script:Backed.Add(($Rel -replace '/', '\')) }
}
# Menjalankan perubahan pada satu file. $Edit adalah scriptblock: menerima teks (baris LF), mengembalikan teks baru.
function Update-ProjectFile { param([string]$Rel,[scriptblock]$Edit,[string]$Note)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan, dilewati.'); return }
    $raw  = Read-Text $full
    $crlf = $raw.Contains("`r`n")
    $old  = $raw -replace "`r`n", "`n"
    $new  = & $Edit $old
    if ($null -eq $new) { return }
    if ($new -eq $old) { Say-Same ($Rel + ' (sudah terpasang)'); return }
    Backup-ProjectFile $full $Rel
    if ($crlf) { $new = $new -replace "`n", "`r`n" }
    [System.IO.File]::WriteAllText($full, $new, (New-Object System.Text.UTF8Encoding($false)))
    $script:Changed++
    Write-Host ('  [~] ' + $Rel + ' - ' + $Note) -ForegroundColor Yellow
}

function New-RestoreScript {
    $L = New-Object System.Collections.ArrayList
    [void]$L.Add('# Membatalkan Fase 39 (mengembalikan file sebelum Fase 39)')
    [void]$L.Add('$ErrorActionPreference = ''Stop''')
    [void]$L.Add('$root = ''' + $ProjectRoot + '''')
    [void]$L.Add('$bak  = ''' + $script:BackupDir + '''')
    foreach ($r in $script:Backed) {
        [void]$L.Add('Copy-Item (Join-Path $bak ''' + $r + ''') (Join-Path $root ''' + $r + ''') -Force; Write-Host ''  [+] dikembalikan: ' + $r + '''')
    }
    [void]$L.Add('Write-Host ''  Selesai. Restart Laragon (Stop lalu Start All), lalu Ctrl+F5 di browser.'' -ForegroundColor Green')
    [void]$L.Add('[void](Read-Host ''  Tekan ENTER untuk menutup'')')
    $p = Join-Path $script:BackupDir 'RESTORE-FASE39.ps1'
    [System.IO.File]::WriteAllText($p, ($L -join "`r`n"), (New-Object System.Text.UTF8Encoding($true)))
    return $p
}

try {
    Write-Host ''
    Write-Host '  =====================================================' -ForegroundColor DarkYellow
    Write-Host '   NESTA E-VOTING - FASE 39 : QR KARTU LEBIH BESAR' -ForegroundColor Yellow
    Write-Host '  =====================================================' -ForegroundColor DarkYellow

    # -----------------------------------------------------------------
    Show-Step 1 'Mencari folder project'
    # -----------------------------------------------------------------
    $cands = New-Object System.Collections.ArrayList
    if ($ProjectName) { [void]$cands.Add((Join-Path $BasePath $ProjectName)) }
    [void]$cands.Add($PSScriptRoot)
    [void]$cands.Add((Split-Path $PSScriptRoot -Parent))
    foreach ($n in @('sora', 'nesta-evoting', 'sora-v1')) { [void]$cands.Add((Join-Path $BasePath $n)) }
    $ProjectRoot = $null
    foreach ($c in $cands) {
        if ($c -and (Test-Path (Join-Path $c 'app\Services\QRService.php'))) { $ProjectRoot = (Resolve-Path $c).Path; break }
    }
    if (-not $ProjectRoot) {
        throw ('Folder project tidak ditemukan. Jalankan dengan -ProjectName <nama folder> (di dalam ' + $BasePath + '), atau taruh skrip ini di folder project.')
    }
    Say-Ok ('Project: ' + $ProjectRoot)
    $Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase39-' + $Stamp)

    if (-not $PhpPath) { $PhpPath = Find-Tool 'php' @('C:\laragon\bin\php\php-8*\php.exe', 'C:\laragon\bin\php\*\php.exe') }
    if ($PhpPath) { Say-Ok ('PHP: ' + $PhpPath) } else { Say-Warn 'php.exe tidak ditemukan, pemeriksaan sintaks dilewati.' }

    # -----------------------------------------------------------------
    Show-Step 2 'Mengubah file'
    # -----------------------------------------------------------------

    # 1. QRService.php : pinggiran putih QR 1 kotak + default token 16 byte
    Update-ProjectFile 'app/Services/QRService.php' {
        param($t)
        $rx = '(?m)^([ \t]*//[^\n]*(NESTA-FASE39|padding putih \.vcard-qr)[^\n]*\n)*[ \t]*private const QUIET = \d+;[^\n]*'
        if ($t -notmatch $rx) { Say-Warn 'QRService.php: baris "private const QUIET" tidak ditemukan. Ubah manual menjadi: private const QUIET = 1;'; return $t }
        $line = "    // NESTA-FASE39: pinggiran putih di dalam gambar QR = 1 kotak kecil.`n" +
                "    // Ditambah padding putih .vcard-qr (.2em = 0,64 mm) totalnya sekitar 2 kotak.`n" +
                "    private const QUIET = 1;"
        $t = ([regex]::new($rx)).Replace($t, $line.Replace('$', '$$'), 1)
        $t = $t.Replace("config('security.token_bytes', 32)", "config('security.token_bytes', 16)")
        $t = ([regex]::new('(?m)^// NESTA-FASE05[ \t]*$')).Replace($t, '// NESTA-FASE05 + NESTA-FASE39', 1)
        return $t
    } 'pinggiran putih QR = 1 kotak'

    # 2. security.php : token 16 byte
    Update-ProjectFile 'config/security.php' {
        param($t)
        $rx = "(?m)^([ \t]*)'token_bytes'(\s*)=>\s*\d+,[^\n]*"
        if ($t -notmatch $rx) { Say-Warn "security.php: 'token_bytes' tidak ditemukan. Ubah manual menjadi 16."; return $t }
        if ($t -match "'token_bytes'\s*=>\s*16,") { return $t }
        return ([regex]::new($rx)).Replace($t, "`$1'token_bytes'`$2=> 16,           // NESTA-FASE39: 16 byte = 32 karakter heks (128-bit), QR lebih renggang. Token lama tetap berlaku.", 1)
    } 'token QR 16 byte (32 karakter)'

    # 3. CardDesign.php : pratinjau memakai QR sungguhan
    Update-ProjectFile 'app/Models/CardDesign.php' {
        param($t)
        if ($t.Contains('NESTA-FASE39')) { return $t }
        $rx = '(public static function placeholderQr\(\): string\s*\n[ \t]*\{[ \t]*\n)'
        if ($t -notmatch $rx) { Say-Warn 'CardDesign.php: fungsi placeholderQr() tidak ditemukan, pratinjau tetap memakai gambar contoh.'; return $t }
        $ins = "        // NESTA-FASE39: pakai QR asli dengan panjang isi yang sama seperti kartu sungguhan,`n" +
               "        // agar ukuran dan kerapatan QR di pratinjau = hasil cetak di `"Pemilih dan QR`".`n" +
               "        try {`n" +
               "            `$len = 2 * max(16, (int) config('security.token_bytes', 16));`n" +
               "            return \App\Services\QRService::svg(\App\Services\QRService::defaultBaseUrl() . '/v/' . str_repeat('0', `$len));`n" +
               "        } catch (\Throwable `$e) {`n" +
               "            // library QR belum terpasang: pakai gambar contoh lama di bawah`n" +
               "        }`n"
        return ([regex]::new($rx)).Replace($t, ('$1' + $ins.Replace('$', '$$')), 1)
    } 'pratinjau memakai QR sungguhan'

    # 4. card.css : padding putih kotak QR .2em
    Update-ProjectFile 'public/assets/css/card.css' {
        param($t)
        $rx = '(\.vcard-qr\s*\{[^}]*?padding:\s*)[0-9]*\.?[0-9]+em'
        if ($t -notmatch $rx) { Say-Warn 'card.css: padding .vcard-qr tidak ditemukan. Ubah manual menjadi padding: .2em;'; return $t }
        $t = ([regex]::new($rx)).Replace($t, '${1}.2em', 1)
        if (-not $t.Contains('NESTA-FASE39')) {
            $t = ([regex]::new('(\.vcard-qr\s*\{)')).Replace($t, '/* NESTA-FASE39: padding putih QR .35em -> .2em agar jarak putih lebih tipis */' + "`n" + '$1', 1)
        }
        return $t
    } 'padding kotak QR .2em'

    # 5-6. Versi card.css agar browser memuat yang baru
    foreach ($v in @('app/Views/layouts/print.php', 'app/Views/cards/edit.php')) {
        Update-ProjectFile $v {
            param($t)
            $rx = "(card\.css'\)\)\s*\?>\?v=)[0-9A-Za-z]+"
            if ($t -notmatch $rx) { Say-Warn ($v + ': pemuat card.css?v= tidak ditemukan (tidak masalah, cukup Ctrl+F5).'); return $t }
            return [regex]::Replace($t, $rx, '${1}39')
        } 'card.css?v=39'
    }

    if ($script:Backed.Count -gt 0) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # -----------------------------------------------------------------
    Show-Step 3 'Memeriksa sintaks PHP'
    # -----------------------------------------------------------------
    $bad = $false
    if ($PhpPath) {
        foreach ($r in @('app/Services/QRService.php', 'config/security.php', 'app/Models/CardDesign.php', 'app/Views/layouts/print.php', 'app/Views/cards/edit.php')) {
            $f = Join-Path $ProjectRoot ($r -replace '/', '\')
            if (-not (Test-Path $f)) { continue }
            $o = & $PhpPath -l $f 2>&1
            if ($LASTEXITCODE -eq 0) { Say-Ok ($r + ' sintaks baik') } else { $bad = $true; Say-Warn ($r + ' sintaks bermasalah: ' + ($o -join ' ')) }
        }
    }
    $chk = @(
        @('app/Services/QRService.php', 'private const QUIET = 1;', 'pinggiran putih QR = 1 kotak'),
        @('config/security.php',        "'token_bytes'         => 16,", 'token 16 byte'),
        @('app/Models/CardDesign.php',  'NESTA-FASE39', 'pratinjau memakai QR sungguhan'),
        @('public/assets/css/card.css', 'padding: .2em', 'padding kotak QR .2em')
    )
    foreach ($c in $chk) {
        $f = Join-Path $ProjectRoot ($c[0] -replace '/', '\')
        if ((Test-Path $f) -and (Read-Text $f).Contains($c[1])) { Say-Ok ($c[2] + ' : terpasang') }
        elseif ($c[0] -eq 'config/security.php' -and (Test-Path $f) -and ((Read-Text $f) -match "'token_bytes'\s*=>\s*16,")) { Say-Ok ($c[2] + ' : terpasang') }
        else { Say-Warn ($c[2] + ' : BELUM terpasang') }
    }

    # -----------------------------------------------------------------
    Show-Step 4 'Selesai'
    # -----------------------------------------------------------------
    if ($script:Backed.Count -gt 0) {
        $rs = New-RestoreScript
        Say-Ok ('Skrip pembatalan: ' + $rs)
    }
    if ($bad) {
        Write-Host ''
        Write-Host '  Ada file dengan sintaks bermasalah. Jalankan RESTORE-FASE39.ps1 lalu kirim pesan [!] di atas.' -ForegroundColor Red
    } else {
        Write-Host ''
        Write-Host ('  FASE 39 SELESAI (' + $script:Changed + ' file diubah).') -ForegroundColor Green
        Write-Host '  Langkah berikutnya:' -ForegroundColor White
        Write-Host '   1. Laragon: Stop lalu Start All (agar PHP memuat kode baru).'
        Write-Host '   2. Buka Desain Kartu Login, tekan Ctrl+F5: QR di pratinjau sekarang QR sungguhan.'
        Write-Host '   3. Pemilih dan QR: terbitkan ulang SATU pemilih, cetak, pindai dengan 2-3 HP dari kertasnya.'
        Write-Host '   4. Kalau semua HP bisa membaca, baru terbitkan ulang untuk semua pemilih.'
    }
    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
}
catch { Write-Host ('  [x] Terjadi kesalahan: ' + $_.Exception.Message) -ForegroundColor Red }
finally { Write-Host ''; [void](Read-Host '  Tekan ENTER untuk menutup jendela ini') }
