<#
.SYNOPSIS
    NESTA E-VOTING - Fase 04C: Desain Kartu Login (kartu QR pemilih) yang dapat diedit

.DESCRIPTION
    Menambahkan editor desain kartu login untuk setiap pemilihan:
      - Orientasi mendatar / tegak, posisi QR kiri / kanan
      - Gambar latar dan logo (diunggah, diperiksa, diperkecil)
      - Warna latar, warna teks, warna aksen, kegelapan lapisan latar
      - Teks judul, sub judul, catatan bawah
      - Pilih data yang tampil: nama, kelas, NIS, nama pemilihan
      - Pratinjau langsung, halaman cetak contoh (A4), salin desain dari pemilihan lain
    QR yang tampil sekarang hanyalah CONTOH. QR asli dibuat di Fase 05 memakai desain ini.

    Aman dijalankan berulang kali. File lama yang diubah dicadangkan lebih dulu.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase04c-kartu.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 04C' } catch {}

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
    Write-Typing 'FASE 04C  |  Desain Kartu Login' 'White' 14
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
function Mysql-Run { param([string]$Sql)
    $r = Invoke-Native $mysql ($my + @('-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
}
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase04c-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        if (($old -notmatch 'NESTA-FASE04') -and -not $Force) {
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
    Pause-Ms 18
}

function Patch-File { param([string]$Rel,[string]$Old,[string]$New,[string]$Note,[switch]$Regex)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    if (-not (Test-Path $full)) { Say-Warn ($Rel + ' tidak ditemukan.'); return }
    $raw = [System.IO.File]::ReadAllText($full)
    if (($raw -notmatch 'NESTA-FASE04') -and -not $Force) {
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
#  FILE BARU - MODEL DAN SERVICE
# =====================================================================

$F_CardDesignModel = @'
<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Models;

/** Desain kartu login (kartu QR pemilih) per pemilihan. */
final class CardDesign
{
    public const DEFAULTS = [
        'orientation'     => 'landscape',
        'bg_color'        => '#0b1020',
        'text_color'      => '#ffffff',
        'accent_color'    => '#38bdf8',
        'overlay_pct'     => 35,
        'background_path' => null,
        'logo_path'       => null,
        'title'           => 'KARTU PEMILIH',
        'subtitle'        => null,
        'footer_text'     => 'Scan QR Code ini untuk masuk dan memilih. Jangan bagikan kepada siapa pun.',
        'qr_side'         => 'right',
        'show_name'       => 1,
        'show_class'      => 1,
        'show_nis'        => 1,
        'show_election'   => 1,
    ];

    private const COLS = [
        'orientation', 'bg_color', 'text_color', 'accent_color', 'overlay_pct', 'background_path', 'logo_path',
        'title', 'subtitle', 'footer_text', 'qr_side', 'show_name', 'show_class', 'show_nis', 'show_election',
    ];

    public static function isHex(string $c): bool
    {
        return (bool) preg_match('/^#[0-9a-f]{6}$/', $c);
    }

    /** Desain tersimpan, atau nilai awal jika belum pernah disimpan. Kunci 'exists' menandai sudah tersimpan. */
    public static function forElection(int $electionId): array
    {
        $st = db()->prepare('SELECT * FROM card_designs WHERE election_id = :e LIMIT 1');
        $st->execute(['e' => $electionId]);
        $row = $st->fetch();

        $out = self::DEFAULTS;
        $out['exists']     = (bool) $row;
        $out['updated_at'] = $row ? (string) $row['updated_at'] : '0';
        if ($row) {
            foreach (self::COLS as $c) {
                $out[$c] = $row[$c];
            }
        }
        foreach (['bg_color', 'text_color', 'accent_color'] as $c) {
            $out[$c] = strtolower((string) $out[$c]);
            if (!self::isHex($out[$c])) {
                $out[$c] = self::DEFAULTS[$c];
            }
        }
        return $out;
    }

    public static function save(int $electionId, array $d): void
    {
        $exists = self::forElection($electionId)['exists'];
        $params = [];
        foreach (self::COLS as $c) {
            $params[$c] = array_key_exists($c, $d) ? $d[$c] : self::DEFAULTS[$c];
        }
        $params['election_id'] = $electionId;

        if ($exists) {
            $set = implode(', ', array_map(static fn($c) => $c . ' = :' . $c, self::COLS));
            db()->prepare('UPDATE card_designs SET ' . $set . ' WHERE election_id = :election_id')->execute($params);
        } else {
            $all  = array_merge(['election_id'], self::COLS);
            $cols = implode(', ', $all);
            $ph   = implode(', ', array_map(static fn($c) => ':' . $c, $all));
            db()->prepare('INSERT INTO card_designs (' . $cols . ') VALUES (' . $ph . ')')->execute($params);
        }
    }

    /** @return string[] berkas gambar milik desain ini */
    public static function files(int $electionId): array
    {
        $d = self::forElection($electionId);
        return array_values(array_filter([$d['background_path'], $d['logo_path']], static fn($f) => $f !== null && $f !== ''));
    }

    /** Menghapus desain; mengembalikan nama berkas yang harus dihapus dari disk. */
    public static function delete(int $electionId): array
    {
        $files = self::files($electionId);
        $st = db()->prepare('DELETE FROM card_designs WHERE election_id = :e');
        $st->execute(['e' => $electionId]);
        return $files;
    }

    /** Pemilihan lain yang sudah punya desain (untuk fitur salin). */
    public static function otherWithDesign(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT e.id, e.election_name FROM card_designs c JOIN elections e ON e.id = c.election_id
             WHERE e.id <> :e ORDER BY e.created_at DESC, e.id DESC'
        );
        $st->execute(['e' => $electionId]);
        return $st->fetchAll();
    }

    /** Gambar QR palsu (hanya contoh tampilan). QR asli dibuat di Fase 05. */
    public static function placeholderQr(): string
    {
        $n = 25;
        $path = '';
        for ($y = 0; $y < $n; $y++) {
            for ($x = 0; $x < $n; $x++) {
                $inFinder = ($x < 8 && $y < 8) || ($x >= $n - 8 && $y < 8) || ($x < 8 && $y >= $n - 8);
                if ($inFinder) {
                    continue;
                }
                if ((crc32($x . ':' . $y . ':nesta') & 3) < 2) {
                    $path .= 'M' . $x . ' ' . $y . 'h1v1h-1z';
                }
            }
        }
        $finders = '';
        foreach ([[0, 0], [$n - 7, 0], [0, $n - 7]] as $f) {
            [$fx, $fy] = $f;
            $finders .= '<rect x="' . $fx . '" y="' . $fy . '" width="7" height="7" fill="#000"/>'
                . '<rect x="' . ($fx + 1) . '" y="' . ($fy + 1) . '" width="5" height="5" fill="#fff"/>'
                . '<rect x="' . ($fx + 2) . '" y="' . ($fy + 2) . '" width="3" height="3" fill="#000"/>';
        }
        return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 25 25" shape-rendering="crispEdges" role="img" aria-label="Contoh QR Code">'
            . '<rect width="25" height="25" fill="#fff"/><path d="' . $path . '" fill="#000"/>' . $finders . '</svg>';
    }
}
'@

$F_CardAssetService = @'
<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Services;

/**
 * Gambar untuk kartu login (latar dan logo). Berkas diperiksa isinya, digambar ulang dengan GD,
 * diperkecil, dan disimpan dengan nama acak di storage/uploads/cards (tidak bisa dibuka langsung dari web).
 * Latar disimpan JPG; logo disimpan PNG agar bagian transparan tetap transparan.
 */
final class CardAssetService
{
    public const MAX_BYTES  = 3145728;   // 3 MB
    public const MAX_PIXELS = 24000000;
    public const BG_SIDE    = 1800;
    public const LOGO_SIDE  = 600;

    public static function dir(): string
    {
        return base_path('storage/uploads/cards');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32}\.(jpg|png)$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    /** Membaca $_FILES[$key] (isian berkas biasa). Null jika tidak ada. */
    public static function upload(string $key): ?array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error']) || is_array($f['error'])) {
            return null;
        }
        return [
            'name'     => (string) ($f['name'] ?? ''),
            'tmp_name' => (string) ($f['tmp_name'] ?? ''),
            'error'    => (int) $f['error'],
            'size'     => (int) ($f['size'] ?? 0),
        ];
    }

    /**
     * @param string $kind 'background' atau 'logo'
     * @return string|null nama berkas tersimpan; null jika tidak ada unggahan atau gagal (lihat $error)
     */
    public static function save(?array $file, string $kind, ?string &$error = null): ?string
    {
        $error = null;
        if ($file === null || $file['error'] === UPLOAD_ERR_NO_FILE) {
            return null;
        }
        if ($file['error'] === UPLOAD_ERR_INI_SIZE || $file['error'] === UPLOAD_ERR_FORM_SIZE) {
            $error = 'Berkas melebihi batas unggah PHP. Kecilkan gambar (maksimal 3 MB) atau naikkan upload_max_filesize di php.ini.';
            return null;
        }
        if ($file['error'] !== UPLOAD_ERR_OK) {
            $error = 'Gagal diunggah (kode ' . $file['error'] . '). Coba lagi.';
            return null;
        }
        if ($file['size'] > self::MAX_BYTES) {
            $error = 'Gambar terlalu besar. Maksimal 3 MB.';
            return null;
        }
        if (!is_uploaded_file($file['tmp_name'])) {
            $error = 'Berkas unggahan tidak valid.';
            return null;
        }
        if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg') || !function_exists('imagepng')) {
            $error = 'Ekstensi GD di PHP belum aktif.';
            return null;
        }

        $info = @getimagesize($file['tmp_name']);
        if ($info === false || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true)) {
            $error = 'Berkas harus berupa gambar JPG, PNG, atau WEBP.';
            return null;
        }
        $w = (int) $info[0];
        $h = (int) $info[1];
        if ($w < 1 || $h < 1 || $w * $h > self::MAX_PIXELS) {
            $error = 'Resolusi gambar terlalu besar. Kecilkan lalu coba lagi.';
            return null;
        }

        @ini_set('memory_limit', '256M');
        $raw = file_get_contents($file['tmp_name']);
        $src = $raw === false ? false : @imagecreatefromstring($raw);
        if ($src === false) {
            $error = 'Gambar rusak atau format tidak didukung.';
            return null;
        }

        $isLogo = $kind === 'logo';
        $max    = $isLogo ? self::LOGO_SIDE : self::BG_SIDE;
        $scale  = min(1.0, $max / max($w, $h));
        $nw = max(1, (int) round($w * $scale));
        $nh = max(1, (int) round($h * $scale));
        $dst = imagecreatetruecolor($nw, $nh);
        if ($isLogo) {
            imagealphablending($dst, false);
            imagesavealpha($dst, true);
            imagefill($dst, 0, 0, (int) imagecolorallocatealpha($dst, 0, 0, 0, 127));
        } else {
            imagefill($dst, 0, 0, (int) imagecolorallocate($dst, 255, 255, 255));
        }
        imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);

        if (!is_dir(self::dir())) {
            @mkdir(self::dir(), 0775, true);
        }
        $name = bin2hex(random_bytes(16)) . ($isLogo ? '.png' : '.jpg');
        $ok = $isLogo ? imagepng($dst, self::path($name), 6) : imagejpeg($dst, self::path($name), 88);
        imagedestroy($src);
        imagedestroy($dst);

        if (!$ok) {
            $error = 'Gambar gagal disimpan. Periksa izin folder storage/uploads.';
            return null;
        }
        return $name;
    }

    /** Menggandakan berkas dengan nama acak baru (dipakai saat menyalin desain). */
    public static function copy(?string $name): ?string
    {
        if ($name === null || !self::isValidName($name) || !is_file(self::path($name))) {
            return null;
        }
        $ext = pathinfo($name, PATHINFO_EXTENSION);
        $new = bin2hex(random_bytes(16)) . '.' . $ext;
        return @copy(self::path($name), self::path($new)) ? $new : null;
    }

    public static function delete(?string $name): void
    {
        if ($name !== null && self::isValidName($name)) {
            $p = self::path($name);
            if (is_file($p)) {
                @unlink($p);
            }
        }
    }

    /** @param string[] $names */
    public static function deleteMany(array $names): void
    {
        foreach ($names as $n) {
            self::delete((string) $n);
        }
    }
}
'@

