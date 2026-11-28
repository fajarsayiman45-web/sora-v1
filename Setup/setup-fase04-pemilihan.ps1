<#
.SYNOPSIS
    NESTA E-VOTING - Fase 04: Multi-Election dan Calon

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 - 03:
      - Daftar, buat, ubah, hapus pemilihan (banyak pemilihan sekaligus)
      - Alur status: Draf -> Terjadwal -> Berlangsung -> Ditutup
      - Pilihan di surat suara: calon perorangan atau pasangan (ketua + wakil)
      - Unggah foto calon yang aman (diperiksa, diperkecil, nama acak)
      - Pengaturan pemilihan (hasil publik, countdown, suara, efek)
      - Daftar periksa "siap dijadwalkan"
      - Menu Pemilihan untuk Super Admin dan Admin/Panitia

    File Fase 02/03 yang diubah dicadangkan dulu ke storage\cache\backup-fase04-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase04-pemilihan.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 04' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames    = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Counts    = @{ New = 0; Updated = 0; Skipped = 0 }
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
    Write-Typing 'FASE 04  |  Multi-Election dan Calon' 'White' 14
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
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase04-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    Copy-Item $FullPath $dest -Force
}
function Write-ProjectFile { param([string]$Rel,[string]$Content,[string]$Note='')
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)

    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        $isStub = ($old -match 'Dibuat otomatis oleh installer') -or ($old -match 'Akan diisi mulai Fase')
        $isMine = ($old -match 'NESTA-FASE0[234]')
        if (-not ($isStub -or $isMine -or $Force)) {
            Write-Host ('  [=] {0}  (sudah ada dan berbeda, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak ditimpa. Jalankan ulang dengan -Force jika ingin diganti (file lama dicadangkan).")
            $script:Counts.Skipped++
            return
        }
        if ($old -eq $Content) {
            Write-Host ('  [=] {0}  (sudah sama)' -f $Rel) -ForegroundColor DarkGray
            $script:Counts.Skipped++
            [void]$script:Written.Add($full)
            return
        }
        if (-not $isStub) { Backup-ProjectFile $full $Rel }
        [System.IO.File]::WriteAllText($full, $Content, $enc)
        if ($isStub) {
            Write-Host ('  [+] {0}  (kerangka kosong diisi)' -f $Rel) -ForegroundColor Green
            $script:Counts.New++
            [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIISI'; Rel = $Rel; Note = $Note })
        }
        else {
            Write-Host ('  [~] {0}  (DIUBAH)' -f $Rel) -ForegroundColor Yellow
            $script:Counts.Updated++
            [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIUBAH'; Rel = $Rel; Note = $Note })
        }
    }
    else {
        [System.IO.File]::WriteAllText($full, $Content, $enc)
        Write-Host ('  [+] {0}  (baru)' -f $Rel) -ForegroundColor Green
        $script:Counts.New++
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'BARU'; Rel = $Rel; Note = $Note })
    }
    [void]$script:Written.Add($full)
    Pause-Ms 18
}

# =====================================================================
#  ISI FILE - ROUTE
# =====================================================================

