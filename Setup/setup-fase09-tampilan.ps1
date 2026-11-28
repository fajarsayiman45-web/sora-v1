<#
.SYNOPSIS
    NESTA E-VOTING - Fase 09: Tampilan, Identitas, Berita Acara, dan Panduan Akses Online

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 08:
      - Menu "Tampilan" (Super Admin): logo aplikasi, logo sekolah, tagline, nama sekolah,
        kota, nama Kepala Sekolah, nama Ketua Panitia
      - Latar halaman agar tidak bosan: 7 tema siap pakai, ganti otomatis tiap hari,
        atau unggah gambar sendiri (dengan pengatur kegelapan lapisan)
      - Footer "(c) NESTA E-VOTING Developed by FS" di semua halaman (dan di PDF laporan)
      - Logo sekolah/aplikasi di kop laporan PDF
      - BERITA ACARA pemilihan (PDF) di menu Laporan, tersedia setelah pemilihan ditutup
        (perolehan suara hanya dimuat jika hasil sudah dibuka Kepala Sekolah)
      - Penyesuaian kunci baris voting agar juga jalan di MariaDB (hosting biasa)
      - PANDUAN-AKSES-ONLINE.md: akses dari perangkat lain (Wi-Fi, tunnel, hosting)

    TIDAK ADA perubahan struktur database (memakai tabel system_settings dari Fase 01).
    File lama yang diubah dicadangkan dulu ke storage\cache\backup-fase09-...
    Aman dijalankan berulang kali.
    PENTING: JANGAN jalankan ulang skrip fase sebelumnya setelah ini.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase09-tampilan.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$DbUser      = 'root',
    [string]$DbPass      = '',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$NoAnimation,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 09' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames    = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null

# =====================================================================
#  TAMPILAN
# =====================================================================
function Pause-Ms { param([int]$Ms) if (-not $NoAnimation) { Start-Sleep -Milliseconds $Ms } }
function Write-Typing { param([string]$Text,[ConsoleColor]$Color='White',[int]$Delay=12)
    foreach ($c in $Text.ToCharArray()) { Write-Host $c -NoNewline -ForegroundColor $Color; Pause-Ms $Delay }
    Write-Host ''
}
function Say-Ok   { param([string]$T) Write-Host '  [+] ' -NoNewline -ForegroundColor Green;  Write-Host $T }
function Say-Warn { param([string]$T) Write-Host '  [!] ' -NoNewline -ForegroundColor Yellow; Write-Host $T -ForegroundColor Yellow; [void]$script:Warnings.Add($T) }
function Say-Fail { param([string]$T) Write-Host '  [x] ' -NoNewline -ForegroundColor Red;    Write-Host $T -ForegroundColor Red }
function Say-Info { param([string]$T) Write-Host '  [i] ' -NoNewline -ForegroundColor Cyan;   Write-Host $T -ForegroundColor Gray }