# =====================================================================
#  FILE BARU - CONTROLLER
# =====================================================================

$F_CardController = @'
<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\CardDesign;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\CardAssetService;

final class CardController
{
    private const SAMPLES = [
        ['name' => 'Ahmad Fauzi Ramadhan', 'class' => 'XI IPA 2',  'nis' => '2024-0123'],
        ['name' => 'Siti Nurhaliza',       'class' => 'X IPS 1',   'nis' => '2025-0045'],
        ['name' => 'Budi Santoso',         'class' => 'XII IPA 1', 'nis' => '2023-0210'],
        ['name' => 'Dewi Anggraini',       'class' => 'XI IPS 3',  'nis' => '2024-0178'],
        ['name' => 'Rizky Pratama',        'class' => 'X IPA 4',   'nis' => '2025-0099'],
        ['name' => 'Putri Maharani',       'class' => 'XII IPS 2', 'nis' => '2023-0301'],
        ['name' => 'Muhammad Iqbal',       'class' => 'XI IPA 3',  'nis' => '2024-0152'],
        ['name' => 'Nabila Zahra',         'class' => 'X IPS 2',   'nis' => '2025-0067'],
        ['name' => 'Fajar Nugraha',        'class' => 'XII IPA 3', 'nis' => '2023-0254'],
        ['name' => 'Alya Safitri',         'class' => 'XI IPS 1',  'nis' => '2024-0189'],
    ];