$F_Routes = @'
<?php
// NESTA-FASE04
// Format: [metode, alamat, 'Controller@method', [middleware]]
// Middleware: auth, guest, csrf, role:nama_peran1,nama_peran2
return [
    // ---- Fase 02: login dan hak akses ----
    ['GET',  '/',                 'AuthController@home',               []],
    ['GET',  '/login',            'AuthController@showLogin',          ['guest']],
    ['POST', '/login',            'AuthController@login',              ['guest', 'csrf']],
    ['POST', '/logout',           'AuthController@logout',             ['auth', 'csrf']],
    ['GET',  '/password/change',  'AuthController@showChangePassword', ['auth']],
    ['POST', '/password/change',  'AuthController@changePassword',     ['auth', 'csrf']],
    ['GET',  '/dashboard',        'DashboardController@index',         ['auth', 'role:super_admin,admin,kepala_sekolah']],

    // ---- Fase 03: kelola akun (hanya Super Admin) ----
    ['GET',  '/users',                      'UserController@index',         ['auth', 'role:super_admin']],
    ['GET',  '/users/create',               'UserController@create',        ['auth', 'role:super_admin']],
    ['POST', '/users',                      'UserController@store',         ['auth', 'role:super_admin', 'csrf']],
    ['GET',  '/users/{id}/edit',            'UserController@edit',          ['auth', 'role:super_admin']],
    ['POST', '/users/{id}/update',          'UserController@update',        ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/toggle',          'UserController@toggle',        ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/reset-password',  'UserController@resetPassword', ['auth', 'role:super_admin', 'csrf']],
    ['POST', '/users/{id}/clear-pin',       'UserController@clearPin',      ['auth', 'role:super_admin', 'csrf']],

    // ---- Fase 03: riwayat aktivitas (hanya Super Admin) ----
    ['GET',  '/audit',            'AuditController@index',             ['auth', 'role:super_admin']],

    // ---- Fase 03: PIN rahasia (hanya Kepala Sekolah) ----
    ['GET',  '/pin',              'PinController@show',                ['auth', 'role:kepala_sekolah']],
    ['POST', '/pin',              'PinController@save',                ['auth', 'role:kepala_sekolah', 'csrf']],

    // ---- Fase 04: pemilihan (Super Admin dan Admin/Panitia) ----
    ['GET',  '/elections',                   'ElectionController@index',   ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/create',            'ElectionController@create',  ['auth', 'role:super_admin,admin']],
    ['POST', '/elections',                   'ElectionController@store',   ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}',              'ElectionController@show',    ['auth', 'role:super_admin,admin']],
    ['GET',  '/elections/{id}/edit',         'ElectionController@edit',    ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/update',       'ElectionController@update',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/status',       'ElectionController@status',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/delete',       'ElectionController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 04: pilihan di surat suara dan calonnya ----
    ['GET',  '/elections/{id}/options/create',            'CandidateController@create',  ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/options',                   'CandidateController@store',   ['auth', 'role:super_admin,admin', 'csrf']],
    ['GET',  '/elections/{id}/options/{oid}/edit',        'CandidateController@edit',    ['auth', 'role:super_admin,admin']],
    ['POST', '/elections/{id}/options/{oid}/update',      'CandidateController@update',  ['auth', 'role:super_admin,admin', 'csrf']],
    ['POST', '/elections/{id}/options/{oid}/delete',      'CandidateController@destroy', ['auth', 'role:super_admin,admin', 'csrf']],

    // ---- Fase 04: menampilkan foto calon (file ada di storage, tidak bisa dibuka langsung) ----
    ['GET',  '/media/{name}',     'MediaController@show',              ['auth']],
];
'@

# =====================================================================
#  ISI FILE - HELPER, MODEL, SERVICE
# =====================================================================

$F_Input = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Helpers;

/** Membaca isian formulir dengan aman (selalu mengembalikan tipe yang diharapkan). */
final class Input
{
    public static function str(string $key): string
    {
        $v = $_POST[$key] ?? null;
        return is_string($v) ? trim($v) : '';
    }

    /** Untuk isian bernama seperti m_name[ketua]. */
    public static function nested(string $key, string $sub): string
    {
        $a = $_POST[$key] ?? null;
        if (!is_array($a)) {
            return '';
        }
        $v = $a[$sub] ?? null;
        return is_string($v) ? trim($v) : '';
    }

    public static function nestedFlag(string $key, string $sub): bool
    {
        $a = $_POST[$key] ?? null;
        return is_array($a) && isset($a[$sub]);
    }

    public static function flag(string $key): bool
    {
        return isset($_POST[$key]);
    }

    /** Berkas unggahan bernama seperti m_photo[ketua]. Null jika tidak ada. */
    public static function file(string $key, string $sub): ?array
    {
        $f = $_FILES[$key] ?? null;
        if (!is_array($f) || !isset($f['error']) || !is_array($f['error']) || !isset($f['error'][$sub])) {
            return null;
        }
        return [
            'name'     => (string) ($f['name'][$sub] ?? ''),
            'tmp_name' => (string) ($f['tmp_name'][$sub] ?? ''),
            'error'    => (int) $f['error'][$sub],
            'size'     => (int) ($f['size'][$sub] ?? 0),
        ];
    }
}
'@

$F_UploadService = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Services;

/**
 * Unggah foto calon. Berkas diperiksa isinya (bukan hanya namanya), digambar ulang
 * dengan GD (membuang data tersembunyi), diperkecil, lalu disimpan dengan nama acak
 * di storage/uploads/candidates (folder yang tidak bisa dibuka langsung dari web).
 */
final class UploadService
{
    public const MAX_BYTES  = 2097152;   // 2 MB
    public const MAX_PIXELS = 24000000;  // 24 megapiksel
    public const MAX_SIDE   = 800;       // sisi terpanjang hasil akhir (piksel)

    public static function dir(): string
    {
        return base_path('storage/uploads/candidates');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32}\.jpg$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    /**
     * @param array{name:string,tmp_name:string,error:int,size:int}|null $file
     * @return string|null nama berkas tersimpan; null jika tidak ada unggahan atau gagal (lihat $error)
     */
    public static function savePhoto(?array $file, ?string &$error = null): ?string
    {
        $error = null;
        if ($file === null || $file['error'] === UPLOAD_ERR_NO_FILE) {
            return null;
        }
        if ($file['error'] === UPLOAD_ERR_INI_SIZE || $file['error'] === UPLOAD_ERR_FORM_SIZE) {
            $error = 'Foto terlalu besar. Maksimal 2 MB.';
            return null;
        }
        if ($file['error'] !== UPLOAD_ERR_OK) {
            $error = 'Foto gagal diunggah (kode ' . $file['error'] . '). Coba lagi.';
            return null;
        }
        if ($file['size'] > self::MAX_BYTES) {
            $error = 'Foto terlalu besar. Maksimal 2 MB.';
            return null;
        }
        if (!is_uploaded_file($file['tmp_name'])) {
            $error = 'Berkas unggahan tidak valid.';
            return null;
        }
        if (!function_exists('imagecreatefromstring') || !function_exists('imagejpeg')) {
            $error = 'Ekstensi GD di PHP belum aktif, foto tidak dapat diproses.';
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
            $error = 'Resolusi foto terlalu besar. Kecilkan foto lalu coba lagi.';
            return null;
        }

        @ini_set('memory_limit', '256M');
        $raw = file_get_contents($file['tmp_name']);
        $src = $raw === false ? false : @imagecreatefromstring($raw);
        if ($src === false) {
            $error = 'Foto rusak atau format tidak didukung.';
            return null;
        }

        $scale = min(1.0, self::MAX_SIDE / max($w, $h));
        $nw = max(1, (int) round($w * $scale));
        $nh = max(1, (int) round($h * $scale));
        $dst = imagecreatetruecolor($nw, $nh);
        imagefill($dst, 0, 0, (int) imagecolorallocate($dst, 255, 255, 255));
        imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);

        if (!is_dir(self::dir())) {
            @mkdir(self::dir(), 0775, true);
        }
        $name = bin2hex(random_bytes(16)) . '.jpg';
        $ok = imagejpeg($dst, self::path($name), 85);
        imagedestroy($src);
        imagedestroy($dst);

        if (!$ok) {
            $error = 'Foto gagal disimpan. Periksa izin folder storage/uploads.';
            return null;
        }
        return $name;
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
}
'@

$F_ElectionModel = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Models;

final class Election
{
    public const STATUS_LABELS = [
        'draft'     => 'Draf',
        'scheduled' => 'Terjadwal',
        'active'    => 'Berlangsung',
        'closed'    => 'Ditutup',
        'published' => 'Hasil dibuka',
    ];

    public const TYPE_LABELS = [
        'individual' => 'Perorangan',
        'pair'       => 'Pasangan (Ketua dan Wakil)',
    ];

    public const SETTING_DEFAULTS = [
        'result_public'     => 1,
        'countdown_seconds' => 10,
        'enable_scan_sound' => 1,
        'enable_music'      => 1,
        'enable_effects'    => 1,
        'show_winner_anim'  => 1,
        'fullscreen_mode'   => 1,
    ];

    public static function statusLabel(string $s): string
    {
        return self::STATUS_LABELS[$s] ?? $s;
    }

    public static function typeLabel(string $t): string
    {
        return self::TYPE_LABELS[$t] ?? $t;
    }

    public static function statusBadge(string $s): string
    {
        return [
            'draft'     => 'text-bg-secondary',
            'scheduled' => 'text-bg-info',
            'active'    => 'text-bg-success',
            'closed'    => 'text-bg-warning',
            'published' => 'text-bg-primary',
        ][$s] ?? 'text-bg-secondary';
    }

    public static function all(): array
    {
        $sql = 'SELECT e.*,
                  (SELECT COUNT(*) FROM ballot_options b WHERE b.election_id = e.id AND b.is_active = 1) AS option_count,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count
                FROM elections e ORDER BY e.created_at DESC, e.id DESC';
        return db()->query($sql)->fetchAll();
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT e.*,
               (SELECT COUNT(*) FROM ballot_options b WHERE b.election_id = e.id) AS option_count,
               (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count
             FROM elections e WHERE e.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function settings(int $id): array
    {
        $st = db()->prepare('SELECT * FROM election_settings WHERE election_id = :id LIMIT 1');
        $st->execute(['id' => $id]);
        $row = $st->fetch() ?: [];
        $out = [];
        foreach (self::SETTING_DEFAULTS as $k => $d) {
            $out[$k] = isset($row[$k]) ? (int) $row[$k] : $d;
        }
        return $out;
    }

    /** Membaca teks dari kolom tanggal-waktu form (2026-11-30T07:00). Null jika tidak valid. */
    public static function parseInput(string $s): ?\DateTimeImmutable
    {
        $dt = \DateTimeImmutable::createFromFormat('Y-m-d\TH:i', $s, new \DateTimeZone('Asia/Jakarta'));
        if ($dt === false || $dt->format('Y-m-d\TH:i') !== $s) {
            return null;
        }
        return $dt;
    }

    /** true = bagian itu dikunci pada status sekarang. */
    public static function locks(array $row): array
    {
        $s        = (string) $row['status'];
        $early    = in_array($s, ['draft', 'scheduled'], true);
        $notEnded = in_array($s, ['draft', 'scheduled', 'active'], true);
        return [
            'name'        => !$early,
            'description' => !$notEnded,
            'type'        => !($s === 'draft' && (int) $row['option_count'] === 0),
            'start'       => !$early,
            'end'         => !$notEnded,
            'settings'    => $s === 'published',
        ];
    }

    /**
     * @param array{name:string,type:string,description:?string,start:string,end:string} $d
     */
    public static function create(array $d, array $settings, int $userId): int
    {
        $pdo  = db();
        $code = '';
        for ($i = 0; $i < 5; $i++) {
            $code = 'PEM-' . strtoupper(bin2hex(random_bytes(3)));
            $st = $pdo->prepare('SELECT 1 FROM elections WHERE election_code = :c LIMIT 1');
            $st->execute(['c' => $code]);
            if (!$st->fetchColumn()) {
                break;
            }
        }

        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                "INSERT INTO elections (election_code, election_name, election_type, description, start_at, end_at, status, created_by)
                 VALUES (:c, :n, :t, :d, :s, :e, 'draft', :u)"
            );
            $st->execute([
                'c' => $code, 'n' => $d['name'], 't' => $d['type'], 'd' => $d['description'],
                's' => $d['start'], 'e' => $d['end'], 'u' => $userId,
            ]);
            $id = (int) $pdo->lastInsertId();
            self::saveSettings($id, $settings);
            $pdo->commit();
            return $id;
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function update(int $id, array $d, array $settings): void
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                "UPDATE elections SET election_name = :n, election_type = :t, description = :d, start_at = :s, end_at = :e
                 WHERE id = :id AND status <> 'published'"
            );
            $st->execute(['n' => $d['name'], 't' => $d['type'], 'd' => $d['description'], 's' => $d['start'], 'e' => $d['end'], 'id' => $id]);
            self::saveSettings($id, $settings);
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function saveSettings(int $id, array $s): void
    {
        $pdo = db();
        $pdo->prepare('INSERT IGNORE INTO election_settings (election_id) VALUES (:id)')->execute(['id' => $id]);
        $st = $pdo->prepare(
            'UPDATE election_settings SET result_public = :rp, countdown_seconds = :cd, enable_scan_sound = :ss,
                    enable_music = :mu, enable_effects = :ef, show_winner_anim = :wa, fullscreen_mode = :fs
             WHERE election_id = :id'
        );
        $st->execute([
            'rp' => (int) $s['result_public'], 'cd' => (int) $s['countdown_seconds'], 'ss' => (int) $s['enable_scan_sound'],
            'mu' => (int) $s['enable_music'], 'ef' => (int) $s['enable_effects'], 'wa' => (int) $s['show_winner_anim'],
            'fs' => (int) $s['fullscreen_mode'], 'id' => $id,
        ]);
    }

    /** Hanya pemilihan berstatus draft yang boleh dihapus. */
    public static function deleteDraft(int $id): bool
    {
        $st = db()->prepare("DELETE FROM elections WHERE id = :id AND status = 'draft'");
        $st->execute(['id' => $id]);
        return $st->rowCount() === 1;
    }

    /**
     * Daftar periksa sebelum pemilihan boleh dijadwalkan / dimulai.
     * @param array $options hasil Candidate::options() (tiap elemen punya 'members')
     * @return array{items: array<int,array{0:string,1:bool,2:string}>, ok: bool}
     */
    public static function readiness(array $e, array $options): array
    {
        $active   = array_values(array_filter($options, static fn($o) => (int) $o['is_active'] === 1));
        $needed   = Candidate::positionsFor((string) $e['election_type']);
        $complete = true;
        foreach ($active as $o) {
            foreach ($needed as $pos) {
                if (empty($o['members'][$pos]['full_name'])) {
                    $complete = false;
                }
            }
        }
        $start = strtotime((string) $e['start_at']);
        $end   = strtotime((string) $e['end_at']);

        $items = [
            ['Minimal 2 pilihan di surat suara', count($active) >= 2, count($active) . ' pilihan'],
            ['Semua pilihan punya data calon lengkap', count($active) > 0 && $complete, $complete ? 'lengkap' : 'ada yang kurang'],
            ['Waktu selesai setelah waktu mulai', $start !== false && $end !== false && $end > $start, ''],
        ];
        $ok = true;
        foreach ($items as $it) {
            $ok = $ok && $it[1];
        }
        return ['items' => $items, 'ok' => $ok];
    }
}
'@

$F_CandidateModel = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Models;

/** Pilihan di surat suara (ballot_options) beserta anggotanya (candidate_members). */
final class Candidate
{
    public static function positionsFor(string $electionType): array
    {
        return $electionType === 'pair' ? ['ketua', 'wakil'] : ['calon_tunggal'];
    }

    public static function positionLabel(string $p): string
    {
        return ['ketua' => 'Ketua', 'wakil' => 'Wakil', 'calon_tunggal' => 'Calon'][$p] ?? $p;
    }

    /** Daftar pilihan satu pemilihan, lengkap dengan anggota (members, kunci = posisi). */
    public static function options(int $electionId): array
    {
        $st = db()->prepare('SELECT * FROM ballot_options WHERE election_id = :e ORDER BY ballot_number, id');
        $st->execute(['e' => $electionId]);
        $opts = $st->fetchAll();

        $st = db()->prepare(
            'SELECT m.* FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e ORDER BY m.id'
        );
        $st->execute(['e' => $electionId]);
        $byOption = [];
        foreach ($st->fetchAll() as $m) {
            $byOption[(int) $m['ballot_option_id']][(string) $m['position']] = $m;
        }
        foreach ($opts as &$o) {
            $o['members'] = $byOption[(int) $o['id']] ?? [];
        }
        unset($o);
        return $opts;
    }

    public static function findOption(int $electionId, int $optionId): ?array
    {
        foreach (self::options($electionId) as $o) {
            if ((int) $o['id'] === $optionId) {
                return $o;
            }
        }
        return null;
    }

    public static function nextNumber(int $electionId): int
    {
        $st = db()->prepare('SELECT COALESCE(MAX(ballot_number), 0) + 1 FROM ballot_options WHERE election_id = :e');
        $st->execute(['e' => $electionId]);
        return (int) $st->fetchColumn();
    }

    public static function numberTaken(int $electionId, int $number, ?int $exceptOptionId): bool
    {
        $st = db()->prepare('SELECT id FROM ballot_options WHERE election_id = :e AND ballot_number = :n LIMIT 1');
        $st->execute(['e' => $electionId, 'n' => $number]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptOptionId;
    }

    /** Nama pilihan dibuat otomatis dari nama anggotanya. */
    public static function optionName(array $members): string
    {
        $names = [];
        foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
            if (!empty($members[$pos]['full_name'])) {
                $names[] = (string) $members[$pos]['full_name'];
            }
        }
        return mb_substr(implode(' & ', $names), 0, 150);
    }

    /** @param array<string,array{full_name:string,class_name:?string,biography:?string,photo:?string}> $members */
    public static function createOption(int $electionId, int $number, ?string $vision, ?string $mission, array $members): int
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'INSERT INTO ballot_options (election_id, ballot_number, option_name, vision, mission, is_active)
                 VALUES (:e, :n, :name, :v, :m, 1)'
            );
            $st->execute(['e' => $electionId, 'n' => $number, 'name' => self::optionName($members), 'v' => $vision, 'm' => $mission]);
            $optionId = (int) $pdo->lastInsertId();
            foreach ($members as $pos => $m) {
                self::insertMember($optionId, (string) $pos, $m);
            }
            $pdo->commit();
            return $optionId;
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function updateOption(int $optionId, int $number, ?string $vision, ?string $mission, array $members): void
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'UPDATE ballot_options SET ballot_number = :n, option_name = :name, vision = :v, mission = :m WHERE id = :id'
            );
            $st->execute(['n' => $number, 'name' => self::optionName($members), 'v' => $vision, 'm' => $mission, 'id' => $optionId]);

            foreach ($members as $pos => $m) {
                $q = $pdo->prepare('SELECT id FROM candidate_members WHERE ballot_option_id = :o AND position = :p LIMIT 1');
                $q->execute(['o' => $optionId, 'p' => $pos]);
                $mid = $q->fetchColumn();
                if ($mid === false) {
                    self::insertMember($optionId, (string) $pos, $m);
                } else {
                    $u = $pdo->prepare(
                        'UPDATE candidate_members SET full_name = :n, class_name = :c, biography = :b, photo = :ph WHERE id = :id'
                    );
                    $u->execute(['n' => $m['full_name'], 'c' => $m['class_name'], 'b' => $m['biography'], 'ph' => $m['photo'], 'id' => (int) $mid]);
                }
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    /** @return string[] nama berkas foto yang harus dihapus dari disk */
    public static function deleteOption(int $electionId, int $optionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.id = :o AND b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['o' => $optionId, 'e' => $electionId]);
        $photos = array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));

        $del = db()->prepare('DELETE FROM ballot_options WHERE id = :o AND election_id = :e');
        $del->execute(['o' => $optionId, 'e' => $electionId]);
        return $del->rowCount() === 1 ? $photos : [];
    }

    /** @return string[] semua foto calon dalam satu pemilihan */
    public static function photosOfElection(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['e' => $electionId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    private static function insertMember(int $optionId, string $pos, array $m): void
    {
        $st = db()->prepare(
            'INSERT INTO candidate_members (ballot_option_id, full_name, position, photo, class_name, biography)
             VALUES (:o, :n, :p, :ph, :c, :b)'
        );
        $st->execute(['o' => $optionId, 'n' => $m['full_name'], 'p' => $pos, 'ph' => $m['photo'], 'c' => $m['class_name'], 'b' => $m['biography']]);
    }
}
'@

$F_ElectionService = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Services;

use App\Models\Candidate;
use App\Models\Election;

/** Aturan perpindahan status pemilihan. */
final class ElectionService
{
    /** Status asal => status tujuan yang diizinkan. "published" baru dibuka lewat Kepala Sekolah (Fase 07). */
    private const FLOW = [
        'draft'     => ['scheduled'],
        'scheduled' => ['draft', 'active'],
        'active'    => ['closed'],
    ];

    /** @return string|null pesan kesalahan, atau null jika berhasil */
    public static function transition(array $e, string $to): ?string
    {
        $from = (string) $e['status'];
        if (!in_array($to, self::FLOW[$from] ?? [], true)) {
            return 'Perubahan status dari "' . Election::statusLabel($from) . '" ke tujuan itu tidak diizinkan.';
        }

        $needsReady = $to === 'scheduled' || ($from === 'scheduled' && $to === 'active');
        if ($needsReady) {
            $ready = Election::readiness($e, Candidate::options((int) $e['id']));
            if (!$ready['ok']) {
                foreach ($ready['items'] as $it) {
                    if (!$it[1]) {
                        return 'Belum siap: ' . $it[0] . '.';
                    }
                }
            }
        }
        if ($to === 'active' && strtotime((string) $e['end_at']) <= time()) {
            return 'Waktu selesai sudah lewat. Ubah jadwal pemilihan terlebih dahulu.';
        }

        $st = db()->prepare('UPDATE elections SET status = :to WHERE id = :id AND status = :from');
        $st->execute(['to' => $to, 'id' => (int) $e['id'], 'from' => $from]);
        if ($st->rowCount() !== 1) {
            return 'Status pemilihan sudah berubah. Muat ulang halaman lalu coba lagi.';
        }

        AuditService::log(
            'election_status_changed',
            'election',
            (string) $e['id'],
            $e['election_code'] . ': ' . $from . ' -> ' . $to
        );
        return null;
    }
}
'@

# =====================================================================
#  ISI FILE - CONTROLLER
# =====================================================================

$F_ElectionController = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\ElectionService;
use App\Services\UploadService;

final class ElectionController
{
    public function index(): void
    {
        View::render('elections/index', [
            'title'     => 'Pemilihan',
            'elections' => Election::all(),
        ], 'main');
    }

    public function create(): void
    {
        View::render('elections/create', [
            'title'    => 'Buat Pemilihan',
            'settings' => Election::SETTING_DEFAULTS,
        ], 'main');
    }

    public function store(): void
    {
        $_SESSION['_old'] = self::oldInput();
        $errors = [];
        $name = Input::str('election_name');
        $type = Input::str('election_type');
        $desc = Input::str('description');
        $start = Election::parseInput(Input::str('start_at'));
        $end   = Election::parseInput(Input::str('end_at'));

        self::validateCommon($name, $desc, $errors);
        if (!isset(Election::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis pemilihan tidak valid.';
        }
        self::validateDates($start, $end, $errors);
        $settings = self::readSettings($errors);

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/elections/create');
        }

        try {
            $id = Election::create([
                'name' => $name, 'type' => $type, 'description' => $desc !== '' ? $desc : null,
                'start' => $start->format('Y-m-d H:i:s'), 'end' => $end->format('Y-m-d H:i:s'),
            ], $settings, (int) auth_user()['id']);
        } catch (\Throwable $e) {
            error_log('[election] ' . $e->getMessage());
            flash('error', 'Pemilihan gagal disimpan. Coba lagi.');
            redirect('/elections/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('election_created', 'election', (string) $id, 'Membuat pemilihan ' . $name);
        flash('success', 'Pemilihan dibuat. Sekarang tambahkan calon di surat suara.');
        redirect('/elections/' . $id);
    }

    public function show(string $id): void
    {
        $row     = $this->find($id);
        $options = Candidate::options((int) $row['id']);
        View::render('elections/show', [
            'title'    => $row['election_name'],
            'e'        => $row,
            'options'  => $options,
            'ready'    => Election::readiness($row, $options),
            'settings' => Election::settings((int) $row['id']),
        ], 'main');
    }

    public function edit(string $id): void
    {
        $row = $this->find($id);
        if ($row['status'] === 'published') {
            flash('error', 'Pemilihan yang hasilnya sudah dibuka tidak dapat diubah.');
            redirect('/elections/' . (int) $row['id']);
        }
        View::render('elections/edit', [
            'title'    => 'Ubah Pemilihan',
            'e'        => $row,
            'lock'     => Election::locks($row),
            'settings' => Election::settings((int) $row['id']),
        ], 'main');
    }

    public function update(string $id): void
    {
        $row  = $this->find($id);
        $back = '/elections/' . (int) $row['id'] . '/edit';
        if ($row['status'] === 'published') {
            flash('error', 'Pemilihan yang hasilnya sudah dibuka tidak dapat diubah.');
            redirect('/elections/' . (int) $row['id']);
        }
        $lock = Election::locks($row);
        $_SESSION['_old'] = self::oldInput();

        $name = $lock['name'] ? (string) $row['election_name'] : Input::str('election_name');
        $desc = $lock['description'] ? (string) ($row['description'] ?? '') : Input::str('description');
        $type = $lock['type'] ? (string) $row['election_type'] : Input::str('election_type');
        $startStr = $lock['start'] ? date('Y-m-d\TH:i', strtotime((string) $row['start_at'])) : Input::str('start_at');
        $endStr   = $lock['end']   ? date('Y-m-d\TH:i', strtotime((string) $row['end_at']))   : Input::str('end_at');
        $start = Election::parseInput($startStr);
        $end   = Election::parseInput($endStr);

        $errors = [];
        self::validateCommon($name, $desc, $errors);
        if (!isset(Election::TYPE_LABELS[$type])) {
            $errors[] = 'Jenis pemilihan tidak valid.';
        }
        self::validateDates($start, $end, $errors);
        if (!$lock['end'] && $row['status'] === 'active' && $end !== null && $end->getTimestamp() <= time()) {
            $errors[] = 'Waktu selesai pemilihan yang sedang berlangsung harus di masa depan.';
        }
        $settings = $lock['settings'] ? Election::settings((int) $row['id']) : self::readSettings($errors);

        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            Election::update((int) $row['id'], [
                'name' => $name, 'type' => $type, 'description' => $desc !== '' ? $desc : null,
                'start' => $start->format('Y-m-d H:i:s'), 'end' => $end->format('Y-m-d H:i:s'),
            ], $settings);
        } catch (\Throwable $e) {
            error_log('[election] ' . $e->getMessage());
            flash('error', 'Perubahan gagal disimpan. Coba lagi.');
            redirect($back);
        }

        unset($_SESSION['_old']);
        AuditService::log('election_updated', 'election', (string) $row['id'], 'Mengubah pemilihan ' . $row['election_code']);
        flash('success', 'Perubahan pemilihan disimpan.');
        redirect('/elections/' . (int) $row['id']);
    }

    public function status(string $id): void
    {
        $row = $this->find($id);
        $err = ElectionService::transition($row, Input::str('to'));
        if ($err !== null) {
            flash('error', $err);
        } else {
            flash('success', 'Status pemilihan diperbarui.');
        }
        redirect('/elections/' . (int) $row['id']);
    }

    public function destroy(string $id): void
    {
        $row = $this->find($id);
        if ($row['status'] !== 'draft') {
            flash('error', 'Hanya pemilihan berstatus Draf yang boleh dihapus.');
            redirect('/elections/' . (int) $row['id']);
        }
        $photos = Candidate::photosOfElection((int) $row['id']);
        if (!Election::deleteDraft((int) $row['id'])) {
            flash('error', 'Pemilihan tidak dapat dihapus.');
            redirect('/elections/' . (int) $row['id']);
        }
        foreach ($photos as $p) {
            UploadService::delete($p);
        }
        AuditService::log('election_deleted', 'election', (string) $row['id'], 'Menghapus pemilihan ' . $row['election_code'] . ' (' . $row['election_name'] . ')');
        flash('success', 'Pemilihan dihapus.');
        redirect('/elections');
    }

    private function find(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function oldInput(): array
    {
        return [
            'election_name'     => Input::str('election_name'),
            'election_type'     => Input::str('election_type'),
            'description'       => Input::str('description'),
            'start_at'          => Input::str('start_at'),
            'end_at'            => Input::str('end_at'),
            'countdown_seconds' => Input::str('countdown_seconds'),
            'result_public'     => Input::flag('result_public') ? '1' : '',
            'enable_scan_sound' => Input::flag('enable_scan_sound') ? '1' : '',
            'enable_music'      => Input::flag('enable_music') ? '1' : '',
            'enable_effects'    => Input::flag('enable_effects') ? '1' : '',
            'show_winner_anim'  => Input::flag('show_winner_anim') ? '1' : '',
            'fullscreen_mode'   => Input::flag('fullscreen_mode') ? '1' : '',
        ];
    }

    private static function validateCommon(string $name, string $desc, array &$errors): void
    {
        $len = mb_strlen($name);
        if ($len < 3 || $len > 150) {
            $errors[] = 'Nama pemilihan 3-150 karakter.';
        }
        if (mb_strlen($desc) > 1000) {
            $errors[] = 'Deskripsi maksimal 1000 karakter.';
        }
    }

    private static function validateDates(?\DateTimeImmutable $start, ?\DateTimeImmutable $end, array &$errors): void
    {
        if ($start === null || $end === null) {
            $errors[] = 'Waktu mulai dan selesai wajib diisi dengan benar.';
            return;
        }
        if ($end <= $start) {
            $errors[] = 'Waktu selesai harus setelah waktu mulai.';
        }
    }

    private static function readSettings(array &$errors): array
    {
        $cd = Input::str('countdown_seconds');
        if ($cd === '' || !ctype_digit($cd) || (int) $cd < 3 || (int) $cd > 60) {
            $errors[] = 'Durasi countdown harus 3-60 detik.';
            $cd = '10';
        }
        return [
            'result_public'     => Input::flag('result_public') ? 1 : 0,
            'countdown_seconds' => (int) $cd,
            'enable_scan_sound' => Input::flag('enable_scan_sound') ? 1 : 0,
            'enable_music'      => Input::flag('enable_music') ? 1 : 0,
            'enable_effects'    => Input::flag('enable_effects') ? 1 : 0,
            'show_winner_anim'  => Input::flag('show_winner_anim') ? 1 : 0,
            'fullscreen_mode'   => Input::flag('fullscreen_mode') ? 1 : 0,
        ];
    }
}
'@

$F_CandidateController = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Election;
use App\Services\AuditService;
use App\Services\UploadService;

final class CandidateController
{
    public function create(string $id): void
    {
        $e = $this->draftElection($id);
        View::render('candidates/form', [
            'title'     => 'Tambah Pilihan',
            'e'         => $e,
            'option'    => null,
            'positions' => Candidate::positionsFor((string) $e['election_type']),
            'nextNo'    => Candidate::nextNumber((int) $e['id']),
            'action'    => '/elections/' . (int) $e['id'] . '/options',
        ], 'main');
    }

    public function store(string $id): void
    {
        $e    = $this->draftElection($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/options/create';
        $positions = Candidate::positionsFor((string) $e['election_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $this->readNumber($eid, null, $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, [], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            $oid = Candidate::createOption($eid, $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Pilihan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        unset($_SESSION['_old']);
        AuditService::log('option_created', 'ballot_option', (string) $oid, 'Menambah pilihan no. ' . $number . ' di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' ditambahkan.');
        redirect('/elections/' . $eid);
    }

    public function edit(string $id, string $oid): void
    {
        $e = $this->draftElection($id);
        $o = $this->option($e, $oid);
        View::render('candidates/form', [
            'title'     => 'Ubah Pilihan',
            'e'         => $e,
            'option'    => $o,
            'positions' => Candidate::positionsFor((string) $e['election_type']),
            'nextNo'    => (int) $o['ballot_number'],
            'action'    => '/elections/' . (int) $e['id'] . '/options/' . (int) $o['id'] . '/update',
        ], 'main');
    }

    public function update(string $id, string $oid): void
    {
        $e    = $this->draftElection($id);
        $o    = $this->option($e, $oid);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/options/' . (int) $o['id'] . '/edit';
        $positions = Candidate::positionsFor((string) $e['election_type']);
        $_SESSION['_old'] = self::oldInput($positions);

        $errors = [];
        $number = $this->readNumber($eid, (int) $o['id'], $errors);
        [$vision, $mission] = $this->readText($errors);
        $newFiles = [];
        $oldFiles = [];
        $members  = $this->readMembers($positions, $o['members'], $errors, $newFiles, $oldFiles);

        if ($errors) {
            self::dropFiles($newFiles);
            flash('error', implode("\n", $errors));
            redirect($back);
        }

        try {
            Candidate::updateOption((int) $o['id'], $number, $vision, $mission, $members);
        } catch (\Throwable $ex) {
            error_log('[candidate] ' . $ex->getMessage());
            self::dropFiles($newFiles);
            flash('error', 'Perubahan gagal disimpan. Nomor urut mungkin sudah dipakai.');
            redirect($back);
        }

        self::dropFiles($oldFiles);   // foto lama dihapus hanya setelah data baru tersimpan
        unset($_SESSION['_old']);
        AuditService::log('option_updated', 'ballot_option', (string) $o['id'], 'Mengubah pilihan no. ' . $number . ' di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $number . ' diperbarui.');
        redirect('/elections/' . $eid);
    }

    public function destroy(string $id, string $oid): void
    {
        $e = $this->draftElection($id);
        $o = $this->option($e, $oid);
        $photos = Candidate::deleteOption((int) $e['id'], (int) $o['id']);
        self::dropFiles($photos);
        AuditService::log('option_deleted', 'ballot_option', (string) $o['id'], 'Menghapus pilihan no. ' . $o['ballot_number'] . ' di ' . $e['election_code']);
        flash('success', 'Pilihan nomor ' . $o['ballot_number'] . ' dihapus.');
        redirect('/elections/' . (int) $e['id']);
    }

    // ------------------------------------------------------------------

    /** Calon hanya boleh diubah saat pemilihan masih Draf. */
    private function draftElection(string $id): array
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        if ($e['status'] !== 'draft') {
            flash('error', 'Calon hanya dapat diubah saat pemilihan berstatus Draf. Kembalikan ke Draf lebih dulu bila perlu.');
            redirect('/elections/' . (int) $e['id']);
        }
        return $e;
    }

    private function option(array $e, string $oid): array
    {
        $o = ctype_digit($oid) ? Candidate::findOption((int) $e['id'], (int) $oid) : null;
        if (!$o) {
            abort(404, 'Pilihan tidak ditemukan.');
        }
        return $o;
    }

    private function readNumber(int $electionId, ?int $exceptId, array &$errors): int
    {
        $raw = Input::str('ballot_number');
        if ($raw === '' || !ctype_digit($raw) || (int) $raw < 1 || (int) $raw > 99) {
            $errors[] = 'Nomor urut harus angka 1-99.';
            return 0;
        }
        $n = (int) $raw;
        if (Candidate::numberTaken($electionId, $n, $exceptId)) {
            $errors[] = 'Nomor urut ' . $n . ' sudah dipakai pilihan lain.';
        }
        return $n;
    }

    /** @return array{0:?string,1:?string} */
    private function readText(array &$errors): array
    {
        $vision  = Input::str('vision');
        $mission = Input::str('mission');
        if (mb_strlen($vision) > 2000 || mb_strlen($mission) > 2000) {
            $errors[] = 'Visi dan misi masing-masing maksimal 2000 karakter.';
        }
        return [$vision !== '' ? $vision : null, $mission !== '' ? $mission : null];
    }

    /**
     * @param string[] $positions
     * @param array<string,array> $existing anggota yang sudah tersimpan (kunci = posisi)
     * @param string[] $newFiles foto baru yang tersimpan (dihapus bila ada kegagalan)
     * @param string[] $oldFiles foto lama yang digantikan (dihapus setelah berhasil)
     */
    private function readMembers(array $positions, array $existing, array &$errors, array &$newFiles, array &$oldFiles): array
    {
        $members = [];
        foreach ($positions as $pos) {
            $label = Candidate::positionLabel($pos);
            $name  = Input::nested('m_name', $pos);
            $class = Input::nested('m_class', $pos);
            $bio   = Input::nested('m_bio', $pos);

            $len = mb_strlen($name);
            if ($len < 3 || $len > 120) {
                $errors[] = 'Nama ' . $label . ' 3-120 karakter.';
            }
            if (mb_strlen($class) > 30) {
                $errors[] = 'Kelas ' . $label . ' maksimal 30 karakter.';
            }
            if (mb_strlen($bio) > 1000) {
                $errors[] = 'Biografi ' . $label . ' maksimal 1000 karakter.';
            }

            $photo = isset($existing[$pos]['photo']) ? (string) $existing[$pos]['photo'] : null;
            if ($photo !== null && Input::nestedFlag('m_remove', $pos)) {
                $oldFiles[] = $photo;
                $photo = null;
            }

            $upErr = null;
            $saved = UploadService::savePhoto(Input::file('m_photo', $pos), $upErr);
            if ($upErr !== null) {
                $errors[] = 'Foto ' . $label . ': ' . $upErr;
            } elseif ($saved !== null) {
                $newFiles[] = $saved;
                if ($photo !== null) {
                    $oldFiles[] = $photo;
                }
                $photo = $saved;
            }

            $members[$pos] = [
                'full_name'  => $name,
                'class_name' => $class !== '' ? $class : null,
                'biography'  => $bio !== '' ? $bio : null,
                'photo'      => $photo,
            ];
        }
        return $members;
    }

    private static function oldInput(array $positions): array
    {
        $old = [
            'ballot_number' => Input::str('ballot_number'),
            'vision'        => Input::str('vision'),
            'mission'       => Input::str('mission'),
        ];
        foreach ($positions as $pos) {
            $old['name_' . $pos]  = Input::nested('m_name', $pos);
            $old['class_' . $pos] = Input::nested('m_class', $pos);
            $old['bio_' . $pos]   = Input::nested('m_bio', $pos);
        }
        return $old;
    }

    private static function dropFiles(array $files): void
    {
        foreach ($files as $f) {
            UploadService::delete((string) $f);
        }
    }
}
'@

$F_MediaController = @'
<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Controllers;

use App\Services\UploadService;

/**
 * Menampilkan foto calon. Berkas disimpan di storage/uploads (tidak bisa dibuka langsung),
 * dan hanya nama acak berformat 32 huruf/angka + .jpg yang dilayani.
 * Fase 06 akan menambahkan izin untuk pemilih yang sedang memilih.
 */
final class MediaController
{
    public function show(string $name): void
    {
        if (!UploadService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $file = UploadService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();   // supaya banyak foto bisa dimuat bersamaan
        header('Content-Type: image/jpeg');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}
'@

# =====================================================================
#  ISI FILE - TAMPILAN (VIEW)
# =====================================================================

$V_LayoutMain = @'
<?php // NESTA-FASE04
$authUser     = auth_user();
$flashError   = flash('error');
$flashSuccess = flash('success');
$flashCred    = flash('credential');
$role         = $authUser['role'] ?? '';
$path         = \App\Helpers\Router::$currentPath;

$navItems = [
    ['/dashboard',       'Dashboard',      ['super_admin', 'admin', 'kepala_sekolah']],
    ['/elections',       'Pemilihan',      ['super_admin', 'admin']],
    ['/users',           'Akun Pengguna',  ['super_admin']],
    ['/audit',           'Audit',          ['super_admin']],
    ['/pin',             'PIN Rahasia',    ['kepala_sekolah']],
    ['/password/change', 'Ganti Password', ['super_admin', 'admin', 'kepala_sekolah']],
];
?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'NESTA E-VOTING') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/admin.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/elections.css')) ?>" rel="stylesheet">
</head>
<body class="app-body">
<nav class="navbar navbar-expand-md navbar-nesta">
  <div class="container">
    <a class="navbar-brand fw-bold d-flex align-items-center gap-2" href="<?= e(url('/dashboard')) ?>">
      <span class="brand-dot">N</span> NESTA E-VOTING
    </a>
    <button class="navbar-toggler" type="button" data-bs-toggle="collapse" data-bs-target="#mainNav" aria-controls="mainNav" aria-expanded="false" aria-label="Menu">
      <span class="navbar-toggler-icon"></span>
    </button>
    <div class="collapse navbar-collapse" id="mainNav">
      <ul class="navbar-nav me-auto mb-2 mb-md-0">
        <?php foreach ($navItems as $n): ?>
          <?php if (!in_array($role, $n[2], true)) { continue; } ?>
          <?php $active = ($path === $n[0]) || ($n[0] !== '/dashboard' && str_starts_with($path, $n[0] . '/')); ?>
          <li class="nav-item">
            <a class="nav-link<?= $active ? ' active' : '' ?>"<?= $active ? ' aria-current="page"' : '' ?> href="<?= e(url($n[0])) ?>"><?= e($n[1]) ?></a>
          </li>
        <?php endforeach; ?>
      </ul>
      <?php if ($authUser): ?>
      <div class="d-flex align-items-center gap-3">
        <span class="small text-secondary">
          <?= e($authUser['name']) ?>
          <span class="badge badge-role ms-1"><?= e(\App\Services\AuthService::roleLabel($authUser['role'])) ?></span>
        </span>
        <form method="post" action="<?= e(url('/logout')) ?>" class="m-0">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-light">Keluar</button>
        </form>
      </div>
      <?php endif; ?>
    </div>
  </div>
</nav>

<main class="container py-4 page-in">
  <?php if ($flashSuccess): ?>
    <div class="alert alert-success" role="alert"><?= e($flashSuccess) ?></div>
  <?php endif; ?>
  <?php if ($flashCred): ?>
    <?php [$credUser, $credPass] = array_pad(explode("\n", $flashCred, 2), 2, ''); ?>
    <div class="credential-box" role="alert">
      <div class="fw-semibold mb-2">Catat sekarang. Password ini hanya tampil sekali.</div>
      <div>Username: <code><?= e($credUser) ?></code></div>
      <div class="mt-1">Password sementara: <code id="cred-pass"><?= e($credPass) ?></code>
        <button type="button" class="btn btn-sm btn-outline-light ms-2" data-copy="#cred-pass">Salin</button>
      </div>
      <div class="small text-secondary mt-2">Pengguna wajib menggantinya saat login pertama.</div>
    </div>
  <?php endif; ?>
  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert">
      <?php foreach (explode("\n", $flashError) as $line): ?>
        <div><?= e($line) ?></div>
      <?php endforeach; ?>
    </div>
  <?php endif; ?>
  <?= $content ?>
</main>

<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/app.js')) ?>"></script>
<script src="<?= e(url('/assets/js/admin.js')) ?>"></script>
</body>
</html>
'@

$V_Dashboard = @'
<?php // NESTA-FASE04
$role   = $user['role'];
$users  = $stats['users'];
$elec   = $stats['elections'];
$elTotal  = array_sum($elec);
$elActive = $elec['active'] ?? 0;

$tiles = [
    'super_admin' => [
        ['Admin / Panitia aktif', (string) ($users['admin'] ?? 0)],
        ['Kepala Sekolah aktif',  (string) ($users['kepala_sekolah'] ?? 0)],
        ['Total pemilihan',       (string) $elTotal],
        ['Gagal login (24 jam)',  (string) $stats['failed24']],
    ],
    'admin' => [
        ['Total pemilihan',   (string) $elTotal],
        ['Pemilihan berlangsung', (string) $elActive],
        ['Pemilih terdaftar', (string) $stats['voters']],
    ],
    'kepala_sekolah' => [
        ['PIN rahasia',     $stats['has_pin'] ? 'Sudah diatur' : 'Belum diatur'],
        ['Total pemilihan', (string) $elTotal],
    ],
];

// [judul, keterangan, fase atau 'Aktif', alamat (null = belum tersedia)]
$menus = [
    'super_admin' => [
        ['Pemilihan',     'Buat pemilihan dan atur calon di surat suara',               'Aktif', '/elections'],
        ['Akun Pengguna', 'Tambah dan kelola akun Admin / Panitia dan Kepala Sekolah', 'Aktif', '/users'],
        ['Audit',         'Riwayat aktivitas seluruh sistem',                          'Aktif', '/audit'],
        ['Backup',        'Cadangan database',                                         'Fase 08', null],
    ],
    'admin' => [
        ['Pemilihan dan Calon', 'Buat pemilihan, atur calon perorangan / pasangan', 'Aktif', '/elections'],
        ['Pemilih dan QR',      'Data pemilih dan cetak QR Code',                   'Fase 05', null],
        ['Monitoring',          'Pantau partisipasi pemilih',                       'Fase 06', null],
    ],
    'kepala_sekolah' => [
        ['PIN Rahasia',      'Buat atau ganti PIN untuk membuka hasil',      'Aktif',   '/pin'],
        ['Pembukaan Hasil',  'Otorisasi dengan PIN, animasi scan tangan',    'Fase 07', null],
    ],
];
?>
<div class="mb-4">
  <h2 class="h3 mb-1">Selamat datang, <?= e($user['name']) ?></h2>
  <p class="text-secondary mb-0">
    Anda masuk sebagai <strong><?= e(\App\Services\AuthService::roleLabel($role)) ?></strong>.
  </p>
</div>

<?php if ($role === 'kepala_sekolah' && !$stats['has_pin']): ?>
  <div class="alert alert-warning" role="alert">
    PIN rahasia Anda belum dibuat. PIN dibutuhkan untuk membuka hasil pemilihan.
    <a class="alert-link" href="<?= e(url('/pin')) ?>">Buat PIN sekarang</a>
  </div>
<?php endif; ?>

<div class="row g-3 mb-4">
  <?php foreach (($tiles[$role] ?? []) as $t): ?>
    <div class="col-6 col-lg">
      <div class="glass stat-tile h-100">
        <div class="stat-value"><?= e($t[1]) ?></div>
        <div class="stat-label"><?= e($t[0]) ?></div>
      </div>
    </div>
  <?php endforeach; ?>
</div>

<div class="row g-3">
  <?php foreach (($menus[$role] ?? []) as $c): ?>
    <div class="col-md-6 col-lg-4">
      <?php if ($c[3] !== null): ?><a class="menu-link" href="<?= e(url($c[3])) ?>"><?php endif; ?>
      <div class="glass menu-card card-rise h-100">
        <div class="d-flex justify-content-between align-items-start mb-2">
          <h3 class="h5 mb-0"><?= e($c[0]) ?></h3>
          <?php if ($c[3] !== null): ?>
            <span class="badge badge-live">Aktif</span>
          <?php else: ?>
            <span class="badge badge-soon">Segera hadir</span>
          <?php endif; ?>
        </div>
        <p class="text-secondary small mb-2"><?= e($c[1]) ?></p>
        <?php if ($c[3] === null): ?><span class="small text-info"><?= e($c[2]) ?></span><?php endif; ?>
      </div>
      <?php if ($c[3] !== null): ?></a><?php endif; ?>
    </div>
  <?php endforeach; ?>
</div>

<?php if ($role === 'super_admin' && $stats['recent']): ?>
  <div class="glass p-3 mt-4">
    <div class="d-flex justify-content-between align-items-center mb-2">
      <h3 class="h5 mb-0">Aktivitas terbaru</h3>
      <a class="small" href="<?= e(url('/audit')) ?>">Lihat semua</a>
    </div>
    <div class="table-responsive">
      <table class="table table-nesta table-sm align-middle mb-0">
        <thead><tr><th>Waktu</th><th>Pengguna</th><th>Aktivitas</th><th>Keterangan</th></tr></thead>
        <tbody>
        <?php foreach ($stats['recent'] as $r): ?>
          <tr>
            <td class="text-nowrap"><?= e($r['created_at']) ?></td>
            <td><?= e($r['username'] ?? '-') ?></td>
            <td><span class="badge <?= e(\App\Models\AuditLog::badgeClass($r['action'])) ?>"><?= e($r['action']) ?></span></td>
            <td class="text-secondary"><?= e($r['description'] ?? '') ?></td>
          </tr>
        <?php endforeach; ?>
        </tbody>
      </table>
    </div>
  </div>
<?php endif; ?>
'@

$V_ElectionsIndex = @'
<?php // NESTA-FASE04 ?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Pemilihan</h2>
    <p class="text-secondary mb-0">Satu aplikasi dapat menjalankan banyak pemilihan, termasuk yang waktunya berbeda.</p>
  </div>
  <a class="btn btn-nesta" href="<?= e(url('/elections/create')) ?>">+ Buat Pemilihan</a>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Kode</th><th>Nama</th><th>Jenis</th><th>Jadwal</th><th>Status</th><th class="text-center">Pilihan</th><th class="text-center">Pemilih</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$elections): ?>
        <tr><td colspan="8" class="text-center text-secondary py-4">Belum ada pemilihan. Klik "Buat Pemilihan" untuk memulai.</td></tr>
      <?php endif; ?>
      <?php foreach ($elections as $r): ?>
        <tr>
          <td><code><?= e($r['election_code']) ?></code></td>
          <td><?= e($r['election_name']) ?></td>
          <td><?= e(\App\Models\Election::typeLabel($r['election_type'])) ?></td>
          <td class="small text-secondary">
            <?= e(date('d/m/Y H:i', strtotime($r['start_at']))) ?><br>s/d <?= e(date('d/m/Y H:i', strtotime($r['end_at']))) ?>
          </td>
          <td><span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span></td>
          <td class="text-center"><?= (int) $r['option_count'] ?></td>
          <td class="text-center"><?= (int) $r['voter_count'] ?></td>
          <td class="text-end"><a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . (int) $r['id'])) ?>">Buka</a></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_ElectionsForm = @'
<?php // NESTA-FASE04
$isEdit = $mode === 'edit';
$hasOld = !empty($_SESSION['_old']);
$val = static fn(string $k, string $d): string => $hasOld ? old($k) : $d;
$chk = static fn(string $k, bool $d): bool => $hasOld ? old($k) === '1' : $d;
$dis = static fn(string $k): string => !empty($lock[$k]) ? ' disabled' : '';

if ($isEdit) {
    $dName  = (string) $e['election_name'];
    $dType  = (string) $e['election_type'];
    $dDesc  = (string) ($e['description'] ?? '');
    $dStart = date('Y-m-d\TH:i', strtotime((string) $e['start_at']));
    $dEnd   = date('Y-m-d\TH:i', strtotime((string) $e['end_at']));
} else {
    $dName = ''; $dType = 'individual'; $dDesc = '';
    $dStart = date('Y-m-d\T07:00', strtotime('+1 day'));
    $dEnd   = date('Y-m-d\T12:00', strtotime('+1 day'));
}
?>
<form method="post" action="<?= e(url($isEdit ? '/elections/' . (int) $e['id'] . '/update' : '/elections')) ?>" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-4 mb-3">
    <h3 class="h5 mb-3">Data pemilihan</h3>
    <div class="mb-3">
      <label for="election_name" class="form-label">Nama pemilihan</label>
      <input type="text" class="form-control" id="election_name" name="election_name" maxlength="150"
             value="<?= e($val('election_name', $dName)) ?>" required<?= $dis('name') ?>>
      <div class="form-text">Contoh: Pemilihan Ketua OSIS 2026/2027</div>
    </div>
    <div class="mb-3">
      <label for="election_type" class="form-label">Jenis calon</label>
      <select class="form-select" id="election_type" name="election_type"<?= $dis('type') ?>>
        <?php foreach (\App\Models\Election::TYPE_LABELS as $code => $label): ?>
          <option value="<?= e($code) ?>"<?= $val('election_type', $dType) === $code ? ' selected' : '' ?>><?= e($label) ?></option>
        <?php endforeach; ?>
      </select>
      <?php if (!empty($lock['type']) && $isEdit): ?>
        <div class="form-text">Jenis hanya bisa diubah saat Draf dan belum ada pilihan di surat suara.</div>
      <?php endif; ?>
    </div>
    <div class="mb-3">
      <label for="description" class="form-label">Deskripsi <span class="text-secondary">(boleh kosong)</span></label>
      <textarea class="form-control" id="description" name="description" rows="3" maxlength="1000"<?= $dis('description') ?>><?= e($val('description', $dDesc)) ?></textarea>
    </div>
    <div class="row g-3">
      <div class="col-md-6">
        <label for="start_at" class="form-label">Waktu mulai</label>
        <input type="datetime-local" class="form-control" id="start_at" name="start_at" value="<?= e($val('start_at', $dStart)) ?>" required<?= $dis('start') ?>>
      </div>
      <div class="col-md-6">
        <label for="end_at" class="form-label">Waktu selesai</label>
        <input type="datetime-local" class="form-control" id="end_at" name="end_at" value="<?= e($val('end_at', $dEnd)) ?>" required<?= $dis('end') ?>>
      </div>
    </div>
  </div>

  <div class="glass p-4 mb-3">
    <h3 class="h5 mb-1">Pengaturan pembukaan hasil</h3>
    <p class="text-secondary small">Dipakai pada acara pembukaan hasil oleh Kepala Sekolah (Fase 07).</p>
    <div class="mb-3">
      <label for="countdown_seconds" class="form-label">Durasi countdown (detik)</label>
      <input type="number" class="form-control w-input-sm" id="countdown_seconds" name="countdown_seconds" min="3" max="60"
             value="<?= e($val('countdown_seconds', (string) $settings['countdown_seconds'])) ?>"<?= $dis('settings') ?>>
    </div>
    <?php
    $switches = [
        'result_public'     => 'Hasil dapat dilihat publik setelah dibuka',
        'enable_scan_sound' => 'Suara efek pemindaian tangan',
        'enable_music'      => 'Musik latar pembukaan',
        'enable_effects'    => 'Efek cahaya dan animasi',
        'show_winner_anim'  => 'Animasi pengumuman pemenang',
        'fullscreen_mode'   => 'Mode layar penuh untuk proyektor',
    ];
    foreach ($switches as $k => $label): ?>
      <div class="form-check form-switch mb-2">
        <input class="form-check-input" type="checkbox" role="switch" id="<?= e($k) ?>" name="<?= e($k) ?>" value="1"
               <?= $chk($k, (int) $settings[$k] === 1) ? 'checked' : '' ?><?= $dis('settings') ?>>
        <label class="form-check-label" for="<?= e($k) ?>"><?= e($label) ?></label>
      </div>
    <?php endforeach; ?>
  </div>

  <div class="d-flex gap-2">
    <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan..."><?= $isEdit ? 'Simpan Perubahan' : 'Buat Pemilihan' ?></button>
    <a class="btn btn-outline-light" href="<?= e(url($isEdit ? '/elections/' . (int) $e['id'] : '/elections')) ?>">Batal</a>
  </div>
</form>
'@

$V_ElectionsCreate = @'
<?php // NESTA-FASE04
$mode = 'create'; $lock = []; $e = [];
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections')) ?>">&larr; Kembali ke daftar pemilihan</a></div>
    <h2 class="h3 mb-1">Buat Pemilihan</h2>
    <p class="text-secondary">Pemilihan baru berstatus Draf. Setelah ini Anda menambahkan calon di surat suara.</p>
    <?php require base_path('app/Views/elections/_form.php'); ?>
  </div>
</div>
'@

$V_ElectionsEdit = @'
<?php // NESTA-FASE04
$mode = 'edit';
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke pemilihan</a></div>
    <h2 class="h3 mb-1">Ubah Pemilihan</h2>
    <p class="text-secondary">
      Status: <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>.
      Isian yang tidak bisa diubah pada status ini tampil abu-abu.
    </p>
    <?php require base_path('app/Views/elections/_form.php'); ?>
  </div>
</div>
'@

$V_ElectionsShow = @'
<?php // NESTA-FASE04
$id     = (int) $e['id'];
$status = (string) $e['status'];
$isDraft = $status === 'draft';
$fmt = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));

// tombol perpindahan status: [nilai tujuan, teks tombol, kelas tombol, pesan konfirmasi]
$moves = [
    'draft'     => [['scheduled', 'Jadwalkan', 'btn-nesta', 'Jadwalkan pemilihan ini? Calon akan dikunci sampai Anda mengembalikannya ke Draf.']],
    'scheduled' => [
        ['active', 'Mulai Pemilihan', 'btn-success', 'Mulai pemilihan sekarang? Pemilih dapat mulai memberikan suara.'],
        ['draft',  'Kembalikan ke Draf', 'btn-outline-light', 'Kembalikan ke Draf agar calon dapat diubah?'],
    ],
    'active'    => [['closed', 'Tutup Pemilihan', 'btn-warning', 'Tutup pemilihan? Setelah ditutup tidak ada suara yang dapat masuk dan tidak bisa dibuka kembali.']],
];
$settingLabels = [
    'result_public'     => 'Hasil publik setelah dibuka',
    'enable_scan_sound' => 'Suara pemindaian',
    'enable_music'      => 'Musik latar',
    'enable_effects'    => 'Efek cahaya',
    'show_winner_anim'  => 'Animasi pemenang',
    'fullscreen_mode'   => 'Layar penuh',
];
?>
<div class="mb-3"><a class="small" href="<?= e(url('/elections')) ?>">&larr; Kembali ke daftar pemilihan</a></div>

<div class="glass p-4 mb-3">
  <div class="d-flex flex-wrap justify-content-between align-items-start gap-3">
    <div>
      <h2 class="h3 mb-1"><?= e($e['election_name']) ?></h2>
      <div class="text-secondary">
        <code><?= e($e['election_code']) ?></code> &middot;
        <?= e(\App\Models\Election::typeLabel($e['election_type'])) ?> &middot;
        <span class="badge <?= e(\App\Models\Election::statusBadge($status)) ?>"><?= e(\App\Models\Election::statusLabel($status)) ?></span>
      </div>
      <div class="small text-secondary mt-2">
        <?= e($fmt($e['start_at'])) ?> s/d <?= e($fmt($e['end_at'])) ?> &middot;
        <?= (int) $e['voter_count'] ?> pemilih terdaftar
      </div>
      <?php if (!empty($e['description'])): ?>
        <p class="mt-3 mb-0"><?= nl2br(e($e['description'])) ?></p>
      <?php endif; ?>
    </div>
    <div class="d-flex flex-wrap gap-2">
      <?php if ($status !== 'published'): ?>
        <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/edit')) ?>">Ubah</a>
      <?php endif; ?>
      <?php foreach (($moves[$status] ?? []) as $m): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/status')) ?>" data-confirm="<?= e($m[3]) ?>" class="m-0">
          <?= csrf_field() ?>
          <input type="hidden" name="to" value="<?= e($m[0]) ?>">
          <button type="submit" class="btn btn-sm <?= e($m[2]) ?>"><?= e($m[1]) ?></button>
        </form>
      <?php endforeach; ?>
      <?php if ($isDraft): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/delete')) ?>" data-confirm="Hapus pemilihan ini beserta semua calonnya? Tindakan ini tidak dapat dibatalkan." class="m-0">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
        </form>
      <?php endif; ?>
    </div>
  </div>
</div>

<?php if ($isDraft || $status === 'scheduled'): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-3">Kesiapan pemilihan</h3>
  <ul class="checklist list-unstyled mb-0">
    <?php foreach ($ready['items'] as $it): ?>
      <li class="<?= $it[1] ? 'ok' : 'bad' ?>">
        <span class="mark"><?= $it[1] ? '&#10003;' : '&#10007;' ?></span>
        <?= e($it[0]) ?><?= $it[2] !== '' ? ' <span class="text-secondary small">(' . e($it[2]) . ')</span>' : '' ?>
      </li>
    <?php endforeach; ?>
  </ul>
  <?php if ($isDraft && $ready['ok']): ?>
    <p class="small text-secondary mt-3 mb-0">Semua syarat terpenuhi. Pemilihan dapat dijadwalkan.</p>
  <?php endif; ?>
</div>
<?php endif; ?>

<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <h3 class="h5 mb-0">Surat suara (<?= count($options) ?> pilihan)</h3>
  <?php if ($isDraft): ?>
    <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/options/create')) ?>">+ Tambah Pilihan</a>
  <?php endif; ?>
</div>
<?php if (!$isDraft): ?>
  <p class="small text-secondary">Calon terkunci. Kembalikan pemilihan ke Draf bila perlu mengubahnya (hanya bisa dari status Terjadwal).</p>
<?php endif; ?>

<?php if (!$options): ?>
  <div class="glass p-4 text-center text-secondary">Belum ada calon di surat suara.</div>
<?php endif; ?>

<div class="row g-3 mb-4">
  <?php foreach ($options as $o): ?>
    <div class="col-lg-6">
      <div class="glass option-card h-100">
        <div class="d-flex justify-content-between align-items-start mb-3">
          <div class="d-flex align-items-center gap-3">
            <div class="ballot-no"><?= (int) $o['ballot_number'] ?></div>
            <div class="fw-semibold"><?= e($o['option_name']) ?></div>
          </div>
          <?php if ($isDraft): ?>
            <div class="d-flex gap-2">
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/edit')) ?>">Ubah</a>
              <form method="post" action="<?= e(url('/elections/' . $id . '/options/' . (int) $o['id'] . '/delete')) ?>"
                    data-confirm="Hapus pilihan nomor <?= (int) $o['ballot_number'] ?>?" class="m-0">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-danger">Hapus</button>
              </form>
            </div>
          <?php endif; ?>
        </div>

        <?php foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos): ?>
          <?php if (empty($o['members'][$pos])) { continue; } $m = $o['members'][$pos]; ?>
          <div class="d-flex align-items-center gap-3 mb-2">
            <?php if (!empty($m['photo'])): ?>
              <img class="avatar" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto <?= e($m['full_name']) ?>" width="56" height="56">
            <?php else: ?>
              <div class="avatar avatar-empty"><?= e(mb_strtoupper(mb_substr((string) $m['full_name'], 0, 1))) ?></div>
            <?php endif; ?>
            <div>
              <div><?= e($m['full_name']) ?></div>
              <div class="small text-secondary">
                <?= e(\App\Models\Candidate::positionLabel($pos)) ?><?= !empty($m['class_name']) ? ' &middot; ' . e($m['class_name']) : '' ?>
              </div>
            </div>
          </div>
        <?php endforeach; ?>

        <?php if (!empty($o['vision'])): ?>
          <div class="small mt-3"><span class="text-secondary">Visi:</span> <?= e(mb_strimwidth((string) $o['vision'], 0, 160, '...')) ?></div>
        <?php endif; ?>
        <?php if (!empty($o['mission'])): ?>
          <div class="small mt-1"><span class="text-secondary">Misi:</span> <?= e(mb_strimwidth((string) $o['mission'], 0, 160, '...')) ?></div>
        <?php endif; ?>
      </div>
    </div>
  <?php endforeach; ?>
</div>

<div class="glass p-4">
  <h3 class="h5 mb-3">Pengaturan pembukaan hasil</h3>
  <div class="row g-2 small">
    <div class="col-12 col-md-6">Durasi countdown: <strong><?= (int) $settings['countdown_seconds'] ?> detik</strong></div>
    <?php foreach ($settingLabels as $k => $label): ?>
      <div class="col-12 col-md-6"><?= e($label) ?>: <strong><?= (int) $settings[$k] === 1 ? 'Ya' : 'Tidak' ?></strong></div>
    <?php endforeach; ?>
  </div>
</div>
'@

$V_CandidatesForm = @'
<?php // NESTA-FASE04
$isEdit = $option !== null;
$hasOld = !empty($_SESSION['_old']);
$val = static fn(string $k, string $d): string => $hasOld ? old($k) : $d;
$isPair = $e['election_type'] === 'pair';
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">&larr; Kembali ke <?= e($e['election_name']) ?></a></div>
    <h2 class="h3 mb-1"><?= $isEdit ? 'Ubah Pilihan' : 'Tambah Pilihan' ?></h2>
    <p class="text-secondary">
      Pemilihan <?= $isPair ? 'berpasangan: isi data Ketua dan Wakil.' : 'perorangan: isi data satu calon.' ?>
      Foto opsional (JPG, PNG, atau WEBP, maksimal 2 MB).
    </p>

    <form method="post" action="<?= e(url($action)) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <label for="ballot_number" class="form-label">Nomor urut di surat suara</label>
        <input type="number" class="form-control w-input-sm" id="ballot_number" name="ballot_number" min="1" max="99" required
               value="<?= e($val('ballot_number', (string) $nextNo)) ?>">
      </div>

      <?php foreach ($positions as $pos):
          $m = $isEdit ? ($option['members'][$pos] ?? []) : [];
          $label = \App\Models\Candidate::positionLabel($pos);
      ?>
        <div class="glass p-4 mb-3">
          <h3 class="h5 mb-3"><?= e($label) ?></h3>
          <div class="mb-3">
            <label class="form-label" for="m_name_<?= e($pos) ?>">Nama lengkap <?= e($label) ?></label>
            <input type="text" class="form-control" id="m_name_<?= e($pos) ?>" name="m_name[<?= e($pos) ?>]" maxlength="120" required
                   value="<?= e($val('name_' . $pos, (string) ($m['full_name'] ?? ''))) ?>">
          </div>
          <div class="mb-3">
            <label class="form-label" for="m_class_<?= e($pos) ?>">Kelas <span class="text-secondary">(boleh kosong)</span></label>
            <input type="text" class="form-control w-input-md" id="m_class_<?= e($pos) ?>" name="m_class[<?= e($pos) ?>]" maxlength="30"
                   value="<?= e($val('class_' . $pos, (string) ($m['class_name'] ?? ''))) ?>">
          </div>
          <div class="mb-3">
            <label class="form-label" for="m_bio_<?= e($pos) ?>">Biografi singkat <span class="text-secondary">(boleh kosong)</span></label>
            <textarea class="form-control" id="m_bio_<?= e($pos) ?>" name="m_bio[<?= e($pos) ?>]" rows="3" maxlength="1000"><?= e($val('bio_' . $pos, (string) ($m['biography'] ?? ''))) ?></textarea>
          </div>
          <div>
            <label class="form-label" for="m_photo_<?= e($pos) ?>">Foto</label>
            <?php if (!empty($m['photo'])): ?>
              <div class="d-flex align-items-center gap-3 mb-2">
                <img class="avatar avatar-lg" src="<?= e(url('/media/' . $m['photo'])) ?>" alt="Foto saat ini" width="80" height="80">
                <div class="form-check">
                  <input class="form-check-input" type="checkbox" id="m_remove_<?= e($pos) ?>" name="m_remove[<?= e($pos) ?>]" value="1">
                  <label class="form-check-label" for="m_remove_<?= e($pos) ?>">Hapus foto ini</label>
                </div>
              </div>
              <div class="form-text mb-2">Pilih berkas baru di bawah untuk mengganti foto.</div>
            <?php endif; ?>
            <input type="file" class="form-control" id="m_photo_<?= e($pos) ?>" name="m_photo[<?= e($pos) ?>]" accept="image/jpeg,image/png,image/webp">
          </div>
        </div>
      <?php endforeach; ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Visi dan misi</h3>
        <div class="mb-3">
          <label for="vision" class="form-label">Visi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="vision" name="vision" rows="3" maxlength="2000"><?= e($val('vision', (string) ($option['vision'] ?? ''))) ?></textarea>
        </div>
        <div>
          <label for="mission" class="form-label">Misi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="mission" name="mission" rows="4" maxlength="2000"><?= e($val('mission', (string) ($option['mission'] ?? ''))) ?></textarea>
        </div>
      </div>

      <div class="d-flex gap-2">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Pilihan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/elections/' . (int) $e['id'])) ?>">Batal</a>
      </div>
      <?php if ($hasOld): ?>
        <p class="small text-secondary mt-3">Jika Anda sebelumnya memilih foto, pilih ulang berkas fotonya.</p>
      <?php endif; ?>
    </form>
  </div>
</div>
'@

$A_ElectionsCss = @'
/* NESTA-FASE04 - gaya untuk halaman pemilihan dan calon */
.w-input-sm { max-width: 140px; }
.w-input-md { max-width: 220px; }

.option-card { padding: 20px; }
.ballot-no {
  width: 44px; height: 44px; flex: 0 0 44px; border-radius: 12px; display: grid; place-items: center;
  font-size: 1.3rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #2563eb, #7c3aed);
}

.avatar { width: 56px; height: 56px; border-radius: 50%; object-fit: cover; border: 2px solid rgba(255, 255, 255, .2); flex: 0 0 auto; }
.avatar-lg { width: 80px; height: 80px; }
.avatar-empty {
  display: grid; place-items: center; font-weight: 700; color: #c4b5fd;
  background: rgba(167, 139, 250, .18);
}

.checklist li { display: flex; align-items: center; gap: 10px; padding: 6px 0; }
.checklist .mark {
  width: 24px; height: 24px; flex: 0 0 24px; border-radius: 50%; display: grid; place-items: center; font-size: .8rem; font-weight: 700;
}
.checklist .ok .mark  { background: #34d39922; color: #34d399; border: 1px solid #34d399; }
.checklist .bad .mark { background: #f8717122; color: #f87171; border: 1px solid #f87171; }
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan hasil Fase 03'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 03...' 900

    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan. Jalankan dulu skrip Fase 01, 02, dan 03.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('bootstrap\web.php','app\Helpers\Router.php','app\Helpers\View.php','app\Services\AuditService.php','app\Models\Account.php','app\Models\AuditLog.php','app\Controllers\UserController.php','app\Views\layouts\main.php','public\assets\css\admin.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 03 belum lengkap.'); throw ('File Fase 03 hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -notmatch 'NESTA-FASE0[234]') {
        Say-Warn 'routes/web.php tidak berasal dari skrip sebelumnya (sudah Anda ubah). File itu akan dilewati; gunakan -Force jika ingin diganti.'
    }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    if ($mysql) { Say-Info ('MySQL : ' + $mysql) } else { Say-Warn 'MySQL client tidak ditemukan; pemeriksaan database dilewati.' }

    if ($php) {
        $gd = (Invoke-Native $php @('-r', "echo (function_exists('imagecreatefromstring') && function_exists('imagejpeg')) ? 'ok' : 'no';")).Output.Trim()
        if ($gd -eq 'ok') { Say-Ok 'Ekstensi GD aktif (dibutuhkan untuk memproses foto calon)' }
        else { Say-Warn 'Ekstensi GD belum aktif: foto calon tidak bisa diunggah. Aktifkan lewat Laragon > Menu > PHP > Extensions > gd.' }
        $lim = (Invoke-Native $php @('-r', "echo ini_get('upload_max_filesize') . ' / ' . ini_get('post_max_size');")).Output.Trim()
        Say-Info ('Batas unggah PHP (upload_max_filesize / post_max_size): ' + $lim + '  (minimal 2M)')
    }

    if ($mysql) {
        $my = @('-u', $DbUser)
        if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
        $q = Invoke-Native $mysql ($my + @('-N','-B','-e',
            'SELECT (SELECT COUNT(*) FROM nesta_evoting.elections) + (SELECT COUNT(*) FROM nesta_evoting.ballot_options) + (SELECT COUNT(*) FROM nesta_evoting.candidate_members) + (SELECT COUNT(*) FROM nesta_evoting.election_settings) + (SELECT COUNT(*) FROM nesta_evoting.election_voters);'))
        if ($q.Code -eq 0) { Say-Ok 'Tabel elections, ballot_options, candidate_members, election_settings bisa diakses' }
        else { Say-Warn 'Database belum bisa diakses. Pastikan MySQL menyala (Start All).' }
    }
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Menyiapkan folder'
    # -------------------------------------------------------------
    foreach ($d in @('app/Views/elections','app/Views/candidates','app/Helpers','app/Models','app/Services','app/Controllers','public/assets/css','storage/uploads/candidates')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 25 'Folder siap'; $pct = 25

    # -------------------------------------------------------------
    Show-Step 3 'Menulis file Fase 04'
    # -------------------------------------------------------------
    Write-ProjectFile 'app/Helpers/Input.php'                    $F_Input               'Membaca isian formulir dengan aman'
    Write-ProjectFile 'app/Services/UploadService.php'           $F_UploadService       'Unggah foto calon: periksa isi berkas, perkecil, nama acak, simpan di storage'
    Write-ProjectFile 'app/Services/ElectionService.php'         $F_ElectionService     'Aturan perpindahan status pemilihan'

    Write-ProjectFile 'app/Models/Election.php'                  $F_ElectionModel       'Model pemilihan (kerangka kosong dari Fase 01 diisi)'
    Write-ProjectFile 'app/Models/Candidate.php'                 $F_CandidateModel      'Model pilihan di surat suara dan anggotanya (kerangka kosong diisi)'

    Write-ProjectFile 'app/Controllers/ElectionController.php'   $F_ElectionController  'Halaman pemilihan: daftar, buat, ubah, status, hapus (kerangka kosong diisi)'
    Write-ProjectFile 'app/Controllers/CandidateController.php'  $F_CandidateController 'Halaman tambah/ubah/hapus pilihan dan calon'
    Write-ProjectFile 'app/Controllers/MediaController.php'      $F_MediaController     'Menampilkan foto calon dari storage'

    Write-ProjectFile 'app/Views/elections/index.php'           $V_ElectionsIndex      'Daftar pemilihan'
    Write-ProjectFile 'app/Views/elections/_form.php'           $V_ElectionsForm       'Formulir pemilihan (dipakai buat dan ubah)'
    Write-ProjectFile 'app/Views/elections/create.php'          $V_ElectionsCreate     'Halaman buat pemilihan'
    Write-ProjectFile 'app/Views/elections/edit.php'            $V_ElectionsEdit       'Halaman ubah pemilihan'
    Write-ProjectFile 'app/Views/elections/show.php'            $V_ElectionsShow       'Halaman rincian pemilihan, daftar periksa, surat suara'
    Write-ProjectFile 'app/Views/candidates/form.php'           $V_CandidatesForm      'Formulir pilihan dan calon (perorangan atau pasangan)'
    Write-ProjectFile 'public/assets/css/elections.css'         $A_ElectionsCss        'Gaya kartu calon, foto bulat, daftar periksa'

    # File Fase 02/03 yang diperbarui
    Write-ProjectFile 'routes/web.php'                           $F_Routes              'Ditambah 14 rute baru di bagian bawah (elections, options, media). Rute lama tidak berubah'
    Write-ProjectFile 'app/Views/layouts/main.php'              $V_LayoutMain          'Menu "Pemilihan" untuk Super Admin dan Admin; memuat elections.css'
    Write-ProjectFile 'app/Views/dashboard/index.php'            $V_Dashboard           'Kartu menu Pemilihan menjadi Aktif dan bisa diklik'

    Say-Ok ('Baru/diisi: {0}, diperbarui: {1}, dilewati: {2}' -f $script:Counts.New, $script:Counts.Updated, $script:Counts.Skipped)
    if ($script:BackupDir) { Say-Info ('File lama yang ditimpa dicadangkan di: ' + $script:BackupDir) }
    Move-Bar $pct 55 'Penulisan file selesai'; $pct = 55

    # -------------------------------------------------------------
    Show-Step 4 'Memeriksa sintaks kode PHP'
    # -------------------------------------------------------------
    $lintFail = 0
    if (-not $php) { Say-Warn 'PHP tidak ditemukan, pemeriksaan dilewati.' }
    else {
        $phpFiles = @($script:Written | Where-Object { $_ -like '*.php' })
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
    Move-Bar $pct 75 'Pemeriksaan sintaks selesai'; $pct = 75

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
        foreach ($pth in @('/dashboard','/elections','/elections/create','/elections/1','/elections/1/options/create','/media/0123456789abcdef0123456789abcdef.jpg')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke halaman login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        $code = Get-HttpStatus ($baseUrl + '/assets/css/elections.css')
        if ($code -eq 200) { Say-Ok '/assets/css/elections.css dapat dimuat' } else { Say-Warn ('/assets/css/elections.css memberi kode ' + $code) }

        Say-Info 'Folder storage/uploads berada di luar folder public sehingga foto hanya bisa dibuka lewat /media/ setelah login.'
        Say-Info 'Uji di balik login (buat pemilihan, tambah calon, unggah foto) dilakukan manual, lihat daftar uji di chat.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login secara manual.'
        $baseUrl = $candidates[0]
    }
    Move-Bar $pct 90 'Uji cepat selesai'; $pct = 90

    # -------------------------------------------------------------
    Show-Step 6 'Ringkasan perubahan'
    # -------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 500
    Move-Bar $pct 100 'Fase 04 selesai'; $pct = 100
    Write-Host ''

    $changed = @($script:Changes | Where-Object { $_.Kind -eq 'DIUBAH' })
    $filled  = @($script:Changes | Where-Object { $_.Kind -eq 'DIISI' })
    $added   = @($script:Changes | Where-Object { $_.Kind -eq 'BARU' })

    if ($changed.Count -gt 0) {
        Write-Host '  FILE LAMA YANG DIUBAH:' -ForegroundColor Yellow
        foreach ($c in $changed) {
            Write-Host ('   ~ ' + $c.Rel) -ForegroundColor Yellow
            Write-Host ('       ' + $c.Note) -ForegroundColor Gray
        }
        Write-Host ''
    }
    if ($filled.Count -gt 0) {
        Write-Host '  KERANGKA KOSONG DARI FASE 01 YANG KINI DIISI:' -ForegroundColor Cyan
        foreach ($c in $filled) { Write-Host ('   * ' + $c.Rel) -ForegroundColor Cyan }
        Write-Host ''
    }
    if ($added.Count -gt 0) {
        Write-Host '  FILE BARU:' -ForegroundColor Green
        foreach ($c in $added) { Write-Host ('   + ' + $c.Rel) -ForegroundColor Green }
        Write-Host ''
    }

    Show-Box @(
        'FASE 04 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Menu baru: Pemilihan (Super Admin dan Admin/Panitia)',
        'Alur: Buat pemilihan > tambah calon > Jadwalkan > Mulai > Tutup'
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
