<#
.SYNOPSIS
    NESTA E-VOTING - Fase 31: Sistem Tema Warna 16 Ekstrakurikuler

.DESCRIPTION
    Menambah sistem tema terpusat. Super Admin memilih tema (OSIS, Pramuka, Paskibra, PMR, Sains Club,
    English Club, Komputer, Mading, Jurnalis, Sepak Bola, Atletik, Bola Voli, Drum Band, Degung,
    Seni Rupa, BTQ) di menu "Tema Ekskul". Seluruh halaman (login, dashboard, voting, countdown, hasil)
    otomatis memakai palet yang dipilih: banner/menu atas, tombol (Primary / Secondary), kartu, ikon,
    doodle, gradient, dan font judul.

    TIDAK ADA perubahan database (memakai tabel system_settings) dan TIDAK ADA perubahan sistem voting.
    File lama yang ditambal dicadangkan ke storage\cache\backup-fase31-...
    Aman dijalankan berulang kali. Syarat: Fase 02 sampai 30 sudah dijalankan.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase31-tema-ekskul.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 31' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|[12][0-9]|3[01])'
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN DAN FUNGSI BANTU
# =====================================================================
function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}
function Show-Box { param([string[]]$Lines,[ConsoleColor]$Color='Green')
    $w = ($Lines | Measure-Object -Property Length -Maximum).Maximum + 4
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
    foreach ($l in $Lines) { Write-Host ('  |  ' + $l.PadRight($w - 2) + '|') -ForegroundColor $Color }
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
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
    catch {
        try { return [int]$_.Exception.Response.StatusCode } catch { return 0 }
    }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase31-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak diganti. Gunakan -Force jika ingin diganti (file lama dicadangkan).")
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
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya. [$Note]"; return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL)" -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
}

# =====================================================================
#  ISI FILE: ThemeService (PUSAT KONFIGURASI 16 PALET)
# =====================================================================

$F_ThemeService = @'
<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Services;

/**
 * SISTEM TEMA EKSTRAKURIKULER (terpusat).
 *
 * Semua palet ada di konstanta THEMES di bawah ini. Mengubah warna cukup mengubah kode di sini.
 * Semua warna turunan (teks, tombol, menu, panel gelap, aksen) dihitung otomatis dari 4 warna dasar
 * (p = Primary, s = Secondary, a = Accent, bg = Background) dengan menjaga kontras agar terbaca.
 */
final class ThemeService
{
    public const KEY = 'ekskul_theme';
    public const REV = '31';

    private const WHITE = '#ffffff';
    private const BLACK = '#000000';
    private const INK   = '#10131c';

    /** Ikon garis (24x24) untuk doodle dan kartu pilihan. */
    public const ICONS = [
        'star'     => 'M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01z',
        'shield'   => 'M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z',
        'flag'     => 'M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1zM4 22v-7',
        'users'    => 'M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2M9 3a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75',
        'compass'  => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM16.24 7.76l-2.12 6.36-6.36 2.12 2.12-6.36z',
        'tent'     => 'M3 21L12 4l9 17zM12 4v17M8.5 21l3.5-7 3.5 7',
        'flame'    => 'M12 2c1 4 5 5 5 10a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-4-1-6 1-9z',
        'cross'    => 'M9 3h6v6h6v6h-6v6H9v-6H3V9h6z',
        'heart'    => 'M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z',
        'pulse'    => 'M22 12h-4l-3 9L9 3l-3 9H2',
        'flask'    => 'M9 3h6M10 3v6L4 20a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1l-6-11V3',
        'atom'     => 'M2 12a10 4 0 1 0 20 0 10 4 0 1 0-20 0zM12 11a1 1 0 1 0 0 2 1 1 0 0 0 0-2zM7 3.5c3 1 7.5 7.5 10 14M17 3.5c-3 1-7.5 7.5-10 14',
        'book'     => 'M4 19.5A2.5 2.5 0 0 1 6.5 17H20V2H6.5A2.5 2.5 0 0 0 4 4.5zM20 17v5H6.5A2.5 2.5 0 0 1 4 19.5',
        'globe'    => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM2 12h20M12 2a15 15 0 0 1 4 10 15 15 0 0 1-4 10 15 15 0 0 1-4-10A15 15 0 0 1 12 2z',
        'chat'     => 'M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z',
        'code'     => 'M16 18l6-6-6-6M8 6l-6 6 6 6',
        'cpu'      => 'M5 5h14v14H5zM9 9h6v6H9zM9 1v4M15 1v4M9 19v4M15 19v4M1 9h4M1 15h4M19 9h4M19 15h4',
        'pencil'   => 'M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z',
        'note'     => 'M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v10l-6 6H5a2 2 0 0 1-2-2zM15 21v-6h6',
        'news'     => 'M4 4h13v16H6a2 2 0 0 1-2-2zM17 8h3v10a2 2 0 0 1-2 2M7 8h7M7 12h7M7 16h4',
        'mic'      => 'M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3zM19 10v2a7 7 0 0 1-14 0v-2M12 19v4',
        'camera'   => 'M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2zM12 9a4 4 0 1 0 0 8 4 4 0 0 0 0-8z',
        'ball'     => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 8l4 3-1.5 5h-5L8 11zM12 8V2M16 11l5-1.5M14.5 16l3 4.5M9.5 16l-3 4.5M8 11L3 9.5',
        'volley'   => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 2c0 6 3 10 9 11M12 2C9 6 4 8 3 12M4 18c5-1 9-4 10-9',
        'bolt'     => 'M13 2L3 14h9l-1 8 10-12h-9z',
        'medal'    => 'M12 8a6 6 0 1 0 0 12 6 6 0 0 0 0-12zM8.2 2l-2 6M15.8 2l2 6M12 11l1 2 2 .3-1.5 1.5.4 2.2-1.9-1-1.9 1 .4-2.2L9 13.3l2-.3z',
        'trophy'   => 'M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0zM17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3',
        'music'    => 'M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM21 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
        'drum'     => 'M3 9a9 3 0 1 0 18 0 9 3 0 1 0-18 0zM3 9v8c0 1.7 4 3 9 3s9-1.3 9-3V9M6 3l5 5M18 3l-5 5',
        'gong'     => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM12 11a1 1 0 1 0 0 2 1 1 0 0 0 0-2z',
        'palette'  => 'M12 22a10 10 0 1 1 10-10c0 3-2 4-4 4h-2a2 2 0 0 0-1.4 3.4c.6.6.4 2.6-2.6 2.6zM7.5 11h.01M10.5 7h.01M15 7.5h.01M17.5 11.5h.01',
        'brush'    => 'M18.4 2.6a2 2 0 0 1 3 3L11 16l-4 1 1-4zM7 17c0 3-2 4-5 4 2-1 2-2 2-4',
        'moon'     => 'M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z',
        'quran'    => 'M2 4h7a3 3 0 0 1 3 3v14a2 2 0 0 0-2-2H2zM22 4h-7a3 3 0 0 0-3 3v14a2 2 0 0 1 2-2h8z',
        'leaf'     => 'M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.5 19 2c1 2 2 4.2 2 8 0 5.5-4.8 10-10 10zM2 21c0-3 1.9-5.4 5.1-6.5',
        'sparkle'  => 'M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z',
        'pin'      => 'M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zM12 7a2 2 0 1 0 0 4 2 2 0 0 0 0-4z',
        'sun'      => 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4',
        'target'   => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 6a6 6 0 1 0 0 12 6 6 0 0 0 0-12zM12 10a2 2 0 1 0 0 4 2 2 0 0 0 0-4z',
        'chevrons' => 'M7 11l5-5 5 5M7 18l5-5 5 5',
    ];