    public function edit(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        View::render('cards/edit', [
            'title'   => 'Desain Kartu Login',
            'e'       => $e,
            'design'  => CardDesign::forElection($eid),
            'sources' => CardDesign::otherWithDesign($eid),
            'sample'  => self::sampleCards((string) $e['election_name'], 1)[0],
        ], 'main');
    }

    public function save(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/card';
        $cur  = CardDesign::forElection($eid);
        $errors = [];

        $d = [
            'orientation'  => Input::str('orientation') === 'portrait' ? 'portrait' : 'landscape',
            'qr_side'      => Input::str('qr_side') === 'left' ? 'left' : 'right',
            'bg_color'     => self::color('bg_color', 'Warna latar', $errors),
            'text_color'   => self::color('text_color', 'Warna teks', $errors),
            'accent_color' => self::color('accent_color', 'Warna aksen', $errors),
            'show_name'    => Input::flag('show_name') ? 1 : 0,
            'show_class'   => Input::flag('show_class') ? 1 : 0,
            'show_nis'     => Input::flag('show_nis') ? 1 : 0,
            'show_election' => Input::flag('show_election') ? 1 : 0,
        ];

        $overlay = Input::str('overlay_pct');
        if ($overlay === '' || !ctype_digit($overlay) || (int) $overlay > 80) {
            $errors[] = 'Kegelapan lapisan latar harus 0-80.';
            $overlay = '35';
        }
        $d['overlay_pct'] = (int) $overlay;

        $title    = Input::str('title');
        $subtitle = Input::str('subtitle');
        $footer   = Input::str('footer_text');
        if (mb_strlen($title) > 60)    { $errors[] = 'Judul maksimal 60 karakter.'; }
        if (mb_strlen($subtitle) > 80) { $errors[] = 'Sub judul maksimal 80 karakter.'; }
        if (mb_strlen($footer) > 120)  { $errors[] = 'Catatan bawah maksimal 120 karakter.'; }
        $d['title']       = $title;
        $d['subtitle']    = $subtitle !== '' ? $subtitle : null;
        $d['footer_text'] = $footer !== '' ? $footer : null;

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        // Gambar: latar dan logo
        $oldFiles = [];
        $newFiles = [];
        $uploadErrors = [];
        $labels = ['background' => 'Gambar latar', 'logo' => 'Logo'];
        foreach (['background' => 'background_path', 'logo' => 'logo_path'] as $kind => $col) {
            $d[$col] = $cur[$col];
            if ($d[$col] !== null && Input::flag('remove_' . $kind)) {
                $oldFiles[] = (string) $d[$col];
                $d[$col] = null;
            }
            $err = null;
            $saved = CardAssetService::save(CardAssetService::upload($kind), $kind, $err);
            if ($err !== null) {
                $uploadErrors[] = $labels[$kind] . ': ' . $err;
            } elseif ($saved !== null) {
                $newFiles[] = $saved;
                if ($d[$col] !== null) {
                    $oldFiles[] = (string) $d[$col];
                }
                $d[$col] = $saved;
            }
        }

        try {
            CardDesign::save($eid, $d);
        } catch (\Throwable $ex) {
            error_log('[card] ' . $ex->getMessage());
            CardAssetService::deleteMany($newFiles);
            flash('error', 'Desain gagal disimpan. Coba lagi.');
            redirect($back);
        }

        CardAssetService::deleteMany($oldFiles);   // gambar lama dihapus hanya setelah data baru tersimpan
        AuditService::log('card_design_saved', 'election', (string) $eid, 'Menyimpan desain kartu login ' . $e['election_code']);
        flash('success', 'Desain kartu disimpan.');
        if ($uploadErrors) {
            flash('error', implode("\n", $uploadErrors));
        }
        redirect($back);
    }

    public function copy(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/card';
        $srcId = Input::str('source_id');
        $src   = ctype_digit($srcId) && (int) $srcId !== $eid ? CardDesign::forElection((int) $srcId) : null;
        if ($src === null || !$src['exists']) {
            flash('error', 'Pilih pemilihan sumber yang sudah punya desain.');
            redirect($back);
        }

        $cur = CardDesign::forElection($eid);
        $d = $src;
        $d['background_path'] = CardAssetService::copy($src['background_path']);
        $d['logo_path']       = CardAssetService::copy($src['logo_path']);
        $new = array_values(array_filter([$d['background_path'], $d['logo_path']], static fn($f) => $f !== null));

        try {
            CardDesign::save($eid, $d);
        } catch (\Throwable $ex) {
            error_log('[card] ' . $ex->getMessage());
            CardAssetService::deleteMany($new);
            flash('error', 'Desain gagal disalin.');
            redirect($back);
        }

        CardAssetService::deleteMany(array_values(array_filter([$cur['background_path'], $cur['logo_path']], static fn($f) => $f !== null)));
        AuditService::log('card_design_copied', 'election', (string) $eid, 'Menyalin desain kartu ke ' . $e['election_code'] . ' dari pemilihan #' . (int) $srcId);
        flash('success', 'Desain disalin. Anda bisa mengubahnya lagi di bawah.');
        redirect($back);
    }