function Show-Banner {
    Clear-Host
    $rows = @(
        ' _   _  _____  ____   _____     _    ',
        '| \ | || ____|/ ___| |_   _|   / \   ',
        '|  \| ||  _|  \___ \   | |    / _ \  ',
        '| |\  || |___  ___) |  | |   / ___ \ ',
        '|_| \_||_____||____/   |_|  /_/   \_\'
    )
    $colors = @('Cyan','Cyan','Blue','Magenta','Magenta')
    Write-Host ''
    for ($i = 0; $i -lt $rows.Count; $i++) { Write-Host ('    ' + $rows[$i]) -ForegroundColor $colors[$i]; Pause-Ms 90 }
    Write-Host ''
    Write-Host '    ' -NoNewline
    Write-Typing 'FASE 09  |  Tampilan, Berita Acara, Akses Online' 'White' 14
    Write-Host ('    ' + ('=' * 52)) -ForegroundColor DarkGray
    Write-Host ''
}
function Draw-Bar { param([int]$Percent,[string]$Label='')
    $w = 30; $f = [int][math]::Floor($w * $Percent / 100)
    Write-Host "`r  [" -NoNewline -ForegroundColor DarkGray
    Write-Host ($BLOCK * $f) -NoNewline -ForegroundColor Cyan
    Write-Host ($SHADE * ($w - $f)) -NoNewline -ForegroundColor DarkGray
    Write-Host ('] {0,3}%  {1}' -f $Percent, $Label.PadRight(40)) -NoNewline -ForegroundColor White
}
function Move-Bar { param([int]$From,[int]$To,[string]$Label='')
    for ($p = $From; $p -lt $To; $p += 2) { Draw-Bar $p $Label; Pause-Ms 10 }
    Draw-Bar $To $Label; Write-Host ''
}
function Show-Step { param([int]$N,[string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}
function Show-Spin { param([string]$Text,[int]$Ms=700)
    if ($NoAnimation) { return }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($sw.ElapsedMilliseconds -lt $Ms) {
        Write-Host ("`r  {0} {1}   " -f $script:Frames[$i % $script:Frames.Count], $Text) -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds 80; $i++
    }
    Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline
}
function Show-Box { param([string[]]$Lines,[ConsoleColor]$Color='Green')
    $w = ($Lines | Measure-Object -Property Length -Maximum).Maximum + 4
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
    foreach ($l in $Lines) { Write-Host ('  |  ' + $l.PadRight($w - 2) + '|') -ForegroundColor $Color }
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
}

# =====================================================================
#  FUNGSI BANTU
# =====================================================================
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
function Mysql-Scalar { param([string]$Sql)
    $r = Invoke-Native $mysql ($my + @('-N','-B','-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
    return $r.Output.Trim()
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase09-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isStub = ($old -match 'Dibuat otomatis oleh installer')
        $isMine = ($old -match 'NESTA-FASE0[2-9]')
        if (-not ($isStub -or $isMine -or $Force)) {
            Write-Host ('  [=] {0}  (sudah Anda ubah sendiri, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak diganti. Gunakan -Force jika ingin diganti (file lama dicadangkan).")
            return
        }
        if (($old -replace "`r`n", "`n") -eq $c) {
            Write-Host ('  [=] {0}  (sudah sama)' -f $Rel) -ForegroundColor DarkGray
            [void]$script:Written.Add($full); return
        }
        if (-not $isStub) { Backup-ProjectFile $full $Rel }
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
    Pause-Ms 18
}

function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch 'NESTA-FASE0[2-9]') -and -not $Force) {
        Say-Warn ($Rel + ' sudah Anda ubah sendiri, tidak ditambal. Gunakan -Force untuk memaksa.'); return
    }
    $text = $raw -replace "`r`n", "`n"
    $oldN = $Old -replace "`r`n", "`n"
    $newN = $New -replace "`r`n", "`n"
    if ($text.Contains($newN)) {
        Write-Host ('  [=] {0}  (tambalan sudah terpasang)' -f $Rel) -ForegroundColor DarkGray
        [void]$script:Written.Add($full); return
    }
    if ($Regex) {
        $ms = [regex]::Matches($text, $oldN)
        if ($ms.Count -ne 1) { Say-Warn ($Rel + ': bagian yang akan diganti ditemukan ' + $ms.Count + ' kali (harus 1). Dilewati, kirim pesan ini ke saya.'); return }
        $m = $ms[0]
        $text = $text.Substring(0, $m.Index) + $newN + $text.Substring($m.Index + $m.Length)
    }
    else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn ($Rel + ': bagian yang akan diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya.'); return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('  [~] {0}  (DITAMBAL)' -f $Rel) -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
    Pause-Ms 18
}

# =====================================================================
#  SERVICE
# =====================================================================

$F_BrandService = @'
<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Services;

/**
 * Identitas dan tampilan: logo aplikasi, logo sekolah, tagline, latar halaman, footer.
 * Nilai disimpan di tabel system_settings. Berkas gambar disimpan lewat CardAssetService
 * (storage/uploads/cards) dan disajikan lewat rute publik /brand/{nama}.
 */
final class BrandService
{
    public const FOOTER = 'NESTA E-VOTING Developed by FS';

    /** kunci => [nama tampil, nilai CSS "background"]. Semua gelap agar tulisan tetap terbaca. */
    public const PRESETS = [
        'ocean'    => ['Samudra (bawaan)',   'linear-gradient(160deg, #0b1020, #14213d)'],
        'aurora'   => ['Aurora',             'radial-gradient(circle at 15% 20%, rgba(52,211,153,.28), transparent 45%), radial-gradient(circle at 85% 80%, rgba(167,139,250,.30), transparent 45%), linear-gradient(160deg, #07101f, #0d1b33)'],
        'dusk'     => ['Senja Ungu',         'linear-gradient(160deg, #1a0b2e, #3b1d5a 60%, #12304a)'],
        'forest'   => ['Hutan',              'linear-gradient(160deg, #04140f, #0f3b2e)'],
        'sunset'   => ['Matahari Terbenam',  'linear-gradient(160deg, #1f0a14, #5a1e2f 55%, #7a3b12)'],
        'midnight' => ['Tengah Malam',       'radial-gradient(circle at 20% 10%, rgba(30,58,138,.45), transparent 45%), linear-gradient(160deg, #050816, #0b1020)'],
        'graphite' => ['Grafit',             'linear-gradient(160deg, #0e1116, #1b212b)'],
    ];

    private const MAP = [
        'tagline'         => 'brand_tagline',
        'logo_app'        => 'brand_logo_app',
        'logo_school'     => 'brand_logo_school',
        'bg_mode'         => 'brand_bg_mode',
        'bg_preset'       => 'brand_bg_preset',
        'bg_image'        => 'brand_bg_image',
        'bg_overlay'      => 'brand_bg_overlay',
        'school_name'     => 'school_name',
        'school_city'     => 'school_city',
        'principal_name'  => 'principal_name',
        'committee_chair' => 'committee_chair',
    ];

    private static ?array $cache = null;

    public static function all(): array
    {
        if (self::$cache !== null) {
            return self::$cache;
        }
        $d = array_fill_keys(array_keys(self::MAP), '');
        $d['bg_mode']    = 'preset';
        $d['bg_preset']  = 'ocean';
        $d['bg_overlay'] = '45';

        try {
            $keys = array_values(self::MAP);
            $in   = implode(',', array_fill(0, count($keys), '?'));
            $st   = db()->prepare("SELECT setting_key, setting_value FROM system_settings WHERE setting_key IN ({$in})");
            $st->execute($keys);
            $rev = array_flip(self::MAP);
            foreach ($st->fetchAll() as $r) {
                $k = $rev[$r['setting_key']] ?? null;
                if ($k !== null && $r['setting_value'] !== null) {
                    $d[$k] = (string) $r['setting_value'];
                }
            }
        } catch (\Throwable $e) {
            error_log('[brand] ' . $e->getMessage());
        }

        if (!in_array($d['bg_mode'], ['preset', 'rotate', 'image'], true)) {
            $d['bg_mode'] = 'preset';
        }
        if (!isset(self::PRESETS[$d['bg_preset']])) {
            $d['bg_preset'] = 'ocean';
        }
        $o = ctype_digit($d['bg_overlay']) ? (int) $d['bg_overlay'] : 45;
        $d['bg_overlay'] = (string) min(80, $o);
        foreach (['logo_app', 'logo_school', 'bg_image'] as $f) {
            if ($d[$f] !== '' && !CardAssetService::isValidName($d[$f])) {
                $d[$f] = '';
            }
        }
        return self::$cache = $d;
    }

    /** @param array<string,string> $values kunci pendek (lihat MAP) => nilai */
    public static function save(array $values): void
    {
        foreach ($values as $k => $v) {
            if (isset(self::MAP[$k])) {
                SettingService::set(self::MAP[$k], (string) $v);
            }
        }
        self::$cache = null;
    }

    public static function tagline(string $fallback = ''): string
    {
        $t = trim(self::all()['tagline']);
        return $t !== '' ? $t : $fallback;
    }

    /** Alamat gambar (logo_app, logo_school, bg_image) atau null jika belum ada / berkas hilang. */
    public static function fileUrl(string $key): ?string
    {
        $n = self::all()[$key] ?? '';
        if ($n === '' || !is_file(CardAssetService::path($n))) {
            return null;
        }
        return url('/brand/' . $n);
    }

    /** Hanya berkas yang sedang dipakai yang boleh disajikan ke publik. */
    public static function isCurrentFile(string $name): bool
    {
        $a = self::all();
        return $name !== '' && in_array($name, [$a['logo_app'], $a['logo_school'], $a['bg_image']], true);
    }

    // ------------------------------------------------------------------
    //  Latar
    // ------------------------------------------------------------------

    public static function activePreset(): string
    {
        $b = self::all();
        if ($b['bg_mode'] === 'rotate') {
            $keys = array_keys(self::PRESETS);
            return $keys[((int) date('z') + (int) date('Y')) % count($keys)];
        }
        return $b['bg_preset'];
    }

    public static function version(): string
    {
        $b = self::all();
        return substr(md5((string) json_encode([
            $b['bg_mode'], $b['bg_preset'], $b['bg_image'], $b['bg_overlay'],
            $b['bg_mode'] === 'rotate' ? date('Ymd') : '',
        ])), 0, 8);
    }

    public static function themeCss(): string
    {
        $b   = self::all();
        $css = '';
        foreach (self::PRESETS as $k => $p) {
            $css .= '.bgp-' . $k . '{background:' . $p[1] . ";}\n";
        }
        $img = $b['bg_mode'] === 'image' ? self::fileUrl('bg_image') : null;
        if ($img !== null) {
            $img = (string) preg_replace('/[^A-Za-z0-9._~\/:\-]/', '', $img);
            $a   = round(((int) $b['bg_overlay']) / 100, 2);
            $css .= "body{background-image:linear-gradient(rgba(5,8,22,{$a}),rgba(5,8,22,{$a})),url('{$img}');"
                . "background-size:cover;background-position:center;background-repeat:no-repeat;background-attachment:fixed;}\n";
        } else {
            $css .= 'body{background:' . self::PRESETS[self::activePreset()][1] . ";background-attachment:fixed;}\n";
        }
        return $css;
    }

    // ------------------------------------------------------------------
    //  Potongan HTML untuk layout dan tampilan
    // ------------------------------------------------------------------

    public static function head(bool $theme = true): string
    {
        $h = '<link href="' . e(url('/assets/css/brand.css')) . '" rel="stylesheet">' . "\n";
        if ($theme) {
            $h .= '<link href="' . e(url('/theme.css')) . '?v=' . e(self::version()) . '" rel="stylesheet">' . "\n";
        }
        return $h;
    }

    /** Logo kecil di bar atas: logo sekolah (jika ada) + logo aplikasi (atau kotak "N"). */
    public static function navMarks(): string
    {
        $h = '';
        $s = self::fileUrl('logo_school');
        if ($s !== null) {
            $h .= '<img class="brand-logo-img" src="' . e($s) . '" alt="Logo sekolah"> ';
        }
        $a = self::fileUrl('logo_app');
        if ($a !== null) {
            return $h . '<img class="brand-logo-img" src="' . e($a) . '" alt="Logo aplikasi">';
        }
        return $h . '<span class="brand-dot">N</span>';
    }

    /** Logo besar di halaman login. */
    public static function logoRow(): string
    {
        $h = '<div class="brand-logos">';
        $s = self::fileUrl('logo_school');
        if ($s !== null) {
            $h .= '<img class="brand-logo-lg" src="' . e($s) . '" alt="Logo sekolah">';
        }
        $a = self::fileUrl('logo_app');
        $h .= $a !== null
            ? '<img class="brand-logo-lg" src="' . e($a) . '" alt="Logo aplikasi">'
            : '<div class="brand-mark">N</div>';
        return $h . '</div>';
    }

    /** Teks di bawah judul halaman login. */
    public static function loginSub(): string
    {
        $b = self::all();
        $h = '';
        if (trim($b['school_name']) !== '') {
            $h .= '<p class="brand-school">' . e($b['school_name']) . '</p>';
        }
        $t = trim($b['tagline']);
        if ($t === '') {
            return $h . '<p class="brand-sub">Panel Administrator</p>';
        }
        return $h . '<p class="brand-sub">' . e($t) . '</p><p class="brand-sub brand-sub-s">Panel Administrator</p>';
    }

    /** Tagline kecil di bawah judul halaman memilih. */
    public static function voteTag(): string
    {
        $t = trim(self::all()['tagline']);
        return $t === '' ? '' : '<span class="vote-tag">' . e($t) . '</span>';
    }

    /** @param string $variant page | card | fixed */
    public static function footer(string $variant = 'page'): string
    {
        return '<footer class="app-foot app-foot-' . e($variant) . '">&copy; ' . e(self::FOOTER) . '</footer>';
    }

    /** Logo untuk kop PDF (data URI, tanpa akses jaringan). */
    public static function pdfLogos(int $height = 44): string
    {
        $out = '';
        foreach (['logo_school', 'logo_app'] as $k) {
            $n = self::all()[$k];
            if ($n === '') {
                continue;
            }
            $p = CardAssetService::path($n);
            if (!is_file($p)) {
                continue;
            }
            $bin = @file_get_contents($p);
            if ($bin === false) {
                continue;
            }
            $out .= '<img src="data:image/png;base64,' . base64_encode($bin) . '" style="height:' . $height . 'px;margin:0 6px 4px 0;"> ';
        }
        return $out === '' ? '' : '<div>' . $out . '</div>';
    }
}
'@

$F_MinutesService = @'
<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Services;

use App\Models\Category;
use App\Models\Election;

/**
 * Berita Acara pemilihan (PDF).
 * Tersedia setelah pemilihan ditutup. Perolehan suara hanya dimuat jika hasil sudah dibuka Kepala Sekolah.
 */
final class MinutesService
{
    private const HARI  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
    private const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

    private const CSS = '@page{margin:42px 48px 56px 48px;}
body{font-family:"DejaVu Sans",sans-serif;font-size:10.5px;color:#111;line-height:1.45;}
.kop{text-align:center;border-bottom:2px solid #1f4e94;padding-bottom:8px;margin-bottom:12px;}
.school{font-size:12px;font-weight:bold;letter-spacing:1px;color:#1f4e94;}
.title{font-size:15px;font-weight:bold;margin-top:3px;letter-spacing:1px;}
.sub{font-size:11px;margin-top:2px;}
h2{font-size:11.5px;margin:14px 0 5px;}
p{margin:5px 0;text-align:justify;}
table{border-collapse:collapse;width:100%;}
table.kv th{text-align:left;width:34%;vertical-align:top;padding:3px 4px;font-weight:normal;color:#444;}
table.kv td{padding:3px 4px;vertical-align:top;}
table.t th{background:#1f4e94;color:#fff;text-align:left;padding:4px 5px;font-size:9.5px;}
table.t td{border-bottom:1px solid #ccc;padding:3px 5px;}
thead{display:table-header-group;} tr{page-break-inside:avoid;}
.r{text-align:right;} .c{text-align:center;}
.win td{background:#e7f8ef;font-weight:bold;}
.box{border:1px solid #1f4e94;padding:5px 8px;margin:5px 0;}
.place{text-align:right;margin-top:16px;}
table.sign td{width:50%;text-align:center;padding-top:8px;vertical-align:top;}
.seal{margin-top:14px;font-size:8.5px;color:#555;}';

    public static function tanggal(?string $dt, bool $withDay = true): string
    {
        if (!$dt) {
            return '-';
        }
        $t = (int) strtotime($dt);
        $s = date('j', $t) . ' ' . self::BULAN[(int) date('n', $t) - 1] . ' ' . date('Y', $t);
        return $withDay ? self::HARI[(int) date('w', $t)] . ', ' . $s : $s;
    }

    private static function waktu(string $dt): string
    {
        return self::tanggal($dt) . ' pukul ' . date('H.i', (int) strtotime($dt)) . ' WIB';
    }

    private static function kv(array $rows): string
    {
        $h = '<table class="kv">';
        foreach ($rows as $r) {
            $h .= '<tr><th>' . e((string) $r[0]) . '</th><td>: ' . e((string) $r[1]) . '</td></tr>';
        }
        return $h . '</table>';
    }

    private static function opener(int $electionId): string
    {
        $st = db()->prepare(
            "SELECT u.full_name FROM result_openings r JOIN users u ON u.id = r.authorized_by
             WHERE r.election_id = :e AND r.status = 'success' ORDER BY r.id DESC LIMIT 1"
        );
        $st->execute(['e' => $electionId]);
        $v = $st->fetchColumn();
        return $v === false ? '' : (string) $v;
    }

    private static function failedPins(int $electionId): int
    {
        $st = db()->prepare("SELECT COUNT(*) FROM result_openings WHERE election_id = :e AND status = 'failed'");
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    public static function pdf(array $e): string
    {
        $eid    = (int) $e['id'];
        $pub    = (string) $e['status'] === 'published';
        $ov     = MonitorService::overview($eid);
        $b      = BrandService::all();
        $cats   = Category::forElection($eid);
        $t      = $pub ? ResultService::tally($eid) : null;
        $opened = $pub ? ResultService::openedAt($eid) : null;
        $opener = $pub ? self::opener($eid) : '';
        $failed = self::failedPins($eid);
        $dots   = '................................';
        $school = (string) $b['school_name'];
        $city   = (string) $b['school_city'];
        $chair  = (string) $b['committee_chair'];
        $head   = (string) $b['principal_name'];

        // Kop
        $h = '<div class="kop">' . BrandService::pdfLogos();
        if ($school !== '') {
            $h .= '<div class="school">' . e(mb_strtoupper($school)) . '</div>';
        }
        $h .= '<div class="title">BERITA ACARA PEMILIHAN</div><div class="sub">' . e((string) $e['election_name']) . '</div></div>';

        $h .= '<p>Pada hari ini, <b>' . e(self::tanggal(date('Y-m-d H:i:s'))) . '</b>, telah dibuat Berita Acara atas pelaksanaan <b>'
            . e((string) $e['election_name']) . '</b> (kode ' . e((string) $e['election_code'])
            . ') yang diselenggarakan secara elektronik melalui aplikasi NESTA E-VOTING, dengan rincian sebagai berikut.</p>';

        // 1. Pelaksanaan
        $names = array_map(static fn($c) => (string) $c['category_name'], $cats);
        $h .= '<h2>1. Pelaksanaan</h2>' . self::kv([
            ['Nama pemilihan', (string) $e['election_name']],
            ['Kode pemilihan', (string) $e['election_code']],
            ['Jadwal pemungutan suara', self::waktu((string) $e['start_at']) . ' s/d ' . self::waktu((string) $e['end_at'])],
            ['Kategori', $names ? implode(', ', $names) : '-'],
            ['Cara pemungutan suara', 'Pemilih masuk dengan QR Code unik, memberikan satu suara pada setiap kategori, suara bersifat rahasia dan tidak dapat diubah setelah dikirim.'],
            ['Status saat dibuat', Election::statusLabel((string) $e['status'])],
        ]);

        // 2. Partisipasi
        $h .= '<h2>2. Partisipasi pemilih</h2>' . self::kv([
            ['Pemilih terdaftar', (int) $ov['total'] . ' orang'],
            ['Pemilih aktif', (int) $ov['active'] . ' orang'],
            ['Menggunakan hak pilih', (int) $ov['voted'] . ' orang'],
            ['Tidak menggunakan hak pilih', (int) $ov['not_voted'] . ' orang'],
            ['Tingkat partisipasi', (string) $ov['pct'] . '%'],
        ]);
        if ($ov['classes']) {
            $h .= '<table class="t"><thead><tr><th>Kelas</th><th class="r">Memilih</th><th class="r">Total</th><th class="r">%</th></tr></thead><tbody>';
            foreach ($ov['classes'] as $c) {
                $h .= '<tr><td>' . e((string) $c['name']) . '</td><td class="r">' . (int) $c['voted'] . '</td><td class="r">' . (int) $c['total']
                    . '</td><td class="r">' . e((string) $c['pct']) . '</td></tr>';
            }
            $h .= '</tbody></table>';
        }

        // 3. Hasil
        $h .= '<h2>3. Hasil pemungutan suara</h2>';
        if ($t === null) {
            $h .= '<div class="box">Hasil belum dibuka dan masih tersegel. Berita acara ini belum memuat perolehan suara. '
                . 'Hasil hanya dapat dibuka oleh Kepala Sekolah melalui aplikasi.</div>';
        } else {
            foreach ($t['categories'] as $c) {
                $h .= '<p><b>Kategori ' . e((string) $c['name']) . '</b> (' . (int) $c['total'] . ' suara sah)</p>';
                if ((int) $c['total'] === 0) {
                    $h .= '<div class="box">Tidak ada suara masuk pada kategori ini.</div>';
                } elseif ($c['tie']) {
                    $h .= '<div class="box"><b>SERI:</b> ' . e(implode(' / ', $c['winner_names'])) . '</div>';
                } else {
                    $h .= '<div class="box"><b>Perolehan suara terbanyak:</b> ' . e((string) $c['winner_names'][0]) . '</div>';
                }
                $h .= '<table class="t"><thead><tr><th class="c" width="8%">No.</th><th>Calon</th><th class="r" width="14%">Suara</th><th class="r" width="14%">%</th></tr></thead><tbody>';
                foreach ($c['options'] as $o) {
                    $h .= '<tr class="' . ($o['winner'] ? 'win' : '') . '"><td class="c">' . (int) $o['number'] . '</td><td>' . e((string) $o['name'])
                        . '</td><td class="r">' . (int) $o['votes'] . '</td><td class="r">' . e((string) $o['pct']) . '</td></tr>';
                }
                $h .= '</tbody></table>';
            }
        }

        // 4. Pemeriksaan
        $rows = [
            ['Kecocokan data', $ov['consistent']
                ? 'Cocok: jumlah suara pada setiap kategori sama dengan jumlah pemilih yang telah memilih.'
                : 'TIDAK COCOK: jumlah suara berbeda dengan jumlah pemilih. Perlu diperiksa sebelum hasil dipakai.'],
            ['Percobaan PIN pembukaan hasil yang salah', $failed . ' kali'],
        ];
        if ($pub) {
            $rows[] = ['Hasil dibuka oleh', ($opener !== '' ? $opener . ' (Kepala Sekolah)' : '-') . ', ' . ($opened ? self::waktu($opened) : '-')];
        } else {
            $rows[] = ['Pembukaan hasil', 'Belum dilakukan'];
        }
        $rows[] = ['Kerahasiaan', 'Sistem tidak menyimpan identitas pemilih pada data suara.'];
        $h .= '<h2>4. Pemeriksaan dan pengamanan</h2>' . self::kv($rows);

        $h .= '<p style="margin-top:12px">Demikian Berita Acara ini dibuat dengan sebenarnya untuk dipergunakan sebagaimana mestinya.</p>';

        // Tanda tangan
        $name = static fn(string $n) => $n !== '' ? '<b><u>' . e($n) . '</u></b>' : '(' . '................................' . ')';
        $h .= '<div class="place">' . ($city !== '' ? e($city) : $dots) . ', ' . e(self::tanggal(date('Y-m-d'), false)) . '</div>';
        $h .= '<table class="sign"><tr>'
            . '<td>Saksi 1<br><br><br><br>(' . $dots . ')</td>'
            . '<td>Saksi 2<br><br><br><br>(' . $dots . ')</td></tr><tr>'
            . '<td><br>Ketua Panitia<br><br><br><br>' . $name($chair) . '</td>'
            . '<td><br>Mengetahui,<br>Kepala Sekolah<br><br><br>' . $name($head) . '</td></tr></table>';

        // Kode verifikasi data
        $payload = [(string) $e['election_code'], (int) $ov['voted'], (int) $ov['active']];
        if ($t !== null) {
            foreach ($t['categories'] as $c) {
                foreach ($c['options'] as $o) {
                    $payload[] = [(int) $o['id'], (int) $o['votes']];
                }
            }
        }
        $seal = strtoupper(substr(hash('sha256', (string) json_encode($payload)), 0, 16));
        $h .= '<div class="seal">Kode verifikasi data: ' . e(trim(chunk_split($seal, 4, '-'), '-'))
            . ' (dihasilkan otomatis dari jumlah pemilih dan suara yang tercatat).</div>';

        return self::render(self::wrap($h));
    }

    private static function wrap(string $body): string
    {
        return '<!DOCTYPE html><html><head><meta charset="utf-8"><style>' . self::CSS . '</style></head><body>' . $body . '</body></html>';
    }

    private static function render(string $html): string
    {
        if (!class_exists(\Dompdf\Dompdf::class)) {
            throw new \RuntimeException('Library Dompdf belum terpasang. Jalankan: composer install');
        }
        @ini_set('memory_limit', '256M');
        @set_time_limit(120);

        $o = new \Dompdf\Options();
        $o->setIsRemoteEnabled(false);
        $o->setIsPhpEnabled(false);
        $o->setDefaultFont('DejaVu Sans');
        $o->setTempDir(base_path('storage/cache'));

        $d = new \Dompdf\Dompdf($o);
        $d->setPaper('A4', 'portrait');
        $d->loadHtml($html, 'UTF-8');
        $d->render();

        try {
            $font = $d->getFontMetrics()->getFont('DejaVu Sans');
            if ($font !== null) {
                $d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
                $d->getCanvas()->page_text(48, 822, "\u{00A9} " . BrandService::FOOTER, $font, 8, [0.4, 0.4, 0.4]);
            }
        } catch (\Throwable $e) {
            // footer bersifat tambahan; abaikan jika gagal
        }
        return (string) $d->output();
    }

    /** Uji cepat pembuatan PDF (dipakai installer). */
    public static function selfTest(): bool
    {
        try {
            return str_starts_with(self::render(self::wrap('<p>uji berita acara</p>')), '%PDF');
        } catch (\Throwable $e) {
            return false;
        }
    }
}
'@

# =====================================================================
#  CONTROLLER
# =====================================================================

$F_AppearanceController = @'
<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Services\AuditService;
use App\Services\BrandService;
use App\Services\CardAssetService;

/** Pengaturan tampilan dan identitas (hanya Super Admin), ditambah rute publik /theme.css dan /brand/{nama}. */
final class AppearanceController
{
    private const FILES = [
        'logo_app'    => ['kind' => 'logo',       'label' => 'Logo aplikasi'],
        'logo_school' => ['kind' => 'logo',       'label' => 'Logo sekolah'],
        'bg_image'    => ['kind' => 'background', 'label' => 'Gambar latar'],
    ];

    public function index(): void
    {
        View::render('appearance/index', [
            'title'   => 'Tampilan',
            'b'       => BrandService::all(),
            'presets' => BrandService::PRESETS,
        ], 'main');
    }

    public function save(): void
    {
        $b = BrandService::all();
        $errors = [];

        $vals = [
            'tagline'         => self::clean('tagline', 80, 'Tagline', $errors),
            'school_name'     => self::clean('school_name', 100, 'Nama sekolah', $errors),
            'school_city'     => self::clean('school_city', 60, 'Kota', $errors),
            'principal_name'  => self::clean('principal_name', 100, 'Nama Kepala Sekolah', $errors),
            'committee_chair' => self::clean('committee_chair', 100, 'Nama Ketua Panitia', $errors),
        ];

        $mode = Input::str('bg_mode');
        if (!in_array($mode, ['preset', 'rotate', 'image'], true)) {
            $errors[] = 'Pilih jenis latar halaman.';
            $mode = 'preset';
        }
        $preset = Input::str('bg_preset');
        if (!isset(BrandService::PRESETS[$preset])) {
            $preset = $b['bg_preset'];
        }
        $ov = Input::str('bg_overlay');
        if ($ov === '' || !ctype_digit($ov) || (int) $ov > 80) {
            $errors[] = 'Kegelapan lapisan latar harus 0-80.';
            $ov = '45';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/appearance');
        }

        $old = [];
        $new = [];
        $upErr = [];
        foreach (self::FILES as $key => $f) {
            $cur = (string) $b[$key];
            if ($cur !== '' && Input::flag('remove_' . $key)) {
                $old[] = $cur;
                $cur = '';
            }
            $err = null;
            $saved = CardAssetService::save(CardAssetService::upload($key), $f['kind'], $err);
            if ($err !== null) {
                $upErr[] = $f['label'] . ': ' . $err;
            } elseif ($saved !== null) {
                $new[] = $saved;
                if ($cur !== '') {
                    $old[] = $cur;
                }
                $cur = $saved;
            }
            $vals[$key] = $cur;
        }
        if ($mode === 'image' && $vals['bg_image'] === '') {
            $mode = 'preset';
            $upErr[] = 'Gambar latar: belum ada gambar, tema bawaan dipakai sementara.';
        }

        try {
            BrandService::save($vals + ['bg_mode' => $mode, 'bg_preset' => $preset, 'bg_overlay' => $ov]);
        } catch (\Throwable $ex) {
            error_log('[appearance] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Pengaturan gagal disimpan. Coba lagi.');
            redirect('/appearance');
        }

        CardAssetService::deleteMany($old);   // berkas lama dihapus hanya setelah data baru tersimpan
        AuditService::log('appearance_saved', 'setting', null, 'Mengubah tampilan dan identitas aplikasi');
        flash('success', 'Pengaturan tampilan disimpan.');
        if ($upErr) {
            flash('error', implode("\n", $upErr));
        }
        redirect('/appearance');
    }

    public function reset(): void
    {
        $b = BrandService::all();
        $files = array_values(array_filter([$b['logo_app'], $b['logo_school'], $b['bg_image']], static fn($f) => $f !== ''));
        BrandService::save([
            'tagline' => '', 'logo_app' => '', 'logo_school' => '',
            'bg_mode' => 'preset', 'bg_preset' => 'ocean', 'bg_image' => '', 'bg_overlay' => '45',
        ]);
        CardAssetService::deleteMany($files);
        AuditService::log('appearance_reset', 'setting', null, 'Tampilan dikembalikan ke bawaan');
        flash('success', 'Tampilan dikembalikan ke bawaan (identitas sekolah dan nama penanda tangan tidak diubah).');
        redirect('/appearance');
    }

    /** Stylesheet latar (publik). Semua nilai berasal dari daftar tema tetap atau nama berkas yang sudah divalidasi. */
    public function theme(): void
    {
        $css = BrandService::themeCss();
        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: public, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        echo $css;
        exit;
    }

    /** Logo dan gambar latar (publik, hanya berkas yang sedang dipakai). */
    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name) || !BrandService::isCurrentFile($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: public, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    private static function clean(string $key, int $max, string $label, array &$errors): string
    {
        $v = (string) preg_replace('/\s+/u', ' ', Input::str($key));
        if (mb_strlen($v) > $max) {
            $errors[] = $label . ' maksimal ' . $max . ' karakter.';
        }
        return $v;
    }
}
'@

$F_MinutesController = @'
<?php
// NESTA-FASE09
declare(strict_types=1);

namespace App\Controllers;

use App\Models\Election;
use App\Services\AuditService;
use App\Services\MinutesService;
use App\Services\ReportService;

/** Unduh Berita Acara (PDF). Hak akses diatur di routes/web.php. */
final class MinutesController
{
    public function pdf(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if (!in_array((string) $e['status'], ['closed', 'published'], true)) {
            flash('error', 'Berita acara tersedia setelah pemilihan ditutup.');
            redirect('/reports');
        }

        try {
            $body = MinutesService::pdf($e);
        } catch (\Throwable $ex) {
            error_log('[minutes] ' . $ex->getMessage());
            flash('error', 'Berita acara gagal dibuat.' . (config('app.debug') ? ' ' . $ex->getMessage() : ' Periksa storage/logs atau hubungi Super Admin.'));
            redirect('/reports');
        }

        AuditService::log('minutes_exported', 'election', (string) $e['id'], 'Mengunduh berita acara ' . $e['election_code']);

        session_write_close();
        header('Content-Type: application/pdf');
        header('Content-Disposition: attachment; filename="' . ReportService::filename('berita-acara', $e, 'pdf') . '"');
        header('Content-Length: ' . (string) strlen($body));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        echo $body;
        exit;
    }
}
'@

# =====================================================================
#  TAMPILAN (VIEW)
# =====================================================================

$V_AppearanceIndex = @'
<?php // NESTA-FASE09
$B     = \App\Services\BrandService::class;
$mode  = (string) $b['bg_mode'];
$logos = ['logo_app' => 'Logo aplikasi', 'logo_school' => 'Logo sekolah'];
$bgUrl = $B::fileUrl('bg_image');
$modes = [
    'preset' => 'Satu tema pilihan saya',
    'rotate' => 'Ganti tema otomatis tiap hari (supaya tidak bosan)',
    'image'  => 'Gambar sendiri',
];
?>
<div class="row justify-content-center">
  <div class="col-lg-9">
    <div class="mb-3">
      <h2 class="h3 mb-1">Tampilan dan Identitas</h2>
      <p class="text-secondary mb-0">Logo, tagline, dan latar berlaku di semua halaman. Identitas sekolah dipakai pada kop laporan dan berita acara.</p>
    </div>

    <form method="post" action="<?= e(url('/appearance')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Identitas</h3>
        <div class="mb-3">
          <label for="tagline" class="form-label">Tagline <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="tagline" name="tagline" maxlength="80" value="<?= e($b['tagline']) ?>">
          <div class="form-text">Contoh: Suaraku, Masa Depan Sekolahku. Tampil di halaman login dan halaman memilih.</div>
        </div>
        <div class="mb-3">
          <label for="school_name" class="form-label">Nama sekolah</label>
          <input type="text" class="form-control" id="school_name" name="school_name" maxlength="100" value="<?= e($b['school_name']) ?>">
        </div>
        <div class="row g-3">
          <div class="col-md-4">
            <label for="school_city" class="form-label">Kota</label>
            <input type="text" class="form-control" id="school_city" name="school_city" maxlength="60" value="<?= e($b['school_city']) ?>">
            <div class="form-text">Untuk tempat tanda tangan berita acara.</div>
          </div>
          <div class="col-md-4">
            <label for="principal_name" class="form-label">Nama Kepala Sekolah</label>
            <input type="text" class="form-control" id="principal_name" name="principal_name" maxlength="100" value="<?= e($b['principal_name']) ?>">
          </div>
          <div class="col-md-4">
            <label for="committee_chair" class="form-label">Nama Ketua Panitia</label>
            <input type="text" class="form-control" id="committee_chair" name="committee_chair" maxlength="100" value="<?= e($b['committee_chair']) ?>">
          </div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Logo</h3>
        <p class="small text-secondary">JPG, PNG, atau WEBP, maksimal 3 MB. Disarankan PNG berlatar transparan.</p>
        <div class="row g-3">
          <?php foreach ($logos as $key => $label): ?>
            <?php $u = $B::fileUrl($key); ?>
            <div class="col-md-6">
              <label class="form-label" for="<?= e($key) ?>"><?= e($label) ?></label>
              <?php if ($u !== null): ?>
                <div><div class="logo-preview"><img src="<?= e($u) ?>" alt="<?= e($label) ?>"></div></div>
                <div class="form-check mb-2">
                  <input class="form-check-input" type="checkbox" id="remove_<?= e($key) ?>" name="remove_<?= e($key) ?>" value="1">
                  <label class="form-check-label" for="remove_<?= e($key) ?>">Hapus logo ini</label>
                </div>
              <?php endif; ?>
              <input type="file" class="form-control" id="<?= e($key) ?>" name="<?= e($key) ?>" accept="image/jpeg,image/png,image/webp">
            </div>
          <?php endforeach; ?>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Latar halaman</h3>
        <?php foreach ($modes as $k => $label): ?>
          <div class="form-check mb-2">
            <input class="form-check-input" type="radio" name="bg_mode" id="mode_<?= e($k) ?>" value="<?= e($k) ?>"<?= $mode === $k ? ' checked' : '' ?>>
            <label class="form-check-label" for="mode_<?= e($k) ?>"><?= e($label) ?></label>
          </div>
        <?php endforeach; ?>

        <h4 class="h6 text-secondary text-uppercase mt-4 mb-2">Pilihan tema</h4>
        <div class="row g-3">
          <?php foreach ($presets as $k => $p): ?>
            <div class="col-6 col-md-4 col-lg-3">
              <input class="preset-radio" type="radio" name="bg_preset" id="p_<?= e($k) ?>" value="<?= e($k) ?>"<?= $b['bg_preset'] === $k ? ' checked' : '' ?>>
              <label class="preset-card" for="p_<?= e($k) ?>">
                <span class="preset-swatch bgp-<?= e($k) ?>"></span>
                <span class="small"><?= e($p[0]) ?></span>
              </label>
            </div>
          <?php endforeach; ?>
        </div>

        <h4 class="h6 text-secondary text-uppercase mt-4 mb-2">Gambar sendiri</h4>
        <?php if ($bgUrl !== null): ?>
          <div><div class="logo-preview"><img class="bg-preview" src="<?= e($bgUrl) ?>" alt="Gambar latar saat ini"></div></div>
          <div class="form-check mb-2">
            <input class="form-check-input" type="checkbox" id="remove_bg_image" name="remove_bg_image" value="1">
            <label class="form-check-label" for="remove_bg_image">Hapus gambar latar ini</label>
          </div>
        <?php endif; ?>
        <input type="file" class="form-control mb-3" id="bg_image" name="bg_image" accept="image/jpeg,image/png,image/webp">
        <label for="bg_overlay" class="form-label">Kegelapan lapisan di atas gambar: <span data-out="bg_overlay"><?= (int) $b['bg_overlay'] ?></span>%</label>
        <input type="range" class="form-range" id="bg_overlay" name="bg_overlay" min="0" max="80" step="5" value="<?= (int) $b['bg_overlay'] ?>">
        <div class="form-text">Makin besar, gambar makin gelap sehingga tulisan lebih mudah dibaca. Pilih gambar yang tidak terlalu ramai.</div>
      </div>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Tampilan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/dashboard')) ?>">Batal</a>
      </div>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-2">Kembalikan ke bawaan</h3>
      <p class="small text-secondary">Menghapus logo, tagline, dan gambar latar, lalu memakai tema Samudra. Nama sekolah dan nama penanda tangan tidak berubah.</p>
      <form method="post" action="<?= e(url('/appearance/reset')) ?>" data-confirm="Kembalikan tampilan ke bawaan? Logo dan gambar latar akan dihapus.">
        <?= csrf_field() ?>
        <button type="submit" class="btn btn-sm btn-outline-danger">Kembalikan ke bawaan</button>
      </form>
    </div>
    <p class="small text-secondary mt-3 mb-0">Footer "&copy; <?= e(\App\Services\BrandService::FOOTER) ?>" tampil di semua halaman.</p>
  </div>
</div>
<script src="<?= e(url('/assets/js/appearance.js')) ?>"></script>
'@

$V_ReportsIndex = @'
<?php // NESTA-FASE09
$isAdmin = in_array($role, ['super_admin', 'admin'], true);
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Laporan</h2>
  <p class="text-secondary mb-0">
    Unduh laporan PDF atau Excel. Laporan tidak pernah memuat pilihan individu pemilih dan tidak memuat jam memilih.
    Laporan hasil hanya tersedia setelah hasil dibuka oleh Kepala Sekolah. Berita acara tersedia setelah pemilihan ditutup.
  </p>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr>
          <th>Pemilihan</th><th>Status</th><th class="text-center">Sudah memilih</th>
          <?php if ($isAdmin): ?><th>Laporan partisipasi</th><?php endif; ?>
          <th>Laporan hasil resmi</th>
          <th>Berita acara</th>
        </tr>
      </thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Belum ada pemilihan.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <?php $id = (int) $r['id']; ?>
        <tr>
          <td><?= e($r['election_name']) ?><div class="small text-secondary"><code><?= e($r['election_code']) ?></code></div></td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['voted'] ?> / <?= (int) $r['voter_count'] ?></td>
          <?php if ($isAdmin): ?>
            <td class="text-nowrap">
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/participation.xlsx')) ?>">Excel</a>
            </td>
          <?php endif; ?>
          <td class="text-nowrap">
            <?php if ($r['status'] === 'published'): ?>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.pdf')) ?>">PDF</a>
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/reports/' . $id . '/results.xlsx')) ?>">Excel</a>
            <?php else: ?>
              <span class="small text-secondary">Belum dibuka</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap">
            <?php if (in_array($r['status'], ['closed', 'published'], true)): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports/' . $id . '/minutes.pdf')) ?>">PDF</a>
            <?php else: ?>
              <span class="small text-secondary">Setelah ditutup</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">
  Nama sekolah, kota, Kepala Sekolah, Ketua Panitia, dan logo pada kop diatur Super Admin di menu Tampilan.
  Berita acara sebelum hasil dibuka hanya memuat pelaksanaan dan partisipasi (tanpa perolehan suara).
</p>
'@

# =====================================================================
#  CSS, JAVASCRIPT, DAN PANDUAN
# =====================================================================

$A_BrandCss = @'
/* NESTA-FASE09 - logo, footer, dan pemilih tema. Tanpa style="" karena diblokir CSP. */
.brand-logo-img { height: 30px; width: auto; max-width: 90px; object-fit: contain; }
.brand-logos { display: flex; justify-content: center; align-items: center; gap: 14px; margin-bottom: 14px; }
.brand-logos .brand-mark { margin: 0; }
.brand-logo-lg { height: 64px; width: auto; max-width: 140px; object-fit: contain; }
.brand-school { margin: 6px 0 0; font-weight: 600; letter-spacing: .04em; color: #cbd5e1; }
.brand-sub-s { font-size: .8rem; opacity: .8; }

/* Footer: selalu di dasar halaman */
.app-body, .vote-body { display: flex; flex-direction: column; }
.app-body > main, .vote-body > main { flex: 1 0 auto; width: 100%; }
.app-foot { padding: 20px 12px 16px; text-align: center; font-size: .8rem; color: #7f8bab; }
.app-foot-card { padding: 16px 0 0; }
.app-foot-fixed { position: fixed; left: 0; right: 0; bottom: 6px; padding: 0; z-index: 5; pointer-events: none; opacity: .7; }
@media print { .app-foot { display: none; } }

.vote-top { flex-wrap: wrap; }
.vote-tag { width: 100%; text-align: center; font-size: .8rem; font-weight: 400; letter-spacing: 0; color: #9aa7c7; }

/* Halaman Tampilan */
.logo-preview { display: inline-block; padding: 10px; margin-bottom: 8px; border-radius: 12px; background: rgba(255, 255, 255, .08); }
.logo-preview img { display: block; height: 64px; max-width: 200px; object-fit: contain; }
.logo-preview img.bg-preview { height: 110px; max-width: 280px; border-radius: 8px; object-fit: cover; }

.preset-radio { position: absolute; opacity: 0; width: 1px; height: 1px; }
.preset-card {
  display: block; padding: 8px; border-radius: 14px; cursor: pointer;
  border: 2px solid rgba(255, 255, 255, .14); transition: border-color .15s ease;
}
.preset-card:hover { border-color: rgba(56, 189, 248, .6); }
.preset-radio:checked + .preset-card { border-color: #34d399; box-shadow: 0 0 0 3px rgba(52, 211, 153, .25); }
.preset-radio:focus-visible + .preset-card { outline: 3px solid #38bdf8; outline-offset: 2px; }
.preset-swatch { display: block; height: 64px; border-radius: 10px; margin-bottom: 6px; border: 1px solid rgba(255, 255, 255, .15); }
'@

$A_AppearanceJs = @'
// NESTA-FASE09
document.addEventListener('DOMContentLoaded', function () {
  var range = document.getElementById('bg_overlay');
  var out = document.querySelector('[data-out="bg_overlay"]');
  if (range && out) {
    range.addEventListener('input', function () { out.textContent = range.value; });
  }
});
'@

$F_GuideOnline = @'
<!-- NESTA-FASE09 -->
# Mengakses NESTA E-VOTING dari Perangkat Lain

Ada tiga tingkat. Mulai dari yang paling mudah.

## A. Satu Wi-Fi yang sama (uji coba, tanpa internet)

Cocok untuk mencoba dari HP/laptop lain di jaringan yang sama dengan komputer Laragon.

1. Di komputer Laragon: klik **Start All**.
2. Buka Command Prompt, ketik `ipconfig`, catat **IPv4 Address** (contoh `192.168.1.10`).
3. Saat Windows Firewall bertanya tentang Apache (httpd.exe), centang **Private networks** lalu Allow.
   Jika tidak muncul: Windows Defender Firewall > Allow an app > izinkan **Apache HTTP Server** untuk jaringan Private.
4. Di HP/laptop lain (satu Wi-Fi), buka: `http://192.168.1.10/nesta-evoting/public/`
5. Saat membuat QR (menu Pemilih dan QR), isi kolom **Alamat website yang ditulis di QR** dengan
   `http://192.168.1.10/nesta-evoting/public`.

Catatan: alamat `nesta-evoting.test` hanya dikenal komputer ini. Wi-Fi sekolah/hotspot tertentu memblokir antar-perangkat
(client isolation); jika tidak bisa dibuka, coba hotspot dari HP. Komputer harus tetap menyala.

## B. Tautan internet sementara (uji coba dari luar)

Memakai "tunnel" gratis: komputer Laragon Anda tetap menjadi server, tetapi mendapat alamat HTTPS publik.

- Cloudflare: pasang `cloudflared`, lalu jalankan `cloudflared tunnel --url http://localhost:80`
- atau ngrok: `ngrok http 80`

Anda mendapat alamat seperti `https://acak-acak.trycloudflare.com`. Buka
`https://acak-acak.trycloudflare.com/nesta-evoting/public/` dari perangkat mana pun.

Peringatan: alamat berubah setiap tunnel dijalankan ulang, komputer harus menyala, dan jangan dipakai untuk pemilihan
sungguhan. QR yang dicetak dengan alamat tunnel akan mati saat alamatnya berganti.

## C. Hosting online (untuk pemilihan sungguhan)

Yang dibutuhkan: hosting PHP 8.2+ dengan MySQL 8 (atau MariaDB 10.5+), HTTPS, dan akses mengatur folder tujuan domain.
Domain/subdomain, misalnya `evoting.namasekolah.sch.id`, diarahkan ke hosting tersebut.

1. Menu **Backup** > Buat Cadangan > unduh berkasnya.
2. Di panel hosting: buat database kosong (catat nama, user, password), lalu impor cadangan lewat phpMyAdmin.
3. Unggah folder project (tanpa `.env`, `storage/uploads` boleh ikut jika sudah ada foto/logo). Folder `vendor` ikut diunggah.
4. Arahkan **document root** domain ke folder `public`. Jika tidak bisa, ikuti catatan di DEPLOY.md.
5. Salin `.env.production.example` menjadi `.env`, isi data database, `APP_ENV=production`, `APP_DEBUG=false`,
   `SESSION_SECURE=true`, dan `TOKEN_PEPPER` (sama dengan lokal jika QR sudah dicetak).
6. Aktifkan sertifikat SSL (HTTPS) di panel hosting.
7. Login sebagai Super Admin, buka menu **Sistem**: semua item harus hijau. Hapus `public/status.php`.
8. **Cetak QR setelah website online**, dengan alamat resmi (`https://evoting.namasekolah.sch.id`) di kolom alamat QR.
9. Lakukan simulasi satu pemilihan percobaan lengkap (scan, pilih, tutup, buka hasil) sebelum hari pelaksanaan.

Jika menggunakan MariaDB, uji simulasi itu dengan sungguh-sungguh: aplikasi dirancang dan diuji untuk MySQL 8.
'@

# =====================================================================
#  UJI (dijalankan lewat PHP di Langkah 5)
# =====================================================================

$T_Fase09Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/database.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $css  = App\Services\BrandService::themeCss();
    $foot = App\Services\BrandService::footer();
    $pdf  = App\Services\MinutesService::selfTest();
    echo 'THEME_' . (strpos($css, 'body{') !== false ? 'y' : 'n')
       . ' FOOT_' . (strpos($foot, 'Developed by FS') !== false ? 'y' : 'n')
       . ' PDF_' . ($pdf ? 'y' : 'n');
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

# 1. routes/web.php
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 09: tampilan, latar, logo, berita acara ----
    ['GET',  '/theme.css',                'AppearanceController@theme',  []],
    ['GET',  '/brand/{name}',             'AppearanceController@media',  []],
    ['GET',  '/appearance',               'AppearanceController@index',  ['auth', 'role:super_admin']],
    ['POST', '/appearance',               'AppearanceController@save',   ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/appearance/reset',         'AppearanceController@reset',  ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/reports/{id}/minutes.pdf', 'MinutesController@pdf',       ['auth', 'role:super_admin,admin,kepala_sekolah']],
];

'@

# 2. Menu navigasi
$P_NavRegex = "\['/system',\s+'Sistem',\s+\['super_admin'\]\],"
$P_NavNew = @'
['/system',          'Sistem',         ['super_admin']],
    ['/appearance',      'Tampilan',       ['super_admin']],
'@
$P_NavNew = $P_NavNew.TrimEnd("`r","`n")

# 3. Dashboard Super Admin
$P_DashRegex = "\['Sistem',\s+'Pemeriksaan kesiapan sebelum website dibuka untuk umum',\s+'Aktif', '/system'\],"
$P_DashNew = @'
['Sistem',        'Pemeriksaan kesiapan sebelum website dibuka untuk umum',    'Aktif', '/system'],
        ['Tampilan',      'Logo, tagline, latar halaman, dan identitas sekolah',       'Aktif', '/appearance'],
'@
$P_DashNew = $P_DashNew.TrimEnd("`r","`n")

# 4. Layout: tautan CSS di <head>
$P_HeadOld = '</head>'
$P_HeadNew = @'
<?= \App\Services\BrandService::head() ?>
</head>
'@
$P_HeadNew = $P_HeadNew.TrimEnd("`r","`n")
$P_HeadNewNoTheme = @'
<?= \App\Services\BrandService::head(false) ?>
</head>
'@
$P_HeadNewNoTheme = $P_HeadNewNoTheme.TrimEnd("`r","`n")

# 5. Layout: footer
$P_MainEndOld = '</main>'
$P_MainEndNewPage = @'
</main>
<?= \App\Services\BrandService::footer('page') ?>
'@
$P_MainEndNewPage = $P_MainEndNewPage.TrimEnd("`r","`n")
$P_MainEndNewCard = @'
<?= \App\Services\BrandService::footer('card') ?>
</main>
'@
$P_MainEndNewCard = $P_MainEndNewCard.TrimEnd("`r","`n")
$P_StageOld = '<?= $content ?>'
$P_StageNew = @'
<?= $content ?>
<?= \App\Services\BrandService::footer('fixed') ?>
'@
$P_StageNew = $P_StageNew.TrimEnd("`r","`n")

# 6. Logo di bar atas
$P_MarkOld     = '<span class="brand-dot">N</span> NESTA E-VOTING'
$P_MarkNew     = '<?= \App\Services\BrandService::navMarks() ?> NESTA E-VOTING'
$P_MarkNewVote = '<?= \App\Services\BrandService::navMarks() ?> NESTA E-VOTING<?= \App\Services\BrandService::voteTag() ?>'

# 7. Halaman login
$P_LoginMarkOld = '<div class="brand-mark">N</div>'
$P_LoginMarkNew = '<?= \App\Services\BrandService::logoRow() ?>'
$P_LoginSubOld  = '<p class="brand-sub">Panel Administrator</p>'
$P_LoginSubNew  = '<?= \App\Services\BrandService::loginSub() ?>'

# 8. Kop dan footer PDF laporan lama
$P_KopOld = @'
$h = '<div class="kop">';
'@
$P_KopNew = @'
$h = '<div class="kop">' . \App\Services\BrandService::pdfLogos();
'@
$P_PageOld = @'
$d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
'@
$P_PageNew = @'
$d->getCanvas()->page_text(245, 822, 'Halaman {PAGE_NUM} dari {PAGE_COUNT}', $font, 8, [0.4, 0.4, 0.4]);
                $d->getCanvas()->page_text(40, 822, "\u{00A9} " . \App\Services\BrandService::FOOTER, $font, 8, [0.4, 0.4, 0.4]);
'@

# 9. Kunci baris voting: MySQL 8 memakai "OF ev", MariaDB memakai FOR UPDATE biasa
$P_LockOld = @'
. ($lock ? ' FOR UPDATE OF ev' : '');
'@
$P_LockNew = @'
. ($lock ? self::lockClause() : '');
'@
$P_FetchOld = 'private static function fetch(int $evId, string $tokenHash, bool $lock): ?array'
$P_FetchNew = @'
/** MySQL 8 mengunci baris pemilih saja; MariaDB belum mengenal "OF" sehingga memakai FOR UPDATE biasa. */
    private static function lockClause(): string
    {
        $v = (string) db()->getAttribute(\PDO::ATTR_SERVER_VERSION);
        return stripos($v, 'mariadb') !== false ? ' FOR UPDATE' : ' FOR UPDATE OF ev';
    }

    private static function fetch(int $evId, string $tokenHash, bool $lock): ?array
'@

# 10. DEPLOY.md
$P_DeployOld = @'
**MySQL 8.0 atau lebih baru.** MariaDB TIDAK didukung (kueri voting memakai `FOR UPDATE OF`).
'@
$P_DeployNew = @'
**MySQL 8.0 atau lebih baru (disarankan).** MariaDB 10.5+ kini ditangani (kunci baris memakai `FOR UPDATE` biasa), tetapi uji dulu dengan simulasi pemilihan lengkap sebelum hari pelaksanaan. Lihat juga PANDUAN-AKSES-ONLINE.md.
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 08'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 08...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Services\ReportService.php','app\Services\SettingService.php','app\Services\CardAssetService.php','app\Services\VotingService.php','app\Services\ResultService.php','app\Services\MonitorService.php','app\Helpers\Input.php','app\Models\Category.php','app\Views\layouts\auth.php','app\Views\layouts\main.php','app\Views\layouts\vote.php','app\Views\layouts\stage.php','app\Views\auth\login.php','app\Views\ceremony\stage.php','app\Views\reports\index.php','public\assets\css\app.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 01-08 belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -match 'Fase 08') { Say-Ok 'routes/web.php sudah berisi rute Fase 08' }
    else { Say-Warn 'routes/web.php tidak memuat rute Fase 08. Pastikan Fase 08 sudah berhasil dijalankan.' }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT (SELECT COUNT(*) FROM nesta_evoting.system_settings) + (SELECT COUNT(*) FROM nesta_evoting.elections);'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Tabel system_settings dan elections bisa diakses'
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Memeriksa struktur database dan menyiapkan folder'
    # -------------------------------------------------------------
    $cols = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='system_settings' AND column_name IN ('setting_key','setting_value');"
    if ($cols -eq '2') { Say-Ok 'Tabel system_settings sesuai. TIDAK ada perubahan database.' }
    else { throw ('Struktur system_settings tidak sesuai (kolom ditemukan: ' + $cols + ' dari 2).') }

    if ($php) {
        $gd = (Invoke-Native $php @('-r', "echo (function_exists('imagecreatefromstring') && function_exists('imagepng') && function_exists('imagejpeg')) ? 'ok' : 'no';")).Output.Trim()
        if ($gd -eq 'ok') { Say-Ok 'Ekstensi GD aktif (dibutuhkan untuk logo dan gambar latar)' }
        else { Say-Warn 'Ekstensi GD belum aktif: logo dan gambar latar tidak bisa diunggah. Aktifkan lewat Laragon > Menu > PHP > Extensions > gd.' }
    }

    foreach ($d in @('app/Views/appearance','app/Views/reports','app/Services','app/Controllers','public/assets/css','public/assets/js','storage/uploads/cards')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Database dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Services/BrandService.php'            $F_BrandService         'Identitas, logo, tagline, latar, footer'
    Write-Full 'app/Services/MinutesService.php'          $F_MinutesService       'Pembuat PDF Berita Acara'
    Write-Full 'app/Controllers/AppearanceController.php' $F_AppearanceController 'Halaman Tampilan, stylesheet latar, penyaji logo'
    Write-Full 'app/Controllers/MinutesController.php'   $F_MinutesController     'Unduh Berita Acara'
    Write-Full 'app/Views/appearance/index.php'          $V_AppearanceIndex      'Halaman pengaturan tampilan dan identitas'
    Write-Full 'app/Views/reports/index.php'             $V_ReportsIndex         'Halaman Laporan: ditambah kolom Berita acara (diganti utuh, isi lama tetap)'
    Write-Full 'public/assets/css/brand.css'             $A_BrandCss             'Gaya logo, footer, pemilih tema'
    Write-Full 'public/assets/js/appearance.js'          $A_AppearanceJs         'Angka geser kegelapan lapisan'
    Write-Full 'PANDUAN-AKSES-ONLINE.md'                 $F_GuideOnline          'Cara mengakses dari perangkat lain: Wi-Fi, tunnel, hosting'

    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 6 rute di bagian paling bawah (theme.css, brand, appearance, minutes.pdf)' -Regex
    Patch-File 'app/Views/layouts/main.php' $P_NavRegex $P_NavNew 'Menu "Tampilan" untuk Super Admin' -Regex
    Patch-File 'app/Views/dashboard/index.php' $P_DashRegex $P_DashNew 'Kartu "Tampilan" di dashboard Super Admin' -Regex

    Patch-File 'app/Views/layouts/auth.php'  $P_HeadOld $P_HeadNew 'Memuat brand.css dan theme.css (latar)'
    Patch-File 'app/Views/layouts/main.php'  $P_HeadOld $P_HeadNew 'Memuat brand.css dan theme.css (latar)'
    Patch-File 'app/Views/layouts/vote.php'  $P_HeadOld $P_HeadNew 'Memuat brand.css dan theme.css (latar)'
    Patch-File 'app/Views/layouts/stage.php' $P_HeadOld $P_HeadNewNoTheme 'Memuat brand.css (layar upacara memakai latarnya sendiri)'

    Patch-File 'app/Views/layouts/auth.php'  $P_MainEndOld $P_MainEndNewCard 'Footer di bawah kartu (login, pesan, error)'
    Patch-File 'app/Views/layouts/main.php'  $P_MainEndOld $P_MainEndNewPage 'Footer di bawah halaman panel'
    Patch-File 'app/Views/layouts/vote.php'  $P_MainEndOld $P_MainEndNewPage 'Footer di bawah halaman memilih dan hasil publik'
    Patch-File 'app/Views/layouts/stage.php' $P_StageOld $P_StageNew 'Footer kecil di layar upacara'

    Patch-File 'app/Views/layouts/main.php'    $P_MarkOld $P_MarkNew     'Logo sekolah/aplikasi di bar atas'
    Patch-File 'app/Views/layouts/vote.php'    $P_MarkOld $P_MarkNewVote 'Logo dan tagline di bagian atas halaman memilih'
    Patch-File 'app/Views/ceremony/stage.php'  $P_MarkOld $P_MarkNew     'Logo di layar upacara'
    Patch-File 'app/Views/auth/login.php' $P_LoginMarkOld $P_LoginMarkNew 'Logo sekolah dan aplikasi di halaman login'
    Patch-File 'app/Views/auth/login.php' $P_LoginSubOld  $P_LoginSubNew  'Nama sekolah dan tagline di halaman login'

    Patch-File 'app/Services/ReportService.php' $P_KopOld  $P_KopNew  'Logo di kop laporan PDF'
    Patch-File 'app/Services/ReportService.php' $P_PageOld $P_PageNew 'Footer di setiap halaman PDF laporan'
    Patch-File 'app/Services/VotingService.php' $P_LockOld  $P_LockNew  'Kunci baris memilih mengikuti jenis database'
    Patch-File 'app/Services/VotingService.php' $P_FetchOld $P_FetchNew 'Method lockClause(): MySQL 8 "OF ev", MariaDB FOR UPDATE biasa'
    Patch-File 'DEPLOY.md' $P_DeployOld $P_DeployNew 'Catatan MariaDB diperbarui'

    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }
    Move-Bar $pct 60 'Penulisan file selesai'; $pct = 60

    # -------------------------------------------------------------
    Show-Step 4 'Memeriksa sintaks kode PHP'
    # -------------------------------------------------------------
    $lintFail = 0
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $phpFiles = @($script:Written | Where-Object { $_ -like '*.php' } | Select-Object -Unique)
        Show-Spin ('Memeriksa ' + $phpFiles.Count + ' file PHP...') 700
        foreach ($f in $phpFiles) {
            $r = Invoke-Native $php @('-l', $f)
            $short = $f.Substring($ProjectRoot.Length + 1)
            if ($r.Code -eq 0) { Write-Host ('  [+] ' + $short) -ForegroundColor Green; Pause-Ms 10 }
            else { $lintFail++; Say-Fail ($short); Write-Host ('      ' + $r.Output.Trim()) -ForegroundColor DarkGray }
        }
        if ($lintFail -eq 0) { Say-Ok 'Semua file PHP bebas kesalahan sintaks' }
        else { Say-Warn ("$lintFail file PHP memiliki kesalahan sintaks. Kirim pesan di atas ke saya.") }
    }
    Move-Bar $pct 80 'Pemeriksaan sintaks selesai'; $pct = 80

    # -------------------------------------------------------------
    Show-Step 5 'Uji layanan dan uji cepat lewat Apache'
    # -------------------------------------------------------------
    if ($php) {
        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase09test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Fase09Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'THEME_y FOOT_y PDF_y') { Say-Ok 'Uji berhasil: stylesheet latar, footer, dan PDF berita acara bisa dibuat' }
        else { Say-Warn ('Uji layanan belum lolos. Pesan: ' + $r.Output.Trim() + ' | Coba: composer install, lalu jalankan ulang skrip ini.') }
    }

    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        try {
            $lp = Invoke-WebRequest -Uri ($baseUrl + '/login') -UseBasicParsing -TimeoutSec 8
            if ($lp.Content -match 'Developed by FS') { Say-Ok 'Footer "Developed by FS" tampil di halaman login' }
            else { Say-Warn 'Footer belum tampil di halaman login (tambalan layout auth.php mungkin dilewati).' }
            if ($lp.Content -match 'theme\.css') { Say-Ok 'Stylesheet latar (theme.css) dimuat di halaman login' }
            else { Say-Warn 'theme.css belum dimuat di halaman login.' }
        } catch { Say-Warn 'Isi halaman login tidak bisa diperiksa.' }

        $code = Get-HttpStatus ($baseUrl + '/theme.css')
        if ($code -eq 200) { Say-Ok '/theme.css dapat dimuat (200)' } else { Say-Warn ('/theme.css memberi kode ' + $code) }

        $code = Get-HttpStatus ($baseUrl + '/brand/0123456789abcdef0123456789abcdef.png')
        if ($code -eq 404) { Say-Ok 'Logo/berkas palsu di /brand ditolak (404)' } else { Say-Warn ('/brand palsu memberi kode ' + $code + ' (harapannya 404).') }

        foreach ($pth in @('/appearance','/reports/1/minutes.pdf')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $code = Get-HttpStatus ($baseUrl + '/appearance/reset')
        if ($code -eq 405) { Say-Ok '/appearance/reset hanya menerima POST (GET ditolak 405)' } else { Say-Warn ('/appearance/reset lewat GET memberi kode ' + $code + ' (harapannya 405).') }

        foreach ($asset in @('/assets/css/brand.css','/assets/js/appearance.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') } else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji di balik login (unggah logo, ganti latar, unduh berita acara) dilakukan manual.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }
    Move-Bar $pct 90 'Uji cepat selesai'; $pct = 90

    # -------------------------------------------------------------
    Show-Step 6 'Ringkasan perubahan'
    # -------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 500
    Move-Bar $pct 100 'Fase 09 selesai'; $pct = 100
    Write-Host ''

    foreach ($grp in @(@('DITAMBAL','POTONGAN FILE LAMA YANG DITAMBAL:','Yellow','~'), @('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 09 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Super Admin : menu "Tampilan" (logo, tagline, latar, identitas sekolah)',
        'Semua peran : menu "Laporan" > kolom "Berita acara" (setelah pemilihan ditutup)',
        'Footer      : (c) NESTA E-VOTING Developed by FS di semua halaman',
        '',
        'Akses dari perangkat lain: baca PANDUAN-AKSES-ONLINE.md di folder project.',
        'JANGAN jalankan ulang skrip fase sebelumnya.'
    ) 'Green'

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }
    Write-Host ''
    $ans = Read-Host '  Buka halaman login di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process ($baseUrl + '/login') }
    Write-Host ''
    Write-Typing '  Berikutnya: uji menyeluruh dan pemindahan ke server online.' 'Cyan' 14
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