    /**
     * 16 palet. p = Primary, s = Secondary, a = Accent, bg = Background.
     * deco  : pola latar (lines, diag, dots, bubbles, grid, bands, lanes, waves, rings, diamond, star8)
     * r     : kelengkungan sudut kartu (piksel)
     * font  : [nama font, nama paket fontsource, ketebalan, jenis (serif / sans)]
     */
    public const THEMES = [
        'osis' => [
            'name' => 'OSIS', 'tag' => 'Organisasi Siswa Intra Sekolah',
            'p' => '#B71C2C', 's' => '#172B4D', 'a' => '#E8B84A', 'bg' => '#FFF5F5',
            'icons' => ['star', 'shield', 'users', 'flag', 'chat'], 'deco' => 'lines', 'r' => 20,
            'font' => ['Playfair Display', 'playfair-display', 700, 'serif'], 'upper' => false,
        ],
        'pramuka' => [
            'name' => 'Pramuka', 'tag' => 'Gerakan Pramuka',
            'p' => '#79512F', 's' => '#C69C6D', 'a' => '#E9D9B8', 'bg' => '#F8F1E5',
            'icons' => ['tent', 'flame', 'compass', 'leaf', 'star'], 'deco' => 'dots', 'r' => 18,
            'font' => ['Bree Serif', 'bree-serif', 400, 'serif'], 'upper' => false,
        ],
        'paskibra' => [
            'name' => 'Paskibra', 'tag' => 'Pasukan Pengibar Bendera',
            'p' => '#8E1428', 's' => '#242424', 'a' => '#D8D8D8', 'bg' => '#F5F1F2',
            'icons' => ['flag', 'star', 'shield', 'chevrons'], 'deco' => 'diag', 'r' => 6,
            'font' => ['Oswald', 'oswald', 700, 'sans'], 'upper' => true,
        ],
        'pmr' => [
            'name' => 'PMR', 'tag' => 'Palang Merah Remaja',
            'p' => '#008C95', 's' => '#F05B5B', 'a' => '#BCE8E5', 'bg' => '#F0FAFA',
            'icons' => ['cross', 'heart', 'pulse', 'sun'], 'deco' => 'bubbles', 'r' => 30,
            'font' => ['Nunito', 'nunito', 800, 'sans'], 'upper' => false,
        ],
        'sains' => [
            'name' => 'Sains Club', 'tag' => 'Klub Sains',
            'p' => '#3949AB', 's' => '#7C4DFF', 'a' => '#40C4FF', 'bg' => '#F2F3FF',
            'icons' => ['flask', 'atom', 'sparkle', 'target'], 'deco' => 'grid', 'r' => 16,
            'font' => ['Space Grotesk', 'space-grotesk', 700, 'sans'], 'upper' => false,
        ],
        'english' => [
            'name' => 'English Club', 'tag' => 'Klub Bahasa Inggris',
            'p' => '#174A8B', 's' => '#D94B45', 'a' => '#8DB9E8', 'bg' => '#F1F6FC',
            'icons' => ['globe', 'book', 'chat', 'pencil'], 'deco' => 'lines', 'r' => 14,
            'font' => ['Lora', 'lora', 700, 'serif'], 'upper' => false,
        ],
        'komputer' => [
            'name' => 'Komputer', 'tag' => 'Ekskul Komputer',
            'p' => '#101B35', 's' => '#00BCD4', 'a' => '#536DFE', 'bg' => '#EAF5FA',
            'icons' => ['code', 'cpu', 'bolt', 'target'], 'deco' => 'grid', 'r' => 10,
            'font' => ['Rajdhani', 'rajdhani', 700, 'sans'], 'upper' => false,
        ],
        'mading' => [
            'name' => 'Mading', 'tag' => 'Majalah Dinding',
            'p' => '#F9A825', 's' => '#F06D27', 'a' => '#7B4B2A', 'bg' => '#FFF8E8',
            'icons' => ['note', 'pencil', 'pin', 'sparkle'], 'deco' => 'dots', 'r' => 22,
            'font' => ['Fredoka', 'fredoka', 700, 'sans'], 'upper' => false,
        ],
        'jurnalis' => [
            'name' => 'Jurnalis', 'tag' => 'Jurnalistik',
            'p' => '#242424', 's' => '#D4A72C', 'a' => '#777777', 'bg' => '#F4F3EF',
            'icons' => ['news', 'mic', 'camera', 'pencil'], 'deco' => 'lines', 'r' => 8,
            'font' => ['Libre Baskerville', 'libre-baskerville', 700, 'serif'], 'upper' => false,
        ],
        'sepakbola' => [
            'name' => 'Sepak Bola', 'tag' => 'Ekskul Sepak Bola',
            'p' => '#176B3A', 's' => '#83BD42', 'a' => '#254C35', 'bg' => '#EFF8EF',
            'icons' => ['ball', 'trophy', 'flag', 'bolt'], 'deco' => 'bands', 'r' => 14,
            'font' => ['Barlow Condensed', 'barlow-condensed', 700, 'sans'], 'upper' => true,
        ],
        'atletik' => [
            'name' => 'Atletik', 'tag' => 'Ekskul Atletik',
            'p' => '#E85D04', 's' => '#252525', 'a' => '#FFB347', 'bg' => '#FFF4E9',
            'icons' => ['bolt', 'medal', 'trophy', 'flag'], 'deco' => 'lanes', 'r' => 12,
            'font' => ['Anton', 'anton', 400, 'sans'], 'upper' => true,
        ],
        'bolavoli' => [
            'name' => 'Bola Voli', 'tag' => 'Ekskul Bola Voli',
            'p' => '#1769AA', 's' => '#F4C430', 'a' => '#55B7D9', 'bg' => '#EFF8FF',
            'icons' => ['volley', 'trophy', 'medal', 'sun'], 'deco' => 'waves', 'r' => 24,
            'font' => ['Montserrat', 'montserrat', 800, 'sans'], 'upper' => false,
        ],
        'drumband' => [
            'name' => 'Drum Band', 'tag' => 'Ekskul Drum Band',
            'p' => '#761D35', 's' => '#D4A72C', 'a' => '#F2D8A7', 'bg' => '#FFF5F0',
            'icons' => ['drum', 'music', 'star', 'flag'], 'deco' => 'rings', 'r' => 16,
            'font' => ['Cinzel', 'cinzel', 700, 'serif'], 'upper' => true,
        ],
        'degung' => [
            'name' => 'Degung', 'tag' => 'Karawitan Sunda',
            'p' => '#315C3B', 's' => '#C49A35', 'a' => '#8B6B45', 'bg' => '#F5EFDF',
            'icons' => ['gong', 'music', 'leaf', 'drum'], 'deco' => 'diamond', 'r' => 18,
            'font' => ['Cormorant Garamond', 'cormorant-garamond', 700, 'serif'], 'upper' => false,
        ],
        'senirupa' => [
            'name' => 'Seni Rupa / Melukis', 'tag' => 'Seni Rupa dan Melukis',
            'p' => '#8E44AD', 's' => '#F48FB1', 'a' => '#FFC857', 'bg' => '#FBF0FA',
            'icons' => ['palette', 'brush', 'sparkle', 'camera'], 'deco' => 'bubbles', 'r' => 26,
            'font' => ['Pacifico', 'pacifico', 400, 'serif'], 'upper' => false,
        ],
        'btq' => [
            'name' => 'BTQ', 'tag' => 'Baca Tulis Quran',
            'p' => '#176B45', 's' => '#C9A227', 'a' => '#7CB69A', 'bg' => '#F1F8F1',
            'icons' => ['quran', 'moon', 'star', 'sparkle'], 'deco' => 'star8', 'r' => 18,
            'font' => ['Amiri', 'amiri', 700, 'serif'], 'upper' => false,
        ],
    ];

    private static ?string $cur = null;

    // ------------------------------------------------------------------
    //  Tema yang sedang aktif
    // ------------------------------------------------------------------

    public static function current(): string
    {
        if (self::$cur === null) {
            $v = SettingService::get(self::KEY, '');
            self::$cur = isset(self::THEMES[$v]) ? $v : '';
        }
        return self::$cur;
    }

    public static function version(): string
    {
        return substr(md5(self::current() . '|' . self::REV), 0, 8);
    }

    /** Tautan CSS tema untuk <head>. Kosong bila tidak ada tema aktif (tampilan lama tetap dipakai). */
    public static function links(): string
    {
        $slug = self::current();
        if ($slug === '') {
            return '';
        }
        $area = 'login';
        if (class_exists(AreaBgService::class)) {
            try {
                $area = AreaBgService::area();
            } catch (\Throwable $e) {
                $area = 'login';
            }
        }
        return '<link href="' . e(url('/assets/css/ekskul.css')) . '?v=' . self::REV . '" rel="stylesheet">' . "\n"
            . '<link href="' . e(url('/tema.css')) . '?t=' . e($slug) . '&amp;a=' . e($area) . '&amp;v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
    }

    public static function all(): array
    {
        $out = [];
        foreach (self::THEMES as $k => $t) {
            $t['v'] = self::vars($k);
            $out[$k] = $t;
        }
        return $out;
    }

    public static function iconSvg(string $name, int $size = 22): string
    {
        $d = self::ICONS[$name] ?? self::ICONS['star'];
        $s = max(8, $size);
        return '<svg class="tm-svg" xmlns="http://www.w3.org/2000/svg" width="' . $s . '" height="' . $s
            . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false"><path d="'
            . $d . '"/></svg>';
    }

    // ------------------------------------------------------------------
    //  Perhitungan warna
    // ------------------------------------------------------------------

    private static function rgb(string $h): array
    {
        $h = ltrim($h, '#');
        return [(int) hexdec(substr($h, 0, 2)), (int) hexdec(substr($h, 2, 2)), (int) hexdec(substr($h, 4, 2))];
    }

    private static function hex(array $c): string
    {
        return sprintf(
            '#%02x%02x%02x',
            max(0, min(255, (int) round($c[0]))),
            max(0, min(255, (int) round($c[1]))),
            max(0, min(255, (int) round($c[2])))
        );
    }