    public function reset(string $id): void
    {
        $e = $this->election($id);
        $files = CardDesign::delete((int) $e['id']);
        CardAssetService::deleteMany($files);
        AuditService::log('card_design_reset', 'election', (string) $e['id'], 'Mengembalikan desain kartu ke awal ' . $e['election_code']);
        flash('success', 'Desain dikembalikan ke tampilan awal.');
        redirect('/elections/' . (int) $e['id'] . '/card');
    }

    public function printSample(string $id): void
    {
        $e      = $this->election($id);
        $design = CardDesign::forElection((int) $e['id']);
        View::render('cards/print', [
            'title'     => 'Cetak Contoh Kartu',
            'e'         => $e,
            'design'    => $design,
            'cards'     => self::sampleCards((string) $e['election_name'], $design['orientation'] === 'portrait' ? 9 : 10),
            'designCss' => url('/elections/' . (int) $e['id'] . '/card.css') . '?v=' . rawurlencode((string) $design['updated_at']),
        ], 'print');
    }

    /** Stylesheet warna desain. Semua nilai warna sudah divalidasi (#rrggbb) sebelum ditulis. */
    public function css(string $id): void
    {
        $e = $this->election($id);
        $d = CardDesign::forElection((int) $e['id']);
        $bg = (string) $d['bg_color'];
        $tx = (string) $d['text_color'];
        $ac = (string) $d['accent_color'];
        $r = hexdec(substr($bg, 1, 2));
        $g = hexdec(substr($bg, 3, 2));
        $b = hexdec(substr($bg, 5, 2));
        $alpha = round(((int) $d['overlay_pct']) / 100, 2);
        $c = '.vcard-e' . (int) $e['id'];

        session_write_close();
        header('Content-Type: text/css; charset=utf-8');
        header('Cache-Control: private, max-age=3600');
        header('X-Content-Type-Options: nosniff');
        echo $c . ' { background-color: ' . $bg . '; color: ' . $tx . '; }' . "\n";
        echo $c . ' .vcard-overlay { background-color: rgba(' . $r . ', ' . $g . ', ' . $b . ', ' . $alpha . '); }' . "\n";
        echo $c . ' .vcard-head { border-bottom-color: ' . $ac . '; }' . "\n";
        echo $c . ' .vcard-qr { border-color: ' . $ac . '; }' . "\n";
        echo $c . ' .vcard-election { color: ' . $ac . '; }' . "\n";
        exit;
    }

    public function media(string $name): void
    {
        if (!CardAssetService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = CardAssetService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();
        header('Content-Type: ' . (str_ends_with($name, '.png') ? 'image/png' : 'image/jpeg'));
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    // ------------------------------------------------------------------

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function color(string $key, string $label, array &$errors): string
    {
        $v = strtolower(Input::str($key));
        if (!CardDesign::isHex($v)) {
            $errors[] = $label . ' tidak valid.';
            return (string) CardDesign::DEFAULTS[$key];
        }
        return $v;
    }

    private static function sampleCards(string $electionName, int $count): array
    {
        $qr  = CardDesign::placeholderQr();
        $out = [];
        for ($i = 0; $i < $count; $i++) {
            $s = self::SAMPLES[$i % count(self::SAMPLES)];
            $out[] = $s + ['election' => $electionName, 'qr_html' => $qr];
        }
        return $out;
    }
}
'@

# =====================================================================
#  FILE BARU - TAMPILAN
# =====================================================================

$V_CardPartial = @'
<?php // NESTA-FASE04C
/**
 * Satu kartu login. Dipakai oleh editor, halaman cetak contoh, dan (Fase 05) cetak kartu asli.
 * Variabel: $design (CardDesign::forElection), $card (name, class, nis, election, qr_html), $eid, $preview (bool)
 */
$o     = ($design['orientation'] ?? '') === 'portrait' ? 'portrait' : 'landscape';
$side  = ($design['qr_side'] ?? '') === 'left' ? 'left' : 'right';
$bgF   = $design['background_path'] ?? null;
$logoF = $design['logo_path'] ?? null;
$prev  = !empty($preview);
$meta  = [];
if ((int) $design['show_class'] === 1 && !empty($card['class'])) { $meta[] = (string) $card['class']; }
if ((int) $design['show_nis'] === 1 && !empty($card['nis']))     { $meta[] = 'NIS ' . $card['nis']; }
$title = (string) $design['title'];
$sub   = (string) ($design['subtitle'] ?? '');
$foot  = (string) ($design['footer_text'] ?? '');
$showElection = (int) $design['show_election'] === 1 && !empty($card['election']);
?>
<div class="vcard vcard-<?= $o ?> vcard-qr-<?= $side ?> vcard-e<?= (int) $eid ?>"<?= $prev ? ' id="vcard-preview" data-name="' . e($card['name']) . '" data-class="' . e($card['class']) . '" data-nis="' . e($card['nis']) . '" data-election="' . e($card['election']) . '"' : '' ?>>
  <?php if ($bgF || $prev): ?>
    <img class="vcard-bgimg" alt="" data-role="bgimg"<?= $bgF ? ' src="' . e(url('/cards/media/' . $bgF)) . '"' : ' hidden' ?>>
  <?php endif; ?>
  <div class="vcard-overlay" data-role="overlay"></div>
  <div class="vcard-body">
    <div class="vcard-head" data-role="head">
      <?php if ($logoF || $prev): ?>
        <img class="vcard-logo" alt="" data-role="logo"<?= $logoF ? ' src="' . e(url('/cards/media/' . $logoF)) . '"' : ' hidden' ?>>
      <?php endif; ?>
      <div class="vcard-titles">
        <div class="vcard-title" data-role="title"<?= $title === '' ? ' hidden' : '' ?>><?= e($title) ?></div>
        <div class="vcard-sub" data-role="subtitle"<?= $sub === '' ? ' hidden' : '' ?>><?= e($sub) ?></div>
      </div>
    </div>
    <div class="vcard-main">
      <div class="vcard-info">
        <div class="vcard-name" data-role="name"<?= (int) $design['show_name'] === 1 ? '' : ' hidden' ?>><?= e($card['name']) ?></div>
        <div class="vcard-meta" data-role="meta"<?= $meta ? '' : ' hidden' ?>><?= e(implode(' | ', $meta)) ?></div>
        <div class="vcard-election" data-role="election"<?= $showElection ? '' : ' hidden' ?>><?= e($card['election']) ?></div>
      </div>
      <div class="vcard-qr" data-role="qr"><?= $card['qr_html'] ?></div>
    </div>
    <div class="vcard-foot" data-role="footer"<?= $foot === '' ? ' hidden' : '' ?>><?= e($foot) ?></div>
  </div>
</div>
'@

$V_CardEdit = @'
<?php // NESTA-FASE04C
$id  = (int) $e['id'];
$v   = $design;
$ver = rawurlencode((string) $v['updated_at']);
$chk = static fn(string $k): string => (int) $v[$k] === 1 ? ' checked' : '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/card.css')) ?>">
<link rel="stylesheet" href="<?= e(url('/elections/' . $id . '/card.css')) ?>?v=<?= e($ver) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Desain Kartu Login</h2>
    <p class="text-secondary mb-0">Kartu ini dicetak untuk pemilih. Pemilih scan QR Code di kartu untuk masuk. Desain berlaku untuk pemilihan ini saja.</p>
  </div>
  <a class="btn btn-outline-light" target="_blank" rel="noopener" href="<?= e(url('/elections/' . $id . '/card/print')) ?>">Cetak Contoh (A4)</a>
</div>

<div class="row g-4">
  <div class="col-lg-6 order-lg-2">
    <div class="glass p-3 card-sticky">
      <div class="small text-secondary mb-2">Pratinjau langsung (berubah saat Anda mengedit)</div>
      <div class="vcard-preview">
        <?php
        $design  = $v;
        $card    = $sample;
        $card['qr_html'] = \App\Models\CardDesign::placeholderQr();
        $eid     = $id;
        $preview = true;
        require base_path('app/Views/cards/_card.php');
        ?>
      </div>
      <p class="small text-secondary mt-3 mb-0">
        Nama, kelas, NIS, dan QR di atas hanya contoh. Kartu asli dibuat otomatis untuk tiap pemilih di Fase 05.
        Ukuran cetak kartu: 85.6 x 54 mm (seperti kartu ATM/KTP).
      </p>
    </div>
  </div>

  <div class="col-lg-6 order-lg-1">
    <form id="card-form" method="post" action="<?= e(url('/elections/' . $id . '/card')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Tata letak</h3>
        <div class="row g-3">
          <div class="col-sm-6">
            <label for="orientation" class="form-label">Arah kartu</label>
            <select class="form-select" id="orientation" name="orientation">
              <option value="landscape"<?= $v['orientation'] === 'landscape' ? ' selected' : '' ?>>Mendatar</option>
              <option value="portrait"<?= $v['orientation'] === 'portrait' ? ' selected' : '' ?>>Tegak</option>
            </select>
          </div>
          <div class="col-sm-6">
            <label for="qr_side" class="form-label">Posisi QR Code</label>
            <select class="form-select" id="qr_side" name="qr_side">
              <option value="right"<?= $v['qr_side'] === 'right' ? ' selected' : '' ?>>Kanan / bawah</option>
              <option value="left"<?= $v['qr_side'] === 'left' ? ' selected' : '' ?>>Kiri / atas</option>
            </select>
          </div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Warna</h3>
        <div class="row g-3">
          <div class="col-4">
            <label for="bg_color" class="form-label">Latar</label>
            <input type="color" class="form-control form-control-color w-100" id="bg_color" name="bg_color" value="<?= e($v['bg_color']) ?>">
          </div>
          <div class="col-4">
            <label for="text_color" class="form-label">Teks</label>
            <input type="color" class="form-control form-control-color w-100" id="text_color" name="text_color" value="<?= e($v['text_color']) ?>">
          </div>
          <div class="col-4">
            <label for="accent_color" class="form-label">Aksen</label>
            <input type="color" class="form-control form-control-color w-100" id="accent_color" name="accent_color" value="<?= e($v['accent_color']) ?>">
          </div>
        </div>
        <div class="mt-3">
          <label for="overlay_pct" class="form-label">Lapisan di atas gambar latar: <span data-out="overlay_pct"><?= (int) $v['overlay_pct'] ?></span>%</label>
          <input type="range" class="form-range" id="overlay_pct" name="overlay_pct" min="0" max="80" step="5" value="<?= (int) $v['overlay_pct'] ?>">
          <div class="form-text">Makin besar, gambar latar makin gelap sehingga tulisan lebih mudah dibaca.</div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Gambar</h3>
        <div class="mb-3">
          <label for="background" class="form-label">Gambar latar</label>
          <?php if ($v['background_path']): ?>
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="remove_background" name="remove_background" value="1">
              <label class="form-check-label" for="remove_background">Hapus gambar latar yang sekarang</label>
            </div>
          <?php endif; ?>
          <input type="file" class="form-control" id="background" name="background" accept="image/jpeg,image/png,image/webp">
          <div class="form-text">JPG, PNG, atau WEBP, maksimal 3 MB. Ukuran ideal: perbandingan 85.6 : 54, misalnya 1012 x 638 piksel (kartu tegak: 638 x 1012).</div>
        </div>
        <div>
          <label for="logo" class="form-label">Logo</label>
          <?php if ($v['logo_path']): ?>
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="remove_logo" name="remove_logo" value="1">
              <label class="form-check-label" for="remove_logo">Hapus logo yang sekarang</label>
            </div>
          <?php endif; ?>
          <input type="file" class="form-control" id="logo" name="logo" accept="image/jpeg,image/png,image/webp">
          <div class="form-text">Disarankan PNG berlatar transparan. Maksimal 3 MB.</div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Teks</h3>
        <div class="mb-3">
          <label for="title" class="form-label">Judul</label>
          <input type="text" class="form-control" id="title" name="title" maxlength="60" value="<?= e($v['title']) ?>">
        </div>
        <div class="mb-3">
          <label for="subtitle" class="form-label">Sub judul <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="subtitle" name="subtitle" maxlength="80" value="<?= e((string) $v['subtitle']) ?>">
          <div class="form-text">Contoh: nama sekolah atau nama pemilihan.</div>
        </div>
        <div>
          <label for="footer_text" class="form-label">Catatan bawah <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="footer_text" name="footer_text" maxlength="120" value="<?= e((string) $v['footer_text']) ?>">
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Data pemilih yang tampil</h3>
        <?php foreach (['show_name' => 'Nama pemilih', 'show_class' => 'Kelas', 'show_nis' => 'NIS', 'show_election' => 'Nama pemilihan'] as $k => $label): ?>
          <div class="form-check form-switch mb-2">
            <input class="form-check-input" type="checkbox" role="switch" id="<?= e($k) ?>" name="<?= e($k) ?>" value="1"<?= $chk($k) ?>>
            <label class="form-check-label" for="<?= e($k) ?>"><?= e($label) ?></label>
          </div>
        <?php endforeach; ?>
        <div class="form-text">Mencetak nama pada kartu membuat kartu bersifat pribadi. Matikan jika kartu dibagikan acak.</div>
      </div>

      <button type="submit" class="btn btn-nesta w-100 mb-4" data-loading-text="Menyimpan...">Simpan Desain</button>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-3">Opsi lain</h3>

      <?php if ($sources): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/card/copy')) ?>" class="mb-3"
              data-confirm="Salin desain dari pemilihan itu? Desain yang sekarang akan diganti.">
          <?= csrf_field() ?>
          <label for="source_id" class="form-label">Salin desain dari pemilihan lain</label>
          <div class="input-group">
            <select class="form-select" id="source_id" name="source_id">
              <?php foreach ($sources as $s): ?>
                <option value="<?= (int) $s['id'] ?>"><?= e($s['election_name']) ?></option>
              <?php endforeach; ?>
            </select>
            <button type="submit" class="btn btn-outline-light">Salin</button>
          </div>
        </form>
      <?php endif; ?>

      <?php if ($v['exists']): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/card/reset')) ?>"
              data-confirm="Kembalikan desain ke tampilan awal? Gambar latar dan logo akan dihapus.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-danger">Kembalikan ke desain awal</button>
        </form>
      <?php else: ?>
        <p class="small text-secondary mb-0">Belum ada desain tersimpan. Yang tampil sekarang adalah desain awal.</p>
      <?php endif; ?>
    </div>
  </div>