    private static function rgbStr(string $h): string
    {
        return implode(',', self::rgb($h));
    }

    /** Campuran: $t = porsi warna $b (0 sampai 1). */
    private static function mix(string $a, string $b, float $t): string
    {
        $x = self::rgb($a);
        $y = self::rgb($b);
        return self::hex([$x[0] + ($y[0] - $x[0]) * $t, $x[1] + ($y[1] - $x[1]) * $t, $x[2] + ($y[2] - $x[2]) * $t]);
    }

    private static function lum(string $h): float
    {
        $k = [0.2126, 0.7152, 0.0722];
        $l = 0.0;
        foreach (self::rgb($h) as $i => $c) {
            $v = $c / 255;
            $v = $v <= 0.03928 ? $v / 12.92 : (($v + 0.055) / 1.055) ** 2.4;
            $l += $k[$i] * $v;
        }
        return $l;
    }

    public static function contrast(string $a, string $b): float
    {
        $x = self::lum($a);
        $y = self::lum($b);
        if ($x < $y) {
            [$x, $y] = [$y, $x];
        }
        return ($x + 0.05) / ($y + 0.05);
    }

    private static function sat(string $h): float
    {
        $c  = self::rgb($h);
        $mx = max($c);
        return $mx === 0 ? 0.0 : ($mx - min($c)) / $mx;
    }

    /** Menggeser warna $c ke arah $toward sampai kontras terhadap $against mencapai $min. */
    private static function toContrast(string $c, string $against, float $min, string $toward): string
    {
        for ($i = 0; $i < 24; $i++) {
            if (self::contrast($c, $against) >= $min) {
                return $c;
            }
            $c = self::mix($c, $toward, 0.12);
        }
        return $c;
    }

    /** Warna teks (putih atau gelap) terbaik di atas semua latar yang diberikan. @return array{0:string,1:float} */
    private static function bestOn(array $bgs): array
    {
        $best = [self::WHITE, 0.0];
        foreach ([self::WHITE, self::INK] as $c) {
            $m = min(array_map(static fn($b) => self::contrast($c, (string) $b), $bgs));
            if ($m > $best[1]) {
                $best = [$c, $m];
            }
        }
        return $best;
    }

    private static function darken(string $p): string
    {
        $d = self::mix($p, self::BLACK, 0.8);
        for ($i = 0; $i < 8 && self::lum($d) > 0.03; $i++) {
            $d = self::mix($d, self::BLACK, 0.25);
        }
        return $d;
    }

    /** Semua warna turunan satu tema. */
    public static function vars(string $slug): array
    {
        $t  = self::THEMES[$slug];
        $p  = $t['p'];
        $s  = $t['s'];
        $a  = $t['a'];
        $bg = $t['bg'];

        $ink   = self::toContrast(self::mix($p, self::BLACK, 0.72), $bg, 10.0, self::BLACK);
        $muted = self::toContrast(self::mix($ink, $bg, 0.45), $bg, 5.0, self::BLACK);
        $link  = self::toContrast($p, $bg, 4.8, self::BLACK);
        $link2 = self::toContrast($s, $bg, 4.8, self::BLACK);

        $dark   = self::lum($p) <= 0.03 ? $p : self::darken($p);
        $panel2 = self::mix($dark, $p, 0.2);
        if (self::lum($panel2) > 0.07) {
            $panel2 = self::mix($dark, $p, 0.1);
        }
        $base  = self::sat($p) >= self::sat($s) ? $p : $s;
        $glow  = self::toContrast($base, $dark, 6.5, self::WHITE);
        $glow2 = self::toContrast($a, $dark, 5.5, self::WHITE);

        $p2 = self::mix($p, $s, 0.3);
        if (self::bestOn([$p, $p2])[1] < 4.5) {
            $p2 = $p;
        }
        $onbtn = self::bestOn([$p, $p2])[0];
        $sh    = self::mix($s, self::BLACK, 0.18);
        $ons   = self::bestOn([$s])[0];
        $onsh  = self::bestOn([$sh])[0];
        $sedge = self::mix($s, self::WHITE, 0.35);
        $ona   = self::bestOn([$a, self::mix($a, $s, 0.4)])[0];
        $onps  = self::bestOn([$p, $s, self::mix($p, $s, 0.5)])[0];

        $nav1 = $p;
        $nav2 = self::mix($p, $s, 0.45);
        if (self::bestOn([$nav1, $nav2])[1] < 4.5) {
            $nav2 = $nav1;
        }
        $onnav = self::bestOn([$nav1, $nav2])[0];

        return [
            'p' => $p, 'p2' => $p2, 's' => $s, 'a' => $a, 'bg' => $bg,
            'ink' => $ink, 'muted' => $muted, 'link' => $link, 'link2' => $link2,
            'dark' => $dark, 'panel' => $dark, 'panel2' => $panel2,
            'glow' => $glow, 'glow2' => $glow2,
            'onbtn' => $onbtn, 'ons' => $ons, 'onsh' => $onsh, 'ona' => $ona, 'onps' => $onps,
            'sh' => $sh, 'sedge' => $sedge,
            'nav1' => $nav1, 'nav2' => $nav2, 'onnav' => $onnav,
        ];
    }

    /** Pemeriksaan kontras semua tema (dipakai installer dan boleh dipanggil kapan saja). */
    public static function audit(): array
    {
        $out = [];
        foreach (array_keys(self::THEMES) as $k) {
            $v = self::vars($k);
            $checks = [
                'Teks utama pada latar'    => self::contrast($v['ink'], $v['bg']),
                'Teks redup pada latar'    => self::contrast($v['muted'], $v['bg']),
                'Tautan pada latar'        => self::contrast($v['link'], $v['bg']),
                'Tombol utama'             => min(self::contrast($v['onbtn'], $v['p']), self::contrast($v['onbtn'], $v['p2'])),
                'Tombol sekunder'          => self::contrast($v['ons'], $v['s']),
                'Menu atas'                => min(self::contrast($v['onnav'], $v['nav1']), self::contrast($v['onnav'], $v['nav2'])),
                'Aksen pada panel gelap'   => self::contrast($v['glow'], $v['dark']),
            ];
            asort($checks);
            $out[$k] = ['name' => self::THEMES[$k]['name'], 'min' => round((float) reset($checks), 2), 'worst' => (string) array_key_first($checks)];
        }
        return $out;
    }

    // ------------------------------------------------------------------
    //  Pembuat CSS tema (dilayani oleh /tema.css)
    // ------------------------------------------------------------------

    public static function css(string $slug, bool $hasImage): string
    {
        $t = self::THEMES[$slug] ?? null;
        if ($t === null) {
            return "/* tema tidak aktif */\n";
        }
        $v = self::vars($slug);
        $f = $t['font'];

        $out  = "@import url('https://cdn.jsdelivr.net/npm/@fontsource/" . $f[1] . '@5/' . $f[2] . ".css');\n";
        $out .= '/* NESTA-FASE31 - tema: ' . $t['name'] . " */\n:root {\n";
        $rgbKeys = ['p', 's', 'a', 'bg', 'dark', 'panel', 'panel2', 'glow', 'onnav', 'ink'];
        foreach ($v as $k => $val) {
            $out .= '  --nt-' . $k . ': ' . $val . ";\n";
            if (in_array($k, $rgbKeys, true)) {
                $out .= '  --nt-' . $k . '-rgb: ' . self::rgbStr($val) . ";\n";
            }
        }
        $generic = $f[3] === 'serif' ? "Georgia, 'Times New Roman', serif" : "system-ui, 'Segoe UI', sans-serif";
        $out .= "  --nt-hf: '" . $f[0] . "', " . $generic . ";\n";
        $out .= '  --nt-r: ' . (int) $t['r'] . "px;\n";
        $out .= '  --nt-rb: ' . min(14, (int) round($t['r'] * 0.55)) . "px;\n";
        $out .= '  --nt-tt: ' . ($t['upper'] ? 'uppercase' : 'none') . ";\n";
        $out .= '  --nt-ls: ' . ($t['upper'] ? '.06em' : '0') . ";\n";
        $out .= '  --nt-tfilter: ' . (self::lum($v['onnav']) > 0.5 ? 'none' : 'invert(1)') . ";\n";
        $out .= '  --nt-wash: ' . ($hasImage ? '.66' : '0') . ";\n}\n";

        $sel = 'body.app-body, body.auth-body, body.vote-body, body.board-body';
        $out .= $sel . " { background-color: var(--nt-bg); }\n";
        if (!$hasImage) {
            $out .= $sel . " {\n  background-image: radial-gradient(circle at 10% 6%, rgba(" . self::rgbStr($v['a']) . ', .55), transparent 44%), '
                . 'radial-gradient(circle at 94% 96%, rgba(' . self::rgbStr($v['s']) . ', .20), transparent 46%), '
                . 'linear-gradient(165deg, ' . $v['bg'] . ', ' . self::mix($v['bg'], $v['p'], 0.10) . ");\n"
                . "  background-repeat: no-repeat;\n  background-attachment: fixed;\n}\n";
        }
        $out .= "body.stage-body { background-color: var(--nt-dark); }\n";

        // Doodle ikon + pola latar
        $images = [self::doodle($t['icons'], $t['p'], $t['s'])];
        $sizes  = ['280px 280px'];
        $poss   = ['0 0'];
        foreach (self::deco($t['deco'], $t['p'], $t['s']) as $d) {
            $images[] = $d[0];
            $sizes[]  = $d[1];
            $poss[]   = $d[2];
        }
        $out .= "body.app-body::after, body.auth-body::after, body.vote-body::after, body.board-body::after {\n"
            . "  content: '';\n  position: fixed;\n  inset: 0;\n  z-index: -1;\n  pointer-events: none;\n"
            . '  background-image: ' . implode(', ', $images) . ";\n"
            . '  background-size: ' . implode(', ', $sizes) . ";\n"
            . '  background-position: ' . implode(', ', $poss) . ";\n"
            . "  background-repeat: repeat;\n}\n";
        return $out;
    }