</div>

<script src="<?= e(url('/assets/js/card.js')) ?>"></script>
'@

$V_CardPrint = @'
<?php // NESTA-FASE04C
$id  = (int) $e['id'];
$eid = $id;
$o   = $design['orientation'] === 'portrait' ? 'portrait' : 'landscape';
$preview = false;
?>
<div class="no-print p-3 d-flex flex-wrap gap-2 align-items-center border-bottom bg-light">
  <button type="button" class="btn btn-primary btn-sm" data-print>Cetak</button>
  <a class="btn btn-outline-secondary btn-sm" href="<?= e(url('/elections/' . $id . '/card')) ?>">&larr; Kembali ke desain</a>
  <span class="small text-secondary">
    Kertas A4, skala 100% ("Actual size"), margin "Default" atau "None". Ini contoh dengan QR palsu untuk menguji ukuran dan tata letak cetak.
  </span>
</div>
<div class="vsheet vsheet-<?= $o ?>">
  <?php foreach ($cards as $card): ?>
    <div class="vcard-cell">
      <?php require base_path('app/Views/cards/_card.php'); ?>
    </div>
  <?php endforeach; ?>
</div>
'@

$V_LayoutPrint = @'
<?php // NESTA-FASE04C ?>
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Cetak') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/card.css')) ?>" rel="stylesheet">
<?php if (!empty($designCss)): ?>
<link href="<?= e($designCss) ?>" rel="stylesheet">
<?php endif; ?>
</head>
<body class="print-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/card.js')) ?>"></script>
</body>
</html>
'@

# =====================================================================
#  FILE BARU - CSS DAN JAVASCRIPT
# =====================================================================

$A_CardCss = @'
/* NESTA-FASE04C - bentuk kartu login. Satuan em: 1em = 3.2mm saat dicetak, sehingga kartu = 85.6 x 54 mm. */
.vcard {
  position: relative; box-sizing: border-box; overflow: hidden;
  width: 26.75em; height: 16.875em; font-size: 3.2mm; line-height: 1.25;
  border-radius: .6em; background-color: #0b1020; color: #ffffff;
  font-family: system-ui, -apple-system, 'Segoe UI', Arial, sans-serif;
  -webkit-print-color-adjust: exact; print-color-adjust: exact;
}
.vcard-portrait { width: 16.875em; height: 26.75em; }
.vcard-bgimg { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; }
.vcard-overlay { position: absolute; inset: 0; }
.vcard-body { position: relative; box-sizing: border-box; height: 100%; padding: 1em 1.1em; display: flex; flex-direction: column; }