    private static function dataUri(string $svg): string
    {
        return 'url("data:image/svg+xml,' . rawurlencode($svg) . '")';
    }

    /** Ubin doodle: ikon-ikon ekskul tersebar tipis. */
    private static function doodle(array $icons, string $p, string $s): string
    {
        $slots = [[24, 30, -12, 1.5], [150, 20, 10, 1.3], [70, 135, 8, 1.6], [200, 120, -8, 1.4], [30, 222, 14, 1.35], [150, 218, -10, 1.5]];
        $svg = '<svg xmlns="http://www.w3.org/2000/svg" width="280" height="280" viewBox="0 0 280 280">';
        foreach ($slots as $i => $sl) {
            $name   = $icons[$i % count($icons)];
            $d      = self::ICONS[$name] ?? self::ICONS['star'];
            $stroke = $i % 2 === 0 ? $p : $s;
            $svg .= '<g fill="none" stroke="' . $stroke . '" stroke-opacity=".16" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" transform="translate('
                . $sl[0] . ' ' . $sl[1] . ') scale(' . $sl[3] . ') rotate(' . $sl[2] . ' 12 12)"><path d="' . $d . '"/></g>';
        }
        return self::dataUri($svg . '</svg>');
    }

    /** Pola latar khas tiap tema. @return array<int,array{0:string,1:string,2:string}> [gambar, ukuran, posisi] */
    private static function deco(string $kind, string $p, string $s): array
    {
        $P = self::rgbStr($p);
        $S = self::rgbStr($s);
        return match ($kind) {
            'lines'   => [['repeating-linear-gradient(0deg, rgba(' . $P . ', .07) 0 1px, transparent 1px 30px)', 'auto', '0 0']],
            'diag'    => [['repeating-linear-gradient(135deg, rgba(' . $P . ', .07) 0 12px, transparent 12px 28px)', 'auto', '0 0']],
            'dots'    => [['radial-gradient(rgba(' . $P . ', .16) 1.6px, transparent 1.9px)', '22px 22px', '0 0']],
            'bubbles' => [
                ['radial-gradient(circle, rgba(' . $S . ', .10) 9px, transparent 10px)', '90px 90px', '0 0'],
                ['radial-gradient(circle, rgba(' . $P . ', .08) 5px, transparent 6px)', '90px 90px', '45px 45px'],
            ],
            'grid'    => [
                ['linear-gradient(rgba(' . $P . ', .07) 1px, transparent 1px)', '34px 34px', '0 0'],
                ['linear-gradient(90deg, rgba(' . $P . ', .07) 1px, transparent 1px)', '34px 34px', '0 0'],
            ],
            'bands'   => [['repeating-linear-gradient(90deg, rgba(' . $P . ', .05) 0 90px, transparent 90px 180px)', 'auto', '0 0']],
            'lanes'   => [['repeating-linear-gradient(0deg, rgba(' . $P . ', .10) 0 2px, transparent 2px 52px)', 'auto', '0 0']],
            'rings'   => [['repeating-radial-gradient(circle at 90% 8%, rgba(' . $P . ', .07) 0 2px, transparent 2px 30px)', 'auto', '0 0']],
            'waves'   => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="40" viewBox="0 0 80 40"><path d="M0 20Q20 0 40 20T80 20" fill="none" stroke="' . $p . '" stroke-opacity=".14" stroke-width="2"/></svg>'), '80px 40px', '0 0']],
            'diamond' => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 56 56"><path d="M28 4L52 28 28 52 4 28zM28 16L40 28 28 40 16 28z" fill="none" stroke="' . $p . '" stroke-opacity=".13" stroke-width="1.4"/></svg>'), '56px 56px', '0 0']],
            'star8'   => [[self::dataUri('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><path d="M16 16h32v32H16zM32 6l26 26-26 26L6 32z" fill="none" stroke="' . $p . '" stroke-opacity=".13" stroke-width="1.4"/></svg>'), '64px 64px', '0 0']],
            default   => [],
        };
    }
}
'@

# =====================================================================
#  ISI FILE: Controller dan Tampilan
# =====================================================================

$F_ThemeController = @'
<?php
// NESTA-FASE31
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AreaBgService;
use App\Services\AuditService;
use App\Services\SettingService;
use App\Services\ThemeService;

/** Pilih tema ekskul (hanya Super Admin) + penyaji /tema.css (publik). */
final class ThemeController
{
    public function index(): void
    {
        View::render('ekskul/index', [
            'title'   => 'Tema Ekskul',
            'themes'  => ThemeService::all(),
            'current' => ThemeService::current(),
        ], 'main');
    }

    public function save(): void
    {
        $slug = Input::str('theme');
        if (!isset(ThemeService::THEMES[$slug])) {
            flash('error', 'Pilih salah satu tema terlebih dahulu.');
            redirect('/ekskul-tema');
        }
        SettingService::set(ThemeService::KEY, $slug);
        AuditService::log('ekskul_theme_saved', 'setting', null, 'Tema ekskul diganti ke ' . ThemeService::THEMES[$slug]['name']);
        flash('success', 'Tema "' . ThemeService::THEMES[$slug]['name'] . '" diterapkan. Tekan Ctrl+F5 bila tampilan belum berubah.');
        redirect('/ekskul-tema');
    }

    public function reset(): void
    {
        SettingService::set(ThemeService::KEY, '');
        AuditService::log('ekskul_theme_reset', 'setting', null, 'Tema ekskul dinonaktifkan');
        flash('success', 'Tema dinonaktifkan. Tampilan kembali ke bawaan.');
        redirect('/ekskul-tema');
    }

    /** Stylesheet tema (publik, dipakai semua halaman). Nilai berasal dari konstanta yang sudah divalidasi. */
    public function css(): void
    {
        $slug = ThemeService::current();
        $a = $_GET['a'] ?? '';
        $hasImage = is_string($a) && class_exists(AreaBgService::class) && isset(AreaBgService::AREAS[$a]) && AreaBgService::css($a) !== '';
        $css = $slug !== '' ? ThemeService::css($slug, $hasImage) : "/* tema tidak aktif */\n";

        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }
}
'@

$V_EkskulIndex = @'
<?php // NESTA-FASE31
$T    = \App\Services\ThemeService::class;
$keys = ['p', 'p2', 's', 'a', 'bg', 'ink', 'onbtn', 'ons', 'nav1', 'nav2', 'onnav', 'dark', 'glow'];
$cur  = $current !== '' ? ($themes[$current]['name'] ?? '') : '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/tema-admin.css')) ?>?v=31">

<div class="mb-3">
  <h2 class="h3 mb-1">Tema Ekstrakurikuler</h2>
  <p class="text-secondary mb-0">
    Pilih satu tema. Menu atas, tombol, kartu, halaman login, dashboard, halaman memilih, countdown, dan hasil
    otomatis memakai warna ekskul yang dipilih. Sistem voting dan data tidak berubah.
    Tema aktif: <strong><?= $cur !== '' ? e($cur) : 'belum ada (tampilan bawaan)' ?></strong>.
  </p>
</div>