.vcard-head { display: flex; align-items: center; gap: .7em; padding-bottom: .6em; border-bottom-width: .12em; border-bottom-style: solid; border-bottom-color: #38bdf8; }
.vcard-logo { height: 2.6em; max-width: 5em; object-fit: contain; }
.vcard-title { font-weight: 800; font-size: 1.15em; letter-spacing: .06em; text-transform: uppercase; }
.vcard-sub { font-size: .8em; opacity: .9; }

.vcard-main { flex: 1; min-height: 0; display: flex; align-items: center; justify-content: space-between; gap: 1em; padding: .5em 0; }
.vcard-landscape.vcard-qr-left .vcard-main { flex-direction: row-reverse; }
.vcard-portrait .vcard-main { flex-direction: column; justify-content: center; text-align: center; }
.vcard-portrait.vcard-qr-left .vcard-main { flex-direction: column-reverse; }

.vcard-info { flex: 1; min-width: 0; }
.vcard-name { font-size: 1.25em; font-weight: 700; overflow-wrap: anywhere; }
.vcard-meta { font-size: .9em; opacity: .9; margin-top: .2em; }
.vcard-election { font-size: .78em; font-weight: 600; margin-top: .6em; color: #38bdf8; }

.vcard-qr {
  flex: 0 0 auto; box-sizing: border-box; width: 7.6em; height: 7.6em; padding: .35em;
  background: #ffffff; border-radius: .4em; border-width: .15em; border-style: solid; border-color: #38bdf8;
}
.vcard-portrait .vcard-qr { width: 8.6em; height: 8.6em; }
.vcard-qr svg, .vcard-qr img { display: block; width: 100%; height: 100%; }

.vcard-foot { font-size: .62em; opacity: .9; text-align: center; padding-top: .5em; }

/* Editor */
.vcard-preview { display: flex; justify-content: center; }
.vcard-preview .vcard { font-size: min(14px, 3.4vw); box-shadow: 0 10px 30px rgba(0, 0, 0, .4); }
@media (min-width: 992px) { .card-sticky { position: sticky; top: 16px; } }

/* Halaman cetak */
@page { size: A4; margin: 6mm; }
.print-body { background: #ffffff; }
.vsheet { display: grid; gap: 3mm; justify-content: center; padding: 4mm 0; }
.vsheet-landscape { grid-template-columns: repeat(2, 85.6mm); }
.vsheet-portrait  { grid-template-columns: repeat(3, 54mm); }
.vcard-cell { width: max-content; break-inside: avoid; outline: .1mm dashed #bbbbbb; }
@media print {
  .no-print { display: none !important; }
  .vsheet { padding: 0; }
}
'@

$A_CardJs = @'
// NESTA-FASE04C
document.addEventListener('DOMContentLoaded', function () {
  // Tombol Cetak di halaman cetak contoh
  var printBtn = document.querySelector('[data-print]');
  if (printBtn) {
    printBtn.addEventListener('click', function () { window.print(); });
  }

  var form = document.getElementById('card-form');
  var card = document.getElementById('vcard-preview');
  if (!form || !card) { return; }

  function field(name) { return form.elements[name]; }
  function part(r) { return card.querySelector('[data-role="' + r + '"]'); }
  function rgb(hex) {
    var h = String(hex || '#000000').replace('#', '');
    return [parseInt(h.substr(0, 2), 16) || 0, parseInt(h.substr(2, 2), 16) || 0, parseInt(h.substr(4, 2), 16) || 0];
  }
  function setText(r, value) {
    var el = part(r);
    if (!el) { return; }
    el.textContent = value;
    el.hidden = (value === '');
  }

  function update() {
    var land = field('orientation').value !== 'portrait';
    card.classList.toggle('vcard-landscape', land);
    card.classList.toggle('vcard-portrait', !land);
    var left = field('qr_side').value === 'left';
    card.classList.toggle('vcard-qr-left', left);
    card.classList.toggle('vcard-qr-right', !left);

    var bg = field('bg_color').value, tx = field('text_color').value, ac = field('accent_color').value;
    card.style.backgroundColor = bg;
    card.style.color = tx;
    part('overlay').style.backgroundColor = 'rgba(' + rgb(bg).join(',') + ',' + (field('overlay_pct').value / 100) + ')';
    part('head').style.borderBottomColor = ac;
    part('qr').style.borderColor = ac;
    part('election').style.color = ac;

    var out = form.querySelector('[data-out="overlay_pct"]');
    if (out) { out.textContent = field('overlay_pct').value; }

    setText('title', field('title').value.trim());
    setText('subtitle', field('subtitle').value.trim());
    setText('footer', field('footer_text').value.trim());

    var nameEl = part('name');
    nameEl.hidden = !field('show_name').checked;

    var meta = [];
    if (field('show_class').checked && card.dataset.class) { meta.push(card.dataset.class); }
    if (field('show_nis').checked && card.dataset.nis) { meta.push('NIS ' + card.dataset.nis); }
    setText('meta', meta.join(' | '));

    var el = part('election');
    el.hidden = !(field('show_election').checked && card.dataset.election);
  }

  // Pratinjau gambar yang baru dipilih (dibaca di browser, belum diunggah)
  function watchImage(inputName, roleName, removeName) {
    var input = field(inputName);
    var img = part(roleName);
    var remove = field(removeName);
    if (!input || !img) { return; }
    input.addEventListener('change', function () {
      var file = input.files && input.files[0];
      if (!file) { return; }
      var reader = new FileReader();
      reader.onload = function () {
        img.src = reader.result;
        img.hidden = false;
        if (remove) { remove.checked = false; }
      };
      reader.readAsDataURL(file);
    });
    if (remove) {
      remove.addEventListener('change', function () {
        if (remove.checked) { img.hidden = true; }
        else if (img.getAttribute('src')) { img.hidden = false; }
      });
    }
  }

  watchImage('background', 'bgimg', 'remove_background');
  watchImage('logo', 'logo', 'remove_logo');

  form.addEventListener('input', update);
  form.addEventListener('change', update);
  update();
});
'@

# =====================================================================
#  TAMBALAN
# =====================================================================

$P_ShowOld = @'
<?php if ($status !== 'published'): ?>
'@
$P_ShowNew = @'
<a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/card')) ?>">Kartu Login</a>
      <?php if ($status !== 'published'): ?>
'@

$P_CtrlOld1 = @'
$photos = Candidate::photosOfElection((int) $row['id']);
'@
$P_CtrlNew1 = @'
$photos = Candidate::photosOfElection((int) $row['id']);
        $cardFiles = \App\Models\CardDesign::files((int) $row['id']);
'@
$P_CtrlOld2 = @'
flash('success', 'Pemilihan dihapus.');
'@
$P_CtrlNew2 = @'
\App\Services\CardAssetService::deleteMany($cardFiles);
        flash('success', 'Pemilihan dihapus.');
'@

$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew = @'


    // ---- Fase 04C: desain kartu login (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections/{id}/card',         'CardController@edit',        ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/card',         'CardController@save',        ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/card/copy',    'CardController@copy',        ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/card/reset',   'CardController@reset',       ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/card/print',   'CardController@printSample', ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/card.css',     'CardController@css',         ['auth', 'role:super_admin,admin']],
    ['GET',  '/cards/media/{name}',          'CardController@media',       ['auth', 'role:super_admin,admin']],
];

'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 04...' 900
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('app\Models\Election.php','app\Controllers\ElectionController.php','app\Views\elections\show.php','app\Views\layouts\main.php','app\Helpers\Input.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 04 belum lengkap.'); throw ('File hilang: ' + $need) }
    }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    if (-not $mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $mysql)

    $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
    $t = Invoke-Native $mysql ($my + @('-N','-B','-e','SELECT COUNT(*) FROM nesta_evoting.elections;'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Database terhubung'

    if ($php) {
        $gd = (Invoke-Native $php @('-r', "echo (function_exists('imagecreatefromstring') && function_exists('imagepng') && function_exists('imagejpeg')) ? 'ok' : 'no';")).Output.Trim()
        if ($gd -eq 'ok') { Say-Ok 'Ekstensi GD aktif (dibutuhkan untuk gambar latar dan logo)' }
        else { Say-Warn 'Ekstensi GD belum aktif: gambar latar dan logo tidak bisa diunggah. Aktifkan lewat Laragon > Menu > PHP > Extensions > gd.' }
        $lim = (Invoke-Native $php @('-r', "echo ini_get('upload_max_filesize') . ' / ' . ini_get('post_max_size');")).Output.Trim()
        Say-Info ('Batas unggah PHP (upload_max_filesize / post_max_size): ' + $lim + '  (gambar kartu maksimal 3M; naikkan jika perlu)')
    }
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Menyiapkan database dan folder'
    # -------------------------------------------------------------
    Mysql-Run "CREATE TABLE IF NOT EXISTS nesta_evoting.card_designs (id INT UNSIGNED NOT NULL AUTO_INCREMENT, election_id INT UNSIGNED NOT NULL, orientation ENUM('landscape','portrait') NOT NULL DEFAULT 'landscape', bg_color CHAR(7) NOT NULL DEFAULT '#0b1020', text_color CHAR(7) NOT NULL DEFAULT '#ffffff', accent_color CHAR(7) NOT NULL DEFAULT '#38bdf8', overlay_pct TINYINT UNSIGNED NOT NULL DEFAULT 35, background_path VARCHAR(255) NULL, logo_path VARCHAR(255) NULL, title VARCHAR(60) NOT NULL DEFAULT 'KARTU PEMILIH', subtitle VARCHAR(80) NULL, footer_text VARCHAR(120) NULL, qr_side ENUM('left','right') NOT NULL DEFAULT 'right', show_name TINYINT(1) NOT NULL DEFAULT 1, show_class TINYINT(1) NOT NULL DEFAULT 1, show_nis TINYINT(1) NOT NULL DEFAULT 1, show_election TINYINT(1) NOT NULL DEFAULT 1, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP, PRIMARY KEY (id), UNIQUE KEY uq_card_election (election_id), CONSTRAINT fk_card_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;"
    $cnt = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='nesta_evoting' AND table_name='card_designs';"
    if ($cnt -eq '1') { Say-Ok 'Tabel card_designs siap' } else { throw 'Tabel card_designs gagal dibuat.' }

    foreach ($d in @('app/Views/cards','app/Views/layouts','app/Services','app/Models','app/Controllers','public/assets/css','public/assets/js','storage/uploads/cards')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 30 'Database dan folder siap'; $pct = 30

    # -------------------------------------------------------------
    Show-Step 3 'Menulis dan menambal file'
    # -------------------------------------------------------------
    Write-Full 'app/Models/CardDesign.php'              $F_CardDesignModel   'Model desain kartu: baca, simpan, salin, QR contoh'
    Write-Full 'app/Services/CardAssetService.php'      $F_CardAssetService  'Unggah gambar latar dan logo dengan aman'
    Write-Full 'app/Controllers/CardController.php'     $F_CardController    'Halaman editor, simpan, salin, reset, cetak contoh, stylesheet warna, tampil gambar'
    Write-Full 'app/Views/cards/_card.php'              $V_CardPartial       'Bentuk satu kartu (dipakai editor, cetak contoh, dan Fase 05)'
    Write-Full 'app/Views/cards/edit.php'               $V_CardEdit          'Halaman editor desain dengan pratinjau langsung'
    Write-Full 'app/Views/cards/print.php'              $V_CardPrint         'Halaman cetak contoh A4'
    Write-Full 'app/Views/layouts/print.php'            $V_LayoutPrint       'Kerangka halaman cetak (tanpa menu)'
    Write-Full 'public/assets/css/card.css'             $A_CardCss           'Gaya kartu, pratinjau, dan lembar cetak'
    Write-Full 'public/assets/js/card.js'               $A_CardJs            'Pratinjau langsung dan tombol cetak'

    Patch-File 'app/Views/elections/show.php' $P_ShowOld $P_ShowNew 'Tombol "Kartu Login" di bagian atas halaman pemilihan'
    Patch-File 'app/Controllers/ElectionController.php' $P_CtrlOld1 $P_CtrlNew1 'Method destroy(): mencatat gambar kartu sebelum pemilihan dihapus'
    Patch-File 'app/Controllers/ElectionController.php' $P_CtrlOld2 $P_CtrlNew2 'Method destroy(): menghapus gambar kartu dari disk setelah pemilihan terhapus'
    Patch-File 'routes/web.php' $P_RoutesRegex $P_RoutesNew 'Ditambah 7 rute di bagian paling bawah (card, card/print, card.css, cards/media)' -Regex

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
    Show-Step 5 'Uji cepat lewat Apache'
    # -------------------------------------------------------------
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    Show-Spin 'Menghubungi Apache...' 900
    foreach ($u in $candidates) {
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/elections/1/card','/elections/1/card/print','/elections/1/card.css','/cards/media/0123456789abcdef0123456789abcdef.jpg')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($asset in @('/assets/css/card.css','/assets/js/card.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') } else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji di balik login (editor, unggah gambar, cetak contoh) dilakukan manual, lihat daftar uji di chat.'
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
    Move-Bar $pct 100 'Fase 04C selesai'; $pct = 100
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
        'FASE 04C SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Buka sebuah pemilihan, lalu klik tombol "Kartu Login".',
        'Atur desain, lihat pratinjau, klik "Cetak Contoh (A4)" untuk uji cetak.',
        'QR di kartu masih CONTOH. QR asli dibuat di Fase 05.'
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
    Write-Typing '  Berikutnya: Fase 05 - Pemilih dan QR Code.' 'Cyan' 14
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