<form method="post" action="<?= e(url('/ekskul-tema')) ?>" id="tm-form" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-3 mb-3">
    <div class="small text-secondary mb-2">Pratinjau tema yang sedang Anda pilih</div>
    <div id="tm-prev" class="tm-prev">
      <div class="tm-prev-nav">
        <span class="tm-prev-brand">NESTA E-VOTING</span>
        <span class="tm-prev-pills"><i></i><i></i><i></i></span>
        <span class="tm-prev-name" id="tm-prev-name">Pilih tema di bawah</span>
      </div>
      <div class="tm-prev-page">
        <div class="tm-prev-title">Selamat datang</div>
        <div class="tm-prev-panel">
          <div class="tm-prev-h">Pemilihan Contoh</div>
          <div class="tm-prev-bar"><span></span></div>
          <div class="tm-prev-btns">
            <span class="tm-b1">Tombol Utama</span>
            <span class="tm-b2">Tombol Sekunder</span>
            <span class="tm-chip">Aksen</span>
          </div>
        </div>
      </div>
    </div>
  </div>

  <div class="tm-grid">
    <?php foreach ($themes as $slug => $t): ?>
      <?php $v = $t['v']; ?>
      <div class="tm-item">
        <input class="tm-radio" type="radio" name="theme" id="th_<?= e($slug) ?>" value="<?= e($slug) ?>"<?= $current === $slug ? ' checked' : '' ?>>
        <label class="tm-card" for="th_<?= e($slug) ?>" data-name="<?= e($t['name']) ?>"<?php foreach ($keys as $k): ?> data-<?= $k ?>="<?= e($v[$k]) ?>"<?php endforeach; ?>>
          <span class="tm-banner" data-grad="<?= e($v['nav1'] . ',' . $v['nav2']) ?>">
            <span class="tm-ico" data-color="<?= e($v['onnav']) ?>"><?= $T::iconSvg($t['icons'][0], 24) ?></span>
            <span class="tm-nm" data-color="<?= e($v['onnav']) ?>"><?= e($t['name']) ?></span>
          </span>
          <span class="tm-body">
            <span class="tm-tag"><?= e($t['tag']) ?></span>
            <span class="tm-icons">
              <?php foreach (array_slice($t['icons'], 0, 4) as $ic): ?><span class="tm-mini" data-color="<?= e($v['link']) ?>"><?= $T::iconSvg($ic, 18) ?></span><?php endforeach; ?>
            </span>
            <span class="tm-sw">
              <i data-bg="<?= e($t['p']) ?>" title="Primary"></i><i data-bg="<?= e($t['s']) ?>" title="Secondary"></i><i data-bg="<?= e($t['a']) ?>" title="Accent"></i><i data-bg="<?= e($t['bg']) ?>" title="Background"></i>
            </span>
          </span>
          <?php if ($current === $slug): ?><span class="tm-on">Aktif</span><?php endif; ?>
        </label>
      </div>
    <?php endforeach; ?>
  </div>

  <div class="d-flex flex-wrap gap-2 mt-3">
    <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Tema</button>
    <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
  </div>
</form>

<?php if ($current !== ''): ?>
  <form method="post" action="<?= e(url('/ekskul-tema/reset')) ?>" class="mt-4"
        data-confirm="Nonaktifkan tema ekskul dan kembali ke tampilan bawaan?">
    <?= csrf_field() ?>
    <button type="submit" class="btn btn-sm btn-outline-danger">Nonaktifkan tema (kembali ke tampilan bawaan)</button>
  </form>
<?php endif; ?>

<p class="small text-secondary mt-3 mb-0">
  Font judul dimuat dari internet. Jika offline, dipakai font bawaan dan tampilan tetap rapi.
  Gambar latar dari menu "Latar Halaman" tetap dipakai dan hanya diberi lapisan warna lembut tema.
</p>
<script src="<?= e(url('/assets/js/tema-admin.js')) ?>?v=31"></script>
'@

# =====================================================================
#  CSS UMUM TEMA (ekskul.css) - memakai variabel --nt-* dari /tema.css
# =====================================================================

$A_EkskulCss = @'
/* NESTA-FASE31 - tema ekstrakurikuler. Warna datang dari /tema.css (variabel --nt-*).
   Dimuat PALING AKHIR di <head>. Tanpa style="" di HTML karena diblokir CSP.
   Singkatan di komentar:  NT = .app-body / .auth-body / .vote-body / .board-body
                           PN = panel (.glass .tile .bd-panel .bl-panel) */

html:root { --gold: var(--nt-glow); --gold2: var(--nt-glow2); color-scheme: light; }

/* ================= Dasar halaman ================= */
:is(.app-body, .auth-body, .vote-body, .board-body) { color: var(--nt-ink); text-shadow: none; }
:is(.app-body, .auth-body, .vote-body, .board-body) main { text-shadow: none; }

/* Lapisan lembut di atas gambar latar (nilai --nt-wash diatur /tema.css) */
body.app-body:not(.print-body):not(.stage-body)::before,
body.auth-body:not(.print-body):not(.stage-body)::before,
body.vote-body:not(.print-body):not(.stage-body)::before,
body.board-body:not(.print-body):not(.stage-body)::before { background: rgba(var(--nt-bg-rgb), var(--nt-wash)); }

/* ================= Panel / kartu ================= */
:is(.app-body, .auth-body, .vote-body, .board-body) :is(.glass, .tile, .bd-panel, .bl-panel) {
  background:
    linear-gradient(90deg, var(--nt-p), var(--nt-s)) top left / 100% 3px no-repeat,
    linear-gradient(160deg, rgba(var(--nt-panel2-rgb), .95), rgba(var(--nt-panel-rgb), .95));
  border-color: rgba(var(--nt-glow-rgb), .24);
  border-radius: var(--nt-r);
  color: #eef2fa;
  color-scheme: dark;
  box-shadow: 0 16px 38px rgba(var(--nt-dark-rgb), .32);
}
:is(.app-body, .auth-body, .vote-body, .board-body) .tile:hover,
:is(.app-body, .auth-body, .vote-body, .board-body) .tile:focus-visible {
  border-color: var(--nt-glow);
  box-shadow: 0 22px 46px rgba(var(--nt-dark-rgb), .45), 0 0 0 1px var(--nt-glow);
}

/* ================= Teks: di luar panel (terang) dan di dalam panel (gelap) ================= */
:is(.app-body, .auth-body, .vote-body, .board-body) :is(h1, h2, h3, h4, h5, h6, .h1, .h2, .h3, .h4, .h5, .h6) { color: var(--nt-ink); }
:is(.app-body, .auth-body, .vote-body, .board-body) :is(.glass, .tile, .bd-panel, .bl-panel, .modal-content) :is(h1, h2, h3, h4, h5, h6, .h1, .h2, .h3, .h4, .h5, .h6):not(.brand-title) { color: #f4f6fb; }

:is(.app-body, .auth-body, .vote-body, .board-body) :is(.text-secondary, .text-body-secondary, .text-muted) { color: var(--nt-muted) !important; }
:is(.app-body, .auth-body, .vote-body, .board-body) :is(.glass, .tile, .bd-panel, .bl-panel, .modal-content) :is(.text-secondary, .text-body-secondary, .text-muted) { color: #c3cee4 !important; }

/* Tautan */
:is(.app-body, .auth-body, .vote-body) main a:not(.btn):not(.btn-live-back):not(.tile):not(.stat-card):not(.stat-link):not(.el-item):not(.menu-link):not(.pend-chip):not(.nav-link):not(.alert-link) { color: var(--nt-link) !important; }
:is(.app-body, .auth-body, .vote-body) main :is(.glass, .tile, .bd-panel, .bl-panel, .modal-content) a:not(.btn):not(.btn-live-back):not(.tile):not(.stat-card):not(.stat-link):not(.el-item):not(.menu-link):not(.pend-chip):not(.nav-link):not(.alert-link) { color: var(--nt-glow) !important; }

.credential-box code { color: var(--nt-ink); }
:is(.app-body, .auth-body, .vote-body, .board-body) .app-foot { color: var(--nt-muted); text-shadow: none; }
.stage-body .app-foot { color: rgba(255, 255, 255, .7); }

/* ================= Menu atas (banner) ================= */
.app-body .navbar-nesta {
  background: linear-gradient(100deg, var(--nt-nav1), var(--nt-nav2));
  border-bottom: 3px solid var(--nt-a);
  box-shadow: 0 8px 22px rgba(var(--nt-dark-rgb), .28);
  -webkit-backdrop-filter: none; backdrop-filter: none;
}
.app-body .navbar-nesta .navbar-brand { color: var(--nt-onnav); }
.app-body .navbar-nesta .navbar-toggler { border-color: rgba(var(--nt-onnav-rgb), .5); }
.app-body .navbar-nesta .navbar-toggler-icon { filter: var(--nt-tfilter); }
.app-body .navbar-nesta .nav-ico { color: rgba(var(--nt-onnav-rgb), .84); border-radius: min(14px, calc(var(--nt-r) * .6)); }
.app-body .navbar-nesta .nav-ico:hover,
.app-body .navbar-nesta .nav-ico:focus-visible { background: rgba(var(--nt-onnav-rgb), .16); color: var(--nt-onnav); }
.app-body .navbar-nesta .nav-ico.active {
  background: rgba(var(--nt-onnav-rgb), .22); color: var(--nt-onnav);
  box-shadow: inset 0 -3px 0 var(--nt-a), 0 6px 14px rgba(0, 0, 0, .18);
}
.app-body .navbar-nesta .nav-ico::after { background: rgba(var(--nt-dark-rgb), .97); color: #fff; }
.app-body .navbar-nesta .user-name { color: var(--nt-onnav); }
.app-body .navbar-nesta .badge-role { background: rgba(var(--nt-onnav-rgb), .18); color: var(--nt-onnav); border-color: rgba(var(--nt-onnav-rgb), .45); }
.app-body .navbar-nesta .user-avatar { background: var(--nt-a); color: var(--nt-ona); box-shadow: 0 0 0 2px rgba(var(--nt-onnav-rgb), .5); }

:is(.app-body, .auth-body, .vote-body, .board-body) .badge-role { background: rgba(var(--nt-p-rgb), .14); color: var(--nt-link); border: 1px solid rgba(var(--nt-p-rgb), .45); }
:is(.app-body, .auth-body, .vote-body, .board-body) .brand-dot { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }

/* ================= Tombol ================= */
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-nesta {
  background: linear-gradient(135deg, var(--nt-p), var(--nt-p2)); color: var(--nt-onbtn); border: 0;
  border-radius: var(--nt-rb); box-shadow: 0 6px 16px rgba(var(--nt-p-rgb), .35); text-shadow: none;
}
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-nesta:hover,
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-nesta:focus-visible {
  color: var(--nt-onbtn); filter: brightness(1.1); box-shadow: 0 10px 22px rgba(var(--nt-p-rgb), .45);
}
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-outline-light {
  background: var(--nt-s); border: 1px solid var(--nt-sedge); color: var(--nt-ons); border-radius: var(--nt-rb);
}
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-outline-light:hover,
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-outline-light:focus-visible,
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-outline-light:active {
  background: var(--nt-sh); border-color: var(--nt-sedge); color: var(--nt-onsh);
}
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-live-back {
  background: linear-gradient(135deg, var(--nt-p), var(--nt-p2)); color: var(--nt-onbtn); border: 0; border-radius: var(--nt-rb);
}
:is(.app-body, .auth-body, .vote-body, .board-body) .btn-live-back:hover { color: var(--nt-onbtn); filter: brightness(1.1); }
:is(.app-body, .auth-body, .vote-body, .board-body) .form-control:focus,
:is(.app-body, .auth-body, .vote-body, .board-body) .form-select:focus {
  border-color: var(--nt-glow); box-shadow: 0 0 0 .2rem rgba(var(--nt-glow-rgb), .24);
}

/* ================= Judul dengan font tema ================= */
:is(.app-body, .auth-body, .vote-body, .board-body) :is(.dash-title, .tile-title, .brand-title, .live-title, .bl-title, .bl-cat-title, .bd-title, .cand-mname, .bd-cat-head h2, main h2.h3) {
  font-family: var(--nt-hf); text-transform: var(--nt-tt); letter-spacing: var(--nt-ls);
}
.stage-body :is(.stage-election, .count-num, .rv-election, .rv-bigtitle, .rv-cat) { font-family: var(--nt-hf); }
.app-body .dash-title { color: var(--nt-ink); }
.app-body .dash-title .grad {
  background: linear-gradient(90deg, var(--nt-link), var(--nt-link2));
  -webkit-background-clip: text; background-clip: text; color: transparent;
}
.app-body .dash-sub, .app-body .dash-date { color: var(--nt-muted); }

/* ================= Dashboard: kartu angka dan menu ================= */
.app-body .tone-blue, .app-body .tone-orange                  { --c1: var(--nt-p);  --c2: var(--nt-p2); --ico-on: var(--nt-onbtn); }
.app-body .tone-violet, .app-body .tone-rose, .app-body .tone-indigo { --c1: var(--nt-s);  --c2: var(--nt-sh); --ico-on: var(--nt-ons); }
.app-body .tone-teal, .app-body .tone-amber, .app-body .tone-emerald { --c1: var(--nt-a);  --c2: var(--nt-glow2); --ico-on: var(--nt-ona); }
.app-body .stat-ico, .app-body .tile-ico {
  color: var(--ico-on, #fff);
  box-shadow: 0 0 0 2px rgba(var(--nt-glow-rgb), .55), 0 8px 18px rgba(0, 0, 0, .35);
}
.app-body .stat-card::after { background: linear-gradient(var(--nt-glow), var(--nt-glow2)); }
.app-body a.stat-card:hover { border-color: var(--nt-glow); }
.app-body .tile:hover .tile-go { background: var(--nt-glow); color: var(--nt-dark); }
.app-body .tile::before { background: radial-gradient(circle, var(--nt-glow), transparent 70%); }
.app-body .live-card::after { background: linear-gradient(var(--nt-glow), var(--nt-glow2)); }
.app-body .steps li::before { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.app-body .side-link, .app-body a.mon-link, .app-body .stat-open, .app-body .res-kicker,
.app-body .el-item:hover .el-name { color: var(--nt-glow); }
.app-body .pend-chip.active { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.app-body .pend-chip:hover { border-color: var(--nt-glow); }
.app-body .ballot-no { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }

/* Batang progres */
.nt-progress-dummy { color: inherit; }
progress.pg::-webkit-progress-value, progress.monitor-progress::-webkit-progress-value, progress.pend-bar::-webkit-progress-value,
progress.bd-bar::-webkit-progress-value, progress.res-bar::-webkit-progress-value { background: linear-gradient(90deg, var(--nt-glow), var(--nt-glow2)); }
progress.pg::-moz-progress-bar, progress.monitor-progress::-moz-progress-bar, progress.pend-bar::-moz-progress-bar,
progress.bd-bar::-moz-progress-bar, progress.res-bar::-moz-progress-bar { background: var(--nt-glow); }

/* ================= Login ================= */
.auth-body .bg-orb { opacity: .30; }
.auth-body .orb-1 { background: var(--nt-p); }
.auth-body .orb-2 { background: var(--nt-s); }
.auth-body .orb-3 { background: var(--nt-a); }
.auth-body .brand-title {
  background-image: linear-gradient(90deg, #ffffff 0%, var(--nt-glow) 45%, var(--nt-glow2) 75%, #ffffff 100%);
  filter: drop-shadow(0 2px 12px rgba(var(--nt-glow-rgb), .45));
}
.auth-body .brand-school { color: #ffffff; }
.auth-body .brand-school::after { background: linear-gradient(90deg, var(--nt-p), var(--nt-glow)); }
.auth-body .brand-sub, .auth-body .brand-sub-s { color: var(--nt-glow2); }
.auth-body .brand-mark { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.auth-body .role-tabs { background: rgba(var(--nt-dark-rgb), .65); border-color: rgba(var(--nt-glow-rgb), .28); }
.auth-body .role-tab { color: #dbe4f5; }
.auth-body .role-tab.active { background: linear-gradient(135deg, var(--nt-p), var(--nt-p2)); color: var(--nt-onbtn); }
.auth-body .scan-frame { border-color: var(--nt-glow); }

/* ================= Halaman memilih ================= */
.vote-body .vote-top {
  background: linear-gradient(100deg, var(--nt-nav1), var(--nt-nav2)); color: var(--nt-onnav);
  border-bottom: 3px solid var(--nt-a); box-shadow: 0 8px 20px rgba(var(--nt-dark-rgb), .25);
}
.vote-body .vote-top .vote-tag { color: rgba(var(--nt-onnav-rgb), .85); }
.vote-body .cand-no, .vote-body .bl-dlg-no { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.vote-body .bl-send { background: linear-gradient(135deg, var(--nt-p), var(--nt-p2)); color: var(--nt-onbtn); border: 0; border-radius: var(--nt-rb); }
.vote-body .bl-send:hover, .vote-body .bl-send:focus-visible { color: var(--nt-onbtn); filter: brightness(1.1); }
.vote-body .bl-kicker, .vote-body .bl-dlg-cat { color: var(--nt-glow); }

/* ================= Dashboard Pemilihan (Kepala Sekolah) ================= */
.board-body .bd-kicker, .board-body .bd-role, .board-body .bd-dlg-cat, .board-body .bd-more, .board-body .bd-chip { color: var(--nt-glow); }
.board-body .bd-timer-time { background: linear-gradient(135deg, var(--nt-glow), var(--nt-glow2)); -webkit-background-clip: text; background-clip: text; color: transparent; }
.board-body .bd-no, .board-body .bd-no-static { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.board-body .bd-ring-fg { stroke: var(--nt-glow); }
.board-body .bd-card:hover, .board-body .bd-card:focus-visible, .board-body .bd-cand:hover, .board-body .bd-cand:focus-visible { border-color: var(--nt-glow); }
.board-body progress.bd-bar::-webkit-progress-value { background: linear-gradient(90deg, var(--nt-glow), var(--nt-glow2)); }

/* ================= Layar upacara dan perhitungan (gelap dramatis) ================= */
.stage-body .stage-bg {
  background: radial-gradient(circle at 50% 35%, rgba(var(--nt-p-rgb), .5), transparent 55%),
              radial-gradient(circle at 85% 95%, rgba(var(--nt-s-rgb), .38), transparent 45%);
}
.stage-body .rv-bg {
  background: radial-gradient(circle at 50% 30%, rgba(var(--nt-p-rgb), .5), transparent 55%),
              radial-gradient(circle at 85% 95%, rgba(var(--nt-glow-rgb), .24), transparent 45%), var(--nt-dark);
}
.stage-body .stage-kicker, .stage-body .count-label, .stage-body .stage-state.scanning, .stage-body .hx-pct small { color: var(--nt-glow); }
.stage-body .count-num { background: linear-gradient(135deg, var(--nt-glow), var(--nt-glow2)); -webkit-background-clip: text; background-clip: text; color: transparent; }
.stage-body .lock-ring { border-color: var(--nt-glow); background: rgba(var(--nt-glow-rgb), .1); }
.stage-body .lock-svg { stroke: var(--nt-glow); }
.stage-body .hx-ring, .stage-body .hx-circuit { stroke: var(--nt-glow); }
.stage-body .hx-node, .stage-body .hx-dot { fill: var(--nt-glow2); }
.stage-body .scan-line, .stage-body .hx-line { background: linear-gradient(90deg, transparent, var(--nt-glow), transparent); }
.stage-body progress.hx-prog::-webkit-progress-value { background: linear-gradient(90deg, var(--nt-glow), var(--nt-glow2)); }
.stage-body .pin-input:focus { border-color: var(--nt-glow); box-shadow: 0 0 0 .2rem rgba(var(--nt-glow-rgb), .25); }
.stage-body .rv-c-no { background: linear-gradient(135deg, var(--nt-p), var(--nt-s)); color: var(--nt-onps); }
.stage-body .btn-nesta { background: linear-gradient(135deg, var(--nt-p), var(--nt-p2)); color: var(--nt-onbtn); border: 0; }

@media print {
  body::before, body::after { display: none !important; }
}
'@

$A_TemaAdminCss = @'
/* NESTA-FASE31 - halaman pilih tema. Warna diisi tema-admin.js lewat CSSOM (CSP melarang style="" di HTML). */
.tm-grid { display: grid; gap: 14px; grid-template-columns: repeat(auto-fill, minmax(230px, 1fr)); }
.tm-item { position: relative; }
.tm-radio { position: absolute; opacity: 0; width: 1px; height: 1px; }
.tm-card {
  position: relative; display: flex; flex-direction: column; height: 100%; margin: 0; cursor: pointer; overflow: hidden;
  border-radius: 18px; border: 2px solid rgba(255, 255, 255, .16); background: rgba(8, 12, 28, .72);
  transition: transform .18s ease, border-color .18s ease, box-shadow .18s ease;
}
.tm-card:hover { transform: translateY(-3px); border-color: rgba(255, 255, 255, .55); }
.tm-radio:checked + .tm-card { border-color: #34d399; box-shadow: 0 0 0 4px rgba(52, 211, 153, .28); }
.tm-radio:focus-visible + .tm-card { outline: 3px solid #38bdf8; outline-offset: 2px; }
.tm-banner { display: flex; align-items: center; gap: 10px; padding: 16px 14px; min-height: 70px; }
.tm-ico { display: grid; place-items: center; width: 40px; height: 40px; border-radius: 12px; background: rgba(255, 255, 255, .2); }
.tm-svg { display: block; }
.tm-nm { font-weight: 800; font-size: 1.05rem; line-height: 1.15; }
.tm-body { display: flex; flex-direction: column; gap: 9px; padding: 11px 14px 14px; }
.tm-tag { font-size: .78rem; color: #cbd5e1; }
.tm-icons { display: flex; gap: 8px; }
.tm-mini { display: grid; place-items: center; width: 28px; height: 28px; border-radius: 8px; background: rgba(255, 255, 255, .92); }
.tm-sw { display: flex; gap: 6px; }
.tm-sw i { display: block; width: 28px; height: 28px; border-radius: 8px; border: 1px solid rgba(255, 255, 255, .4); }
.tm-on {
  position: absolute; top: 10px; right: 10px; padding: 2px 10px; border-radius: 99px; font-size: .7rem; font-weight: 700;
  color: #052e1b; background: #34d399;
}

.tm-prev { overflow: hidden; border-radius: 18px; border: 1px solid rgba(255, 255, 255, .25); background: var(--pv-bg, #f1f5f9); }
.tm-prev-nav {
  display: flex; align-items: center; gap: 14px; padding: 10px 16px; font-weight: 800; letter-spacing: .06em;
  background: linear-gradient(100deg, var(--pv-nav1, #334155), var(--pv-nav2, #334155)); color: var(--pv-onnav, #fff);
  border-bottom: 3px solid var(--pv-a, #94a3b8);
}
.tm-prev-pills i { display: inline-block; width: 22px; height: 22px; margin-left: 6px; border-radius: 7px; background: currentColor; opacity: .32; }
.tm-prev-name { margin-left: auto; font-size: .85rem; font-weight: 700; }
.tm-prev-page { padding: 16px; }
.tm-prev-title { margin-bottom: 10px; font-size: 1.4rem; font-weight: 800; color: var(--pv-ink, #0f172a); }
.tm-prev-panel { padding: 14px 16px; border-radius: 16px; background: var(--pv-dark, #0f172a); border-top: 3px solid var(--pv-p, #64748b); color: #eef2fa; }
.tm-prev-h { margin-bottom: 8px; font-weight: 700; color: var(--pv-glow, #7dd3fc); }
.tm-prev-bar { height: 10px; border-radius: 99px; background: rgba(255, 255, 255, .14); overflow: hidden; }
.tm-prev-bar span { display: block; width: 62%; height: 100%; background: linear-gradient(90deg, var(--pv-glow, #7dd3fc), var(--pv-a, #94a3b8)); }
.tm-prev-btns { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 12px; }
.tm-b1, .tm-b2, .tm-chip { padding: 6px 14px; border-radius: 10px; font-size: .82rem; font-weight: 700; }
.tm-b1 { background: linear-gradient(135deg, var(--pv-p, #475569), var(--pv-p2, #475569)); color: var(--pv-onbtn, #fff); }
.tm-b2 { background: var(--pv-s, #64748b); color: var(--pv-ons, #fff); border: 1px solid rgba(255, 255, 255, .3); }
.tm-chip { background: var(--pv-a, #94a3b8); color: var(--pv-dark, #0f172a); }
@media (prefers-reduced-motion: reduce) { .tm-card { transition: none; } .tm-card:hover { transform: none; } }
'@

$A_TemaAdminJs = @'
// NESTA-FASE31 - mewarnai kartu tema dan pratinjau (lewat CSSOM karena CSP melarang atribut style).
document.addEventListener('DOMContentLoaded', function () {
  document.querySelectorAll('[data-bg]').forEach(function (el) { el.style.backgroundColor = el.getAttribute('data-bg'); });
  document.querySelectorAll('[data-color]').forEach(function (el) { el.style.color = el.getAttribute('data-color'); });
  document.querySelectorAll('[data-grad]').forEach(function (el) {
    var g = el.getAttribute('data-grad').split(',');
    el.style.background = 'linear-gradient(110deg, ' + g[0] + ', ' + (g[1] || g[0]) + ')';
  });

  var prev = document.getElementById('tm-prev');
  var nameEl = document.getElementById('tm-prev-name');
  var keys = ['p', 'p2', 's', 'a', 'bg', 'ink', 'onbtn', 'ons', 'nav1', 'nav2', 'onnav', 'dark', 'glow'];
  if (!prev) { return; }

  function apply(card) {
    if (!card) { return; }
    keys.forEach(function (k) { prev.style.setProperty('--pv-' + k, card.getAttribute('data-' + k)); });
    if (nameEl) { nameEl.textContent = card.getAttribute('data-name') || ''; }
  }
  function current() {
    var r = document.querySelector('.tm-radio:checked');
    return r ? document.querySelector('label[for="' + r.id + '"]') : null;
  }

  apply(current());
  var form = document.getElementById('tm-form');
  if (form) { form.addEventListener('change', function () { apply(current()); }); }
});
'@

# =====================================================================
#  UJI (dijalankan lewat PHP)
# =====================================================================

$T_Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $a   = App\Services\ThemeService::audit();
    $css = '';
    foreach (array_keys(App\Services\ThemeService::THEMES) as $k) {
        $css .= App\Services\ThemeService::css($k, false) . App\Services\ThemeService::css($k, true);
    }
    echo json_encode(['n' => count($a), 'audit' => $a, 'len' => strlen($css)]);
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# 1. BrandService::head() memuat tema
$P_HeadOld = @'
        return $h;
    }

    /** Logo kecil di bar atas
'@
$P_HeadNew = @'
        $h .= \App\Services\ThemeService::links();
        return $h;
    }

    /** Logo kecil di bar atas
'@
$P_HeadOld = $P_HeadOld.TrimEnd("`r","`n")
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")

# 2. Rute
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew   = "`n`n    // ---- Fase 31: tema ekstrakurikuler ----`n" +
                 "    ['GET',  '/tema.css',            'ThemeController@css',   []],`n" +
                 "    ['GET',  '/ekskul-tema',         'ThemeController@index', ['auth', 'role:super_admin']],`n" +
                 "    ['POST', '/ekskul-tema',         'ThemeController@save',  ['auth', 'role:super_admin', 'csrf']],`n" +
                 "    ['POST', '/ekskul-tema/reset',   'ThemeController@reset', ['auth', 'role:super_admin', 'csrf']],`n" +
                 "];`n"

# 3. Ikon palet
$P_IconRegex = "'back'\s+=>\s+'" + [regex]::Escape('<line x1="19" y1="12" x2="5" y2="12"/><polyline points="12 19 5 12 12 5"/>') + "',"
$P_IconNew = @'
'back'       => '<line x1="19" y1="12" x2="5" y2="12"/><polyline points="12 19 5 12 12 5"/>',
        'palette'    => '<circle cx="13.5" cy="6.5" r=".5"/><circle cx="17.5" cy="10.5" r=".5"/><circle cx="8.5" cy="7.5" r=".5"/><circle cx="6.5" cy="12.5" r=".5"/><path d="M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c.926 0 1.648-.746 1.648-1.688 0-.437-.18-.835-.437-1.125-.29-.289-.438-.652-.438-1.125a1.64 1.64 0 0 1 1.668-1.668h1.996c3.051 0 5.555-2.503 5.555-5.554C21.965 6.012 17.461 2 12 2z"/>',
'@
$P_IconNew = $P_IconNew.TrimEnd("`r","`n")

# 4. Menu navigasi
$P_NavRegex = "\['/backgrounds',\s+'Latar Halaman',\s+'image',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/ekskul-tema',     'Tema Ekskul',          'palette',    ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 5. Kartu dashboard Super Admin
$P_DashRegex = "'/backgrounds',\s*'indigo'\],"
$P_DashNew = @'
'/backgrounds', 'indigo'],
        ['palette',    'Tema Ekskul',    'Pilih tema warna sesuai ekstrakurikuler (16 pilihan).',          '/ekskul-tema', 'violet'],
'@
$P_DashNew = $P_DashNew.TrimEnd("`r","`n")

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 31  |  Sistem Tema Warna 16 Ekstrakurikuler' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 70)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Services\BrandService.php','app\Services\SettingService.php','app\Services\AuditService.php','app\Helpers\Input.php','app\Helpers\Icon.php','app\Views\layouts\main.php','app\Views\dashboard\index.php','public\assets\css\dash.css','public\assets\css\readable.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need + '. Pastikan Fase 02 sampai 30 sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji kontras dilewati.' }
    Say-Info 'Fase ini TIDAK mengubah database dan TIDAK menyentuh sistem voting.'

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder'
    foreach ($d in @('app/Services','app/Controllers','app/Views/ekskul','public/assets/css','public/assets/js','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file baru'
    Write-Full 'app/Services/ThemeService.php'       $F_ThemeService     'PUSAT KONFIGURASI: 16 palet, ikon, doodle, font, perhitungan kontras'
    Write-Full 'app/Controllers/ThemeController.php' $F_ThemeController  'Halaman pilih tema (Super Admin) dan penyaji /tema.css'
    Write-Full 'app/Views/ekskul/index.php'          $V_EkskulIndex      'Halaman menu Tema Ekskul: 16 kartu dan pratinjau langsung'
    Write-Full 'public/assets/css/ekskul.css'        $A_EkskulCss        'Aturan tampilan umum tema (menu, tombol, kartu, login, voting, countdown, hasil)'
    Write-Full 'public/assets/css/tema-admin.css'    $A_TemaAdminCss     'Gaya halaman pilih tema'
    Write-Full 'public/assets/js/tema-admin.js'      $A_TemaAdminJs      'Pewarnaan kartu dan pratinjau'

    # ---------------- 4 ----------------
    Show-Step 4 'Menambal file yang sudah ada (perubahan kecil)'
    Patch-File 'app/Services/BrandService.php'   $P_HeadOld $P_HeadNew 'Method head(): memuat tema ekskul di semua halaman' -Guard 'ThemeService::links'
    Patch-File 'routes/web.php'                  $P_RoutesRegex $P_RoutesNew 'Ditambah 4 rute: /tema.css, /ekskul-tema (+ simpan, reset)' -Regex -Guard 'ThemeController@css'
    Patch-File 'app/Helpers/Icon.php'            $P_IconRegex $P_IconNew 'Ditambah ikon palette' -Regex -Guard "'palette'"
    Patch-File 'app/Views/layouts/main.php'      $P_NavRegex $P_NavNew 'Menu "Tema Ekskul" untuk Super Admin' -Regex -Guard "'/ekskul-tema'"
    Patch-File 'app/Views/dashboard/index.php'   $P_DashRegex $P_DashNew 'Kartu "Tema Ekskul" di dashboard Super Admin' -Regex -Guard "'/ekskul-tema'"
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # ---------------- 5 ----------------
    Show-Step 5 'Memeriksa sintaks PHP dan kontras warna 16 tema'
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $lintFail = 0
        foreach ($f in @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)) {
            $r = Invoke-Native $php @('-l', $f)
            $short = $f.Substring($ProjectRoot.Length + 1)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $short) -ForegroundColor Green }
            else { $lintFail++; Say-Fail $short; Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($lintFail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' }
        else { Say-Warn ("$lintFail file PHP memiliki kesalahan sintaks. Kirim pesan di atas ke saya.") }

        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase31test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        $out = $r.Output.Trim()
        if ($out.StartsWith('{')) {
            try {
                $j = $out | ConvertFrom-Json
                Say-Ok ('Pembuat CSS tema berjalan untuk ' + $j.n + ' tema')
                Write-Host '      Kontras terendah tiap tema (batas nyaman >= 4.5; teks besar >= 3):' -ForegroundColor Gray
                foreach ($prop in $j.audit.PSObject.Properties) {
                    $it = $prop.Value
                    $line = ('      {0,-22} {1,5}   ({2})' -f $it.name, $it.min, $it.worst)
                    if ([double]$it.min -ge 4.5) { Write-Host $line -ForegroundColor Green }
                    elseif ([double]$it.min -ge 3.0) { Write-Host $line -ForegroundColor Yellow }
                    else { Write-Host $line -ForegroundColor Red; [void]$script:Warnings.Add('Kontras rendah pada tema ' + $it.name + ' (' + $it.worst + '): ' + $it.min + '. Kirim tangkapan layarnya ke saya.') }
                }
            } catch { Say-Warn ('Hasil uji tidak dapat dibaca: ' + $out) }
        }
        else { Say-Warn ('Uji ThemeService gagal. Pesan: ' + $out) }
    }

    # ---------------- 6 ----------------
    Show-Step 6 'Uji cepat lewat Apache dan ringkasan'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        $c = Get-HttpStatus ($baseUrl + '/tema.css')
        if ($c -eq 200) { Say-Ok '/tema.css dapat dimuat (200)' } else { Say-Warn ('/tema.css memberi kode ' + $c) }
        $c = Get-HttpStatus ($baseUrl + '/ekskul-tema')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/ekskul-tema terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/ekskul-tema memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        foreach ($a in @('/assets/css/ekskul.css','/assets/css/tema-admin.css','/assets/js/tema-admin.js')) {
            $c = Get-HttpStatus ($baseUrl + $a)
            if ($c -eq 200) { Say-Ok ($a + ' dapat dimuat') } else { Say-Warn ($a + ' memberi kode ' + $c) }
        }
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    Write-Host ''
    foreach ($grp in @(@('DITAMBAL','FILE LAMA YANG DITAMBAL (hanya bagian kecil):','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
        $items = @($script:Changes | Where-Object { $_.Kind -eq $grp[0] })
        if ($items.Count -gt 0) {
            Write-Host ('  ' + $grp[1]) -ForegroundColor $grp[2]
            foreach ($c in $items) {
                Write-Host ('   ' + $grp[3] + ' ' + $c.Rel) -ForegroundColor $grp[2]
                Write-Host ('       ' + $c.Note) -ForegroundColor Gray
            }
            Write-Host ''
        }
    }
    Show-Box @(
        'FASE 31 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Cara memakai:',
        '  1. Login sebagai Super Admin.',
        '  2. Klik ikon PALET di bar atas (menu "Tema Ekskul").',
        '  3. Pilih satu dari 16 kartu, lihat pratinjau, klik "Simpan Tema".',
        '  4. Tekan Ctrl+F5. Login, dashboard, voting, countdown, hasil ikut berubah.',
        '',
        'Mengubah warna / menambah tema: app\Services\ThemeService.php (bagian THEMES).',
        'Sebelum memilih tema, tampilan tetap seperti semula.'
    ) 'Green'

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    Write-Host ''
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
