<#
.SYNOPSIS
    NESTA E-VOTING - Installer Fase 00 (persiapan project di Laragon)

.DESCRIPTION
    Skrip ini akan:
      1. Memeriksa Laragon, PHP, MySQL, dan Composer
      2. Membuat seluruh struktur folder project
      3. Menulis file dasar (config, bootstrap, schema.sql, halaman cek status)
      4. Menjalankan composer install
      5. Membuat database nesta_evoting + 17 tabel + akun Super Admin awal

    Aman dijalankan berulang kali: file yang sudah ada tidak ditimpa (kecuali memakai -Force).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-nesta-evoting.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-nesta-evoting.ps1 -SkipComposer -NoAnimation
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$DbUser      = 'root',
    [string]$DbPass      = '',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$SkipComposer,
    [switch]$SkipDatabase,
    [switch]$NoAnimation,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Installer' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames  = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Created = 0
$script:Skipped = 0
$script:Warnings = New-Object System.Collections.ArrayList

# =====================================================================
#  BAGIAN A - FUNGSI TAMPILAN (warna, animasi, progress bar)
# =====================================================================

function Pause-Ms { param([int]$Ms) if (-not $NoAnimation) { Start-Sleep -Milliseconds $Ms } }

function Write-Typing {
    param([string]$Text, [ConsoleColor]$Color = 'White', [int]$Delay = 12)
    foreach ($c in $Text.ToCharArray()) {
        Write-Host $c -NoNewline -ForegroundColor $Color
        Pause-Ms $Delay
    }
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
    for ($i = 0; $i -lt $rows.Count; $i++) {
        Write-Host ('    ' + $rows[$i]) -ForegroundColor $colors[$i]
        Pause-Ms 90
    }
    Write-Host ''
    Write-Host '    ' -NoNewline
    Write-Typing 'E - V O T I N G   |   Installer Project (Laragon)' 'White' 14
    Write-Host ('    ' + ('=' * 52)) -ForegroundColor DarkGray
    Write-Host ''
}

function Draw-Bar {
    param([int]$Percent, [string]$Label = '')
    $w = 30
    $f = [int][math]::Floor($w * $Percent / 100)
    Write-Host "`r  [" -NoNewline -ForegroundColor DarkGray
    Write-Host ($BLOCK * $f) -NoNewline -ForegroundColor Cyan
    Write-Host ($SHADE * ($w - $f)) -NoNewline -ForegroundColor DarkGray
    Write-Host ('] {0,3}%  {1}' -f $Percent, $Label.PadRight(40)) -NoNewline -ForegroundColor White
}

function Move-Bar {
    param([int]$From, [int]$To, [string]$Label = '')
    for ($p = $From; $p -lt $To; $p += 2) { Draw-Bar $p $Label; Pause-Ms 10 }
    Draw-Bar $To $Label
    Write-Host ''
}

function Show-Step {
    param([int]$N, [string]$Title)
    Write-Host ''
    Write-Host ('  LANGKAH {0}/{1} ' -f $N, $TotalSteps) -NoNewline -BackgroundColor DarkCyan -ForegroundColor White
    Write-Host (' ' + $Title) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 62)) -ForegroundColor DarkGray
}

function Show-Spin {
    param([string]$Text, [int]$Ms = 700)
    if ($NoAnimation) { return }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($sw.ElapsedMilliseconds -lt $Ms) {
        Write-Host ("`r  {0} {1}   " -f $script:Frames[$i % $script:Frames.Count], $Text) -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds 80; $i++
    }
    Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline
}

function Wait-JobSpin {
    param($Job, [string]$Text)
    $sw = [Diagnostics.Stopwatch]::StartNew(); $i = 0
    while ($Job.State -eq 'Running') {
        $t = [TimeSpan]::FromMilliseconds($sw.ElapsedMilliseconds).ToString('mm\:ss')
        Write-Host ("`r  {0} {1} ({2})   " -f $script:Frames[$i % $script:Frames.Count], $Text, $t) -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds 100; $i++
    }
    Write-Host ("`r" + (' ' * 78) + "`r") -NoNewline
    $res = Receive-Job $Job | Select-Object -Last 1
    Remove-Job $Job -Force
    return $res
}

function Show-Box {
    param([string[]]$Lines, [ConsoleColor]$Color = 'Green')
    $w = ($Lines | Measure-Object -Property Length -Maximum).Maximum + 4
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
    foreach ($l in $Lines) { Write-Host ('  |  ' + $l.PadRight($w - 2) + '|') -ForegroundColor $Color }
    Write-Host ('  +' + ('-' * $w) + '+') -ForegroundColor $Color
}

# =====================================================================
#  BAGIAN B - FUNGSI BANTU (cari program, jalankan perintah, tulis file)
# =====================================================================

function Find-Tool {
    param([string]$Name, [string[]]$Patterns)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    foreach ($p in $Patterns) {
        $f = Get-ChildItem -Path $p -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}

function Invoke-Native {
    param([string]$Exe, [string[]]$Arguments)
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Exe @Arguments 2>&1 | ForEach-Object { "$_" }
        return [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n") }
    }
    finally { $ErrorActionPreference = $old }
}

function New-RandomHex {
    param([int]$Bytes = 32)
    $b = New-Object byte[] $Bytes
    $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
    $rng.GetBytes($b); $rng.Dispose()
    return ([BitConverter]::ToString($b) -replace '-', '').ToLower()
}

function New-RandomPassword {
    param([int]$Length = 14)
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'
    $b = New-Object byte[] $Length
    $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
    $rng.GetBytes($b); $rng.Dispose()
    $sb = New-Object System.Text.StringBuilder
    foreach ($x in $b) { [void]$sb.Append($chars[$x % $chars.Length]) }
    return $sb.ToString()
}

function Write-ProjectFile {
    param([string]$Rel, [string]$Content, [switch]$NeverOverwrite)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $exists = Test-Path $full
    if ($exists -and ((-not $Force) -or $NeverOverwrite)) {
        Write-Host ('  [=] {0}  (sudah ada, dilewati)' -f $Rel) -ForegroundColor DarkYellow
        $script:Skipped++
        return
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($full, $Content, $enc)
    Write-Host ('  [+] {0}' -f $Rel) -ForegroundColor Green
    $script:Created++
    Pause-Ms 18
}

# =====================================================================
#  BAGIAN C - ISI FILE PROJECT (template)
# =====================================================================

$T_ComposerJson = @'
{
    "name": "nesta/evoting",
    "description": "NESTA E-VOTING - Aplikasi pemilihan sekolah berbasis QR Code",
    "type": "project",
    "require": {
        "php": ">=8.2",
        "endroid/qr-code": "^5.0",
        "dompdf/dompdf": "^3.0",
        "phpoffice/phpspreadsheet": "^2.0",
        "vlucas/phpdotenv": "^5.6"
    },
    "autoload": {
        "psr-4": {
            "App\\": "app/"
        }
    },
    "config": {
        "optimize-autoloader": true,
        "sort-packages": true
    }
}
'@

$T_EnvExample = @'
APP_NAME=NESTA E-VOTING
APP_ENV=local
APP_DEBUG=true
APP_URL=http://nesta-evoting.test
APP_KEY=

DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=nesta_evoting
DB_USER=root
DB_PASS=

TOKEN_PEPPER=
SESSION_SECURE=false
'@

$T_EnvReal = @'
APP_NAME=NESTA E-VOTING
APP_ENV=local
APP_DEBUG=true
APP_URL=http://nesta-evoting.test
APP_KEY={{APP_KEY}}

DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=nesta_evoting
DB_USER={{DB_USER}}
DB_PASS={{DB_PASS}}

TOKEN_PEPPER={{TOKEN_PEPPER}}
SESSION_SECURE=false
'@

$T_Gitignore = @'
.env
/vendor/
/storage/uploads/*
/storage/qr/*
/storage/reports/*
/storage/logs/*
/storage/backups/*
/storage/cache/*
!.gitkeep
Thumbs.db
.DS_Store
.vscode/
'@

$T_Readme = @'
# NESTA E-VOTING

Aplikasi pemilihan sekolah: login QR Code, multi-election, pembukaan hasil oleh Kepala Sekolah.

## Teknologi
PHP 8.2+, MySQL 8, Bootstrap 5, Chart.js, Endroid QR Code, Dompdf, PhpSpreadsheet.

## Menjalankan di Laragon
1. Start All di Laragon (Apache + MySQL).
2. Buka http://localhost/nesta-evoting/public/  (atau http://nesta-evoting.test setelah Laragon di-reload).
3. Halaman cek status harus menampilkan semua centang hijau.

## Keamanan
- Hanya folder `public/` yang boleh menjadi document root di server online.
- Jangan pernah meng-upload file `.env` ke Git atau tempat umum.
- Halaman cek status di public/index.php otomatis mati jika APP_ENV bukan `local`.

## Fase pengerjaan
01 Database dan konfigurasi (selesai oleh installer) | 02 Login dan hak akses | 03 Dashboard |
04 Multi-Election dan calon | 05 Pemilih dan QR | 06 Voting dan monitoring |
07 Result Ceremony | 08 PDF, Excel, backup, deployment
'@

$T_Deny = @'
# Folder ini tidak boleh diakses langsung dari web (Apache 2.4)
Require all denied
'@

$T_PublicHtaccess = @'
Options -Indexes

<IfModule mod_rewrite.c>
    RewriteEngine On
    RewriteCond %{REQUEST_FILENAME} !-f
    RewriteCond %{REQUEST_FILENAME} !-d
    RewriteRule ^ index.php [QSA,L]
</IfModule>
'@

$T_PublicIndex = @'
<?php
declare(strict_types=1);

$root = dirname(__DIR__);
$env  = is_file($root . '/.env') ? (parse_ini_file($root . '/.env', false, INI_SCANNER_RAW) ?: []) : [];

// Halaman ini hanya untuk tahap pengembangan.
if (($env['APP_ENV'] ?? 'production') !== 'local') {
    http_response_code(404);
    exit('Not Found');
}

function e(string $v): string { return htmlspecialchars($v, ENT_QUOTES, 'UTF-8'); }

$checks = [];
$checks[] = ['PHP ' . PHP_VERSION, version_compare(PHP_VERSION, '8.2.0', '>='), 'Dibutuhkan PHP 8.2 atau lebih baru'];
foreach (['pdo_mysql', 'mbstring', 'gd', 'zip', 'openssl', 'fileinfo', 'dom', 'curl'] as $ext) {
    $checks[] = ['Ekstensi ' . $ext, extension_loaded($ext), 'Aktifkan di Laragon > Menu > PHP > Extensions'];
}
$checks[] = ['File .env', is_file($root . '/.env'), 'Salin .env.example menjadi .env'];
$checks[] = ['Library Composer (vendor)', is_file($root . '/vendor/autoload.php'), 'Jalankan composer install'];

$dbMsg = 'Tidak dapat terhubung ke MySQL';
$dbOk  = false;
try {
    $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4',
        $env['DB_HOST'] ?? '127.0.0.1', $env['DB_PORT'] ?? '3306', $env['DB_NAME'] ?? 'nesta_evoting');
    $pdo = new PDO($dsn, $env['DB_USER'] ?? 'root', $env['DB_PASS'] ?? '', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $n = (int) $pdo->query('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE()')->fetchColumn();
    $dbOk  = $n >= 17;
    $dbMsg = $n . ' dari 17 tabel ditemukan';
} catch (Throwable $e) {
    $dbMsg = 'Database belum siap. Start MySQL di Laragon lalu jalankan ulang installer';
}
$checks[] = ['Database nesta_evoting', $dbOk, $dbMsg];

$total = count($checks);
$ok    = count(array_filter($checks, fn($c) => $c[1]));
$pct   = (int) round($ok / $total * 100);
?>
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>NESTA E-VOTING - Status Instalasi</title>
<style>
  :root { --bg1:#0b1020; --bg2:#14213d; --card:rgba(255,255,255,.06); --line:rgba(255,255,255,.12);
          --text:#e8ecf7; --muted:#9aa7c7; --ok:#34d399; --bad:#f87171; --accent:#38bdf8; }
  * { box-sizing: border-box; }
  body { margin:0; min-height:100vh; font-family: system-ui, -apple-system, 'Segoe UI', sans-serif; color:var(--text);
         background: radial-gradient(circle at 20% 10%, #1e3a8a55, transparent 45%), linear-gradient(160deg, var(--bg1), var(--bg2));
         display:flex; justify-content:center; padding:32px 16px; }
  .wrap { width:100%; max-width:720px; }
  h1 { margin:0; font-size:2rem; letter-spacing:.04em;
       background: linear-gradient(90deg,#38bdf8,#a78bfa,#38bdf8); background-size:200% auto;
       -webkit-background-clip:text; background-clip:text; color:transparent; animation: shine 4s linear infinite; }
  p.sub { color:var(--muted); margin:6px 0 24px; }
  .bar { height:12px; background:var(--card); border:1px solid var(--line); border-radius:99px; overflow:hidden; }
  .bar > span { display:block; height:100%; width:0; border-radius:99px;
                background: linear-gradient(90deg,#38bdf8,#34d399); animation: fill 1.4s ease-out forwards; }
  .pct { margin:8px 0 22px; color:var(--muted); font-size:.9rem; }
  .item { display:flex; align-items:center; gap:14px; padding:14px 16px; margin-bottom:10px;
          background:var(--card); border:1px solid var(--line); border-radius:14px; backdrop-filter: blur(6px);
          opacity:0; transform: translateY(12px); animation: rise .5s ease-out forwards; }
  .dot { width:30px; height:30px; flex:0 0 30px; border-radius:50%; display:grid; place-items:center; font-weight:700; }
  .ok  .dot { background:#34d39922; color:var(--ok);  border:1px solid var(--ok); }
  .bad .dot { background:#f8717122; color:var(--bad); border:1px solid var(--bad); }
  .item small { display:block; color:var(--muted); margin-top:2px; }
  .foot { margin-top:22px; color:var(--muted); font-size:.85rem; }
  @keyframes rise  { to { opacity:1; transform:none; } }
  @keyframes fill  { to { width: <?= $pct ?>%; } }
  @keyframes shine { to { background-position: 200% center; } }
</style>
</head>
<body>
<div class="wrap">
  <h1>NESTA E-VOTING</h1>
  <p class="sub">Status instalasi lingkungan pengembangan</p>
  <div class="bar"><span></span></div>
  <div class="pct"><?= $ok ?> dari <?= $total ?> pemeriksaan lolos (<?= $pct ?>%)</div>
<?php foreach ($checks as $i => $c): ?>
  <div class="item <?= $c[1] ? 'ok' : 'bad' ?>" style="animation-delay: <?= 120 + $i * 70 ?>ms">
    <div class="dot"><?= $c[1] ? '&#10003;' : '&#10007;' ?></div>
    <div><?= e($c[0]) ?><small><?= $c[1] ? 'OK' : e($c[2]) ?></small></div>
  </div>
<?php endforeach; ?>
  <div class="foot">Halaman ini otomatis nonaktif jika APP_ENV bukan <b>local</b>.</div>
</div>
</body>
</html>
'@

$T_CfgApp = @'
<?php
return [
    'name'     => env('APP_NAME', 'NESTA E-VOTING'),
    'env'      => env('APP_ENV', 'production'),
    'debug'    => filter_var(env('APP_DEBUG', 'false'), FILTER_VALIDATE_BOOLEAN),
    'url'      => env('APP_URL', 'http://localhost'),
    'timezone' => 'Asia/Jakarta',
    'locale'   => 'id',
];
'@

$T_CfgDb = @'
<?php
return [
    'host'    => env('DB_HOST', '127.0.0.1'),
    'port'    => env('DB_PORT', '3306'),
    'name'    => env('DB_NAME', 'nesta_evoting'),
    'user'    => env('DB_USER', 'root'),
    'pass'    => env('DB_PASS', ''),
    'charset' => 'utf8mb4',
];
'@

$T_CfgSecurity = @'
<?php
return [
    'session_name'        => 'NESTA_SESSION',
    'session_lifetime'    => 120,          // menit
    'session_secure'      => filter_var(env('SESSION_SECURE', 'false'), FILTER_VALIDATE_BOOLEAN),
    'token_bytes'         => 32,           // panjang token QR (byte acak)
    'token_pepper'        => env('TOKEN_PEPPER', ''),
    'qr_default_ttl_hours'=> 24,
    'password_min_length' => 10,
    'pin_max_attempts'    => 5,            // batas salah PIN Kepala Sekolah
    'lockout_minutes'     => 15,
];
'@

$T_CfgPermissions = @'
<?php
// Hak akses per peran. Admin TIDAK otomatis boleh membuka hasil.
return [
    'super_admin' => ['system.manage', 'admin.manage', 'backup.manage', 'election.*', 'audit.view'],
    'admin' => ['election.manage', 'candidate.manage', 'voter.manage', 'qr.manage', 'design.manage', 'monitoring.view', 'report.export'],
    'kepala_sekolah' => ['result.authorize', 'result.view'],
    'pemilih' => ['vote.cast'],
];
'@

$T_BootHelpers = @'
<?php
declare(strict_types=1);

function env(string $key, $default = null)
{
    $v = $_ENV[$key] ?? getenv($key);
    return ($v === false || $v === null || $v === '') ? $default : $v;
}

function base_path(string $path = ''): string
{
    return dirname(__DIR__) . ($path !== '' ? DIRECTORY_SEPARATOR . ltrim($path, '/\\') : '');
}

function config(string $key, $default = null)
{
    static $cache = [];
    [$file, $item] = array_pad(explode('.', $key, 2), 2, null);
    if (!isset($cache[$file])) {
        $p = base_path('config/' . $file . '.php');
        $cache[$file] = is_file($p) ? require $p : [];
    }
    return $item === null ? $cache[$file] : ($cache[$file][$item] ?? $default);
}

function e($value): string
{
    return htmlspecialchars((string) $value, ENT_QUOTES, 'UTF-8');
}
'@

$T_BootApp = @'
<?php
declare(strict_types=1);

require_once __DIR__ . '/helpers.php';

$autoload = base_path('vendor/autoload.php');
if (is_file($autoload)) {
    require_once $autoload;
}

// Baca file .env
if (class_exists('Dotenv\Dotenv')) {
    Dotenv\Dotenv::createImmutable(base_path())->safeLoad();
} elseif (is_file(base_path('.env'))) {
    foreach (parse_ini_file(base_path('.env'), false, INI_SCANNER_RAW) ?: [] as $k => $v) {
        $_ENV[$k] = $v;
    }
}

date_default_timezone_set(config('app.timezone', 'Asia/Jakarta'));

if (config('app.debug')) {
    ini_set('display_errors', '1');
    error_reporting(E_ALL);
} else {
    ini_set('display_errors', '0');
}

if (PHP_SAPI !== 'cli' && session_status() === PHP_SESSION_NONE) {
    ini_set('session.use_strict_mode', '1');
    session_name(config('security.session_name', 'NESTA_SESSION'));
    session_set_cookie_params([
        'lifetime' => 0,
        'path'     => '/',
        'secure'   => (bool) config('security.session_secure', false),
        'httponly' => true,
        'samesite' => 'Strict',
    ]);
    session_start();
}
'@

$T_BootDb = @'
<?php
declare(strict_types=1);

function db(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $c = config('database');
        $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=%s', $c['host'], $c['port'], $c['name'], $c['charset']);
        $pdo = new PDO($dsn, $c['user'], $c['pass'], [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]);
    }
    return $pdo;
}
'@

$T_RoutesWeb = @'
<?php
// Daftar halaman web. Akan diisi mulai Fase 02.
return [
    // ['GET', '/login', 'AuthController@showLogin'],
];
'@

$T_RoutesApi = @'
<?php
// Daftar endpoint REST-style. Akan diisi mulai Fase 06.
return [
    // ['POST', '/api/vote', 'VotingController@store'],
];
'@

$T_Stub = @'
<?php
declare(strict_types=1);

namespace App\{{NS}};

/**
 * {{CLASS}}
 * Dibuat otomatis oleh installer NESTA E-VOTING (Fase 00).
 * Logika akan ditambahkan pada fase pengembangan berikutnya.
 */
final class {{CLASS}}
{
}
'@

$T_Schema = @'
-- =====================================================================
-- NESTA E-VOTING - schema.sql (17 tabel)  MySQL 8 / InnoDB / utf8mb4
-- Aman dijalankan berulang kali (CREATE ... IF NOT EXISTS)
-- =====================================================================
CREATE DATABASE IF NOT EXISTS nesta_evoting CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE nesta_evoting;

CREATE TABLE IF NOT EXISTS roles (
    id          TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_code   VARCHAR(30)  NOT NULL,
    role_name   VARCHAR(60)  NOT NULL,
    description VARCHAR(255) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_roles_code (role_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS users (
    id                   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_id              TINYINT UNSIGNED NOT NULL,
    full_name            VARCHAR(120) NOT NULL,
    username             VARCHAR(50)  NOT NULL,
    email                VARCHAR(120) NULL,
    password_hash        VARCHAR(255) NOT NULL,
    pin_hash             VARCHAR(255) NULL,
    must_change_password TINYINT(1) NOT NULL DEFAULT 0,
    is_active            TINYINT(1) NOT NULL DEFAULT 1,
    last_login_at        DATETIME NULL,
    created_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_username (username),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS elections (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_code VARCHAR(30)  NOT NULL,
    election_name VARCHAR(150) NOT NULL,
    election_type ENUM('individual','pair') NOT NULL DEFAULT 'individual',
    description   TEXT NULL,
    start_at      DATETIME NOT NULL,
    end_at        DATETIME NOT NULL,
    status        ENUM('draft','scheduled','active','closed','published') NOT NULL DEFAULT 'draft',
    created_by    INT UNSIGNED NOT NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_elections_code (election_code),
    KEY idx_elections_status (status),
    CONSTRAINT fk_elections_creator FOREIGN KEY (created_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_designs (
    id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id    INT UNSIGNED NOT NULL,
    logo_path      VARCHAR(255) NULL,
    background_path VARCHAR(255) NULL,
    banner_path    VARCHAR(255) NULL,
    primary_color  CHAR(7) NOT NULL DEFAULT '#0d6efd',
    secondary_color CHAR(7) NOT NULL DEFAULT '#6610f2',
    created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_designs_election (election_id),
    CONSTRAINT fk_designs_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ballot_options (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id   INT UNSIGNED NOT NULL,
    ballot_number SMALLINT UNSIGNED NOT NULL,
    option_name   VARCHAR(150) NOT NULL,
    option_photo  VARCHAR(255) NULL,
    vision        TEXT NULL,
    mission       TEXT NULL,
    is_active     TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_ballot_number (election_id, ballot_number),
    CONSTRAINT fk_ballot_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS candidate_members (
    id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ballot_option_id INT UNSIGNED NOT NULL,
    full_name        VARCHAR(120) NOT NULL,
    position         ENUM('ketua','wakil','calon_tunggal') NOT NULL DEFAULT 'calon_tunggal',
    photo            VARCHAR(255) NULL,
    class_name       VARCHAR(30)  NULL,
    biography        TEXT NULL,
    PRIMARY KEY (id),
    KEY idx_members_option (ballot_option_id),
    CONSTRAINT fk_members_option FOREIGN KEY (ballot_option_id) REFERENCES ballot_options (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS voters (
    id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    student_number VARCHAR(30)  NOT NULL,
    full_name      VARCHAR(120) NOT NULL,
    class_name     VARCHAR(30)  NULL,
    is_active      TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_voters_number (student_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_voters (
    id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id INT UNSIGNED NOT NULL,
    voter_id    INT UNSIGNED NOT NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_election_voter (election_id, voter_id),
    CONSTRAINT fk_ev_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE,
    CONSTRAINT fk_ev_voter    FOREIGN KEY (voter_id)    REFERENCES voters (id)    ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS qr_tokens (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_voter_id INT UNSIGNED NOT NULL,
    token_hash        CHAR(64) NOT NULL,
    expires_at        DATETIME NOT NULL,
    revoked_at        DATETIME NULL,
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_qr_hash (token_hash),
    KEY idx_qr_voter (election_voter_id),
    CONSTRAINT fk_qr_ev FOREIGN KEY (election_voter_id) REFERENCES election_voters (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS voter_participation (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_voter_id INT UNSIGNED NOT NULL,
    used_at           DATETIME NOT NULL,
    status            VARCHAR(20) NOT NULL DEFAULT 'used',
    PRIMARY KEY (id),
    UNIQUE KEY uq_participation_ev (election_voter_id),
    CONSTRAINT fk_part_ev FOREIGN KEY (election_voter_id) REFERENCES election_voters (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- TABEL VOTES: sengaja TIDAK ada kolom identitas pemilih.
-- id        = kode acak 32 karakter (dibuat PHP dengan random_bytes), bukan angka berurutan
-- cast_hour = waktu dibulatkan ke jam, agar tidak bisa dicocokkan dengan voter_participation
CREATE TABLE IF NOT EXISTS votes (
    id               CHAR(32) NOT NULL,
    election_id      INT UNSIGNED NOT NULL,
    ballot_option_id INT UNSIGNED NOT NULL,
    cast_hour        DATETIME NOT NULL,
    PRIMARY KEY (id),
    KEY idx_votes_count (election_id, ballot_option_id),
    CONSTRAINT fk_votes_election FOREIGN KEY (election_id)      REFERENCES elections (id)      ON DELETE RESTRICT,
    CONSTRAINT fk_votes_option   FOREIGN KEY (ballot_option_id) REFERENCES ballot_options (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS result_openings (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id   INT UNSIGNED NOT NULL,
    authorized_by INT UNSIGNED NOT NULL,
    opened_at     DATETIME NOT NULL,
    ip_address    VARCHAR(45) NULL,
    status        ENUM('success','failed') NOT NULL DEFAULT 'success',
    note          VARCHAR(255) NULL,
    PRIMARY KEY (id),
    KEY idx_open_election (election_id),
    CONSTRAINT fk_open_election FOREIGN KEY (election_id)   REFERENCES elections (id),
    CONSTRAINT fk_open_user     FOREIGN KEY (authorized_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_settings (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id       INT UNSIGNED NOT NULL,
    result_public     TINYINT(1) NOT NULL DEFAULT 1,
    countdown_seconds SMALLINT UNSIGNED NOT NULL DEFAULT 10,
    enable_scan_sound TINYINT(1) NOT NULL DEFAULT 1,
    enable_music      TINYINT(1) NOT NULL DEFAULT 1,
    enable_effects    TINYINT(1) NOT NULL DEFAULT 1,
    show_winner_anim  TINYINT(1) NOT NULL DEFAULT 1,
    fullscreen_mode   TINYINT(1) NOT NULL DEFAULT 1,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_settings_election (election_id),
    CONSTRAINT fk_settings_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS audit_logs (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id     INT UNSIGNED NULL,
    action      VARCHAR(80)  NOT NULL,
    entity_type VARCHAR(60)  NULL,
    entity_id   VARCHAR(40)  NULL,
    description VARCHAR(255) NULL,
    ip_address  VARCHAR(45)  NULL,
    user_agent  VARCHAR(255) NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_audit_user (user_id),
    KEY idx_audit_action (action),
    CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS system_settings (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    setting_key   VARCHAR(100) NOT NULL,
    setting_value TEXT NULL,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_system_key (setting_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS backup_logs (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    file_name  VARCHAR(200) NOT NULL,
    file_size  BIGINT UNSIGNED NOT NULL DEFAULT 0,
    status     ENUM('success','failed') NOT NULL DEFAULT 'success',
    created_by INT UNSIGNED NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_backup_user FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- TABEL TAMBAHAN (tidak ada di dokumen awal): membatasi percobaan login / PIN / QR
CREATE TABLE IF NOT EXISTS login_attempts (
    id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier   VARCHAR(100) NOT NULL,
    attempt_type ENUM('admin','pin','qr') NOT NULL,
    ip_address   VARCHAR(45) NULL,
    success      TINYINT(1) NOT NULL DEFAULT 0,
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_attempt_lookup (identifier, attempt_type, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
'@

$T_SeedRoles = @'
USE nesta_evoting;
INSERT IGNORE INTO roles (id, role_code, role_name, description) VALUES
 (1, 'super_admin',    'Super Admin',     'Kontrol sistem, administrator, konfigurasi, backup'),
 (2, 'admin',          'Admin / Panitia', 'Mengelola pemilihan, calon, pemilih, QR, desain, monitoring'),
 (3, 'kepala_sekolah', 'Kepala Sekolah',  'Otorisasi pembukaan hasil dengan PIN'),
 (4, 'pemilih',        'Pemilih',         'Login QR Code dan memberikan satu suara');
'@

# =====================================================================
#  BAGIAN D - PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    Write-Host ''
    $pct = 0

    # ---------------------------------------------------------------
    Show-Step 1 'Memeriksa komputer Anda'
    # ---------------------------------------------------------------
    Show-Spin 'Memindai Laragon, PHP, MySQL, dan Composer...' 1100

    Say-Ok ('Windows PowerShell versi ' + $PSVersionTable.PSVersion)

    if (Test-Path 'C:\laragon') { Say-Ok 'Laragon ditemukan di C:\laragon' }
    else { Say-Warn 'Folder C:\laragon tidak ditemukan. Pastikan Laragon sudah terpasang.' }

    $php         = Find-Tool 'php'      @('C:\laragon\bin\php\php-*\php.exe')
    $mysql       = Find-Tool 'mysql'    @('C:\laragon\bin\mysql\*\bin\mysql.exe')
    $composerBat = Find-Tool 'composer' @('C:\laragon\bin\composer\composer.bat')
    if ($PhpPath   -and (Test-Path $PhpPath))   { $php   = $PhpPath }
    if ($MysqlPath -and (Test-Path $MysqlPath)) { $mysql = $MysqlPath }
    if ($php)   { Say-Info ('PHP yang dipakai   : ' + $php) }
    if ($mysql) { Say-Info ('MySQL yang dipakai : ' + $mysql) }
    $composerPhar = $null
    $pharCandidate = Get-ChildItem 'C:\laragon\bin\composer\composer.phar' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pharCandidate) { $composerPhar = $pharCandidate.FullName }

    if ($php) {
        $verText = (Invoke-Native $php @('-r', 'echo PHP_VERSION;')).Output.Trim()
        $verNum  = $null
        try { $verNum = [version](($verText -replace '[^0-9.].*$', '')) } catch {}
        if ($verNum -and $verNum -ge [version]'8.2') { Say-Ok ("PHP $verText ditemukan (syarat minimal 8.2 terpenuhi)") }
        else { Say-Warn ("PHP $verText ditemukan, tetapi proyek ini butuh PHP 8.2+. Ganti versi lewat Laragon > Menu > PHP.") }

        $mods = ((Invoke-Native $php @('-m')).Output -split "`n") | ForEach-Object { $_.Trim().ToLower() }
        $need = @('pdo_mysql','mbstring','gd','zip','openssl','fileinfo','dom','curl')
        $missing = @($need | Where-Object { $mods -notcontains $_ })
        if ($missing.Count -eq 0) { Say-Ok 'Semua ekstensi PHP yang dibutuhkan aktif' }
        else { Say-Warn ('Ekstensi PHP belum aktif: ' + ($missing -join ', ') + '  (Laragon > Menu > PHP > Extensions)') }
    }
    else { Say-Fail 'PHP tidak ditemukan. Composer dan pembuatan akun admin akan dilewati.' }

    if ($mysql) { Say-Ok 'MySQL client ditemukan' } else { Say-Warn 'MySQL client tidak ditemukan. Pembuatan database akan dilewati.' }
    if ($composerPhar -and $php) { Say-Ok 'Composer ditemukan (composer.phar)' }
    elseif ($composerBat)        { Say-Ok 'Composer ditemukan' }
    else                         { Say-Warn 'Composer tidak ditemukan. Langkah composer install akan dilewati.' }

    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # ---------------------------------------------------------------
    Show-Step 2 'Membuat struktur folder'
    # ---------------------------------------------------------------
    if (-not (Test-Path $BasePath)) { New-Item -ItemType Directory -Path $BasePath -Force | Out-Null }
    if ((Test-Path $ProjectRoot) -and (Get-ChildItem $ProjectRoot -Force -ErrorAction SilentlyContinue)) {
        Say-Info 'Folder project sudah ada. File yang sudah ada tidak akan ditimpa.'
    }

    $Folders = @(
        'app/Controllers','app/Models','app/Services','app/Middleware','app/Helpers',
        'app/Views/layouts','app/Views/auth','app/Views/dashboard','app/Views/elections','app/Views/candidates',
        'app/Views/voters','app/Views/voting','app/Views/results','app/Views/ceremony','app/Views/reports','app/Views/settings',
        'bootstrap','config','database/migrations','database/seeds',
        'public/assets/css','public/assets/js','public/assets/images','public/assets/sounds','public/assets/fonts',
        'routes','storage/uploads','storage/qr','storage/reports','storage/logs','storage/backups','storage/cache',
        'tests/Unit','tests/Feature','tests/Security'
    )
    foreach ($f in $Folders) {
        $p = Join-Path $ProjectRoot ($f -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null }
        Write-Host ('  [+] ' + $f + '/') -ForegroundColor Green
        Pause-Ms 12
    }
    Say-Ok ('{0} folder siap' -f $Folders.Count)
    Move-Bar $pct 30 'Folder selesai'; $pct = 30

    # ---------------------------------------------------------------
    Show-Step 3 'Menulis file dasar project'
    # ---------------------------------------------------------------
    $appKey  = New-RandomHex 32
    $pepper  = New-RandomHex 32
    $envReal = $T_EnvReal.Replace('{{APP_KEY}}', $appKey).Replace('{{TOKEN_PEPPER}}', $pepper).Replace('{{DB_USER}}', $DbUser).Replace('{{DB_PASS}}', $DbPass)

    Write-ProjectFile 'composer.json'  $T_ComposerJson
    Write-ProjectFile '.env.example'   $T_EnvExample
    Write-ProjectFile '.env'           $envReal -NeverOverwrite
    Write-ProjectFile '.gitignore'     $T_Gitignore
    Write-ProjectFile 'README.md'      $T_Readme

    Write-ProjectFile 'public/index.php'  $T_PublicIndex
    Write-ProjectFile 'public/.htaccess'  $T_PublicHtaccess

    Write-ProjectFile 'config/app.php'         $T_CfgApp
    Write-ProjectFile 'config/database.php'    $T_CfgDb
    Write-ProjectFile 'config/security.php'    $T_CfgSecurity
    Write-ProjectFile 'config/permissions.php' $T_CfgPermissions

    Write-ProjectFile 'bootstrap/helpers.php'  $T_BootHelpers
    Write-ProjectFile 'bootstrap/app.php'      $T_BootApp
    Write-ProjectFile 'bootstrap/database.php' $T_BootDb

    Write-ProjectFile 'routes/web.php' $T_RoutesWeb
    Write-ProjectFile 'routes/api.php' $T_RoutesApi

    $stubs = @(
        @{ NS = 'Controllers'; Names = @('AuthController','ElectionController','VotingController','ResultController') },
        @{ NS = 'Models';      Names = @('User','Election','Candidate','Voter','Vote') },
        @{ NS = 'Services';    Names = @('QRService','VotingService','ResultService','ReportService') },
        @{ NS = 'Middleware';  Names = @('AuthMiddleware','RoleMiddleware','CsrfMiddleware') }
    )
    foreach ($g in $stubs) {
        foreach ($n in $g.Names) {
            $c = $T_Stub.Replace('{{NS}}', $g.NS).Replace('{{CLASS}}', $n)
            Write-ProjectFile ('app/{0}/{1}.php' -f $g.NS, $n) $c
        }
    }

    Write-ProjectFile 'database/schema.sql'            $T_Schema
    Write-ProjectFile 'database/seeds/001_roles.sql'   $T_SeedRoles

    foreach ($d in @('app','bootstrap','config','database','routes','storage','tests')) {
        Write-ProjectFile ($d + '/.htaccess') $T_Deny
    }

    # .gitkeep untuk folder yang masih kosong
    foreach ($f in $Folders) {
        $p = Join-Path $ProjectRoot ($f -replace '/', '\')
        if (-not (Get-ChildItem $p -Force -ErrorAction SilentlyContinue)) {
            [System.IO.File]::WriteAllText((Join-Path $p '.gitkeep'), '')
        }
    }

    Say-Ok ('{0} file dibuat, {1} dilewati karena sudah ada' -f $script:Created, $script:Skipped)
    Move-Bar $pct 50 'File dasar selesai'; $pct = 50

    # ---------------------------------------------------------------
    Show-Step 4 'Mengunduh library (Composer)'
    # ---------------------------------------------------------------
    $composerOk = $false
    if ($SkipComposer) { Say-Info 'Dilewati (parameter -SkipComposer).' }
    elseif (-not $php -or (-not $composerPhar -and -not $composerBat)) { Say-Warn 'PHP/Composer tidak lengkap, langkah ini dilewati.' }
    else {
        if ($composerPhar) { $cExe = $php;         $cArgs = @($composerPhar, 'install', '--no-interaction', '--prefer-dist', '--no-progress') }
        else               { $cExe = $composerBat; $cArgs = @('install', '--no-interaction', '--prefer-dist', '--no-progress') }
        Say-Info 'Proses ini membutuhkan internet dan bisa memakan beberapa menit. Mohon tunggu...'

        $job = Start-Job -ScriptBlock {
            param($exe, $argStr, $dir)
            Set-Location $dir
            $ErrorActionPreference = 'Continue'
            $a = $argStr -split '\|'
            $out = & $exe @a 2>&1 | ForEach-Object { "$_" }
            [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($out -join "`n") }
        } -ArgumentList $cExe, ($cArgs -join '|'), $ProjectRoot

        $r = Wait-JobSpin $job 'Menjalankan composer install'
        if ($r -and $r.Code -eq 0 -and (Test-Path (Join-Path $ProjectRoot 'vendor\autoload.php'))) {
            $composerOk = $true
            Say-Ok 'Library berhasil dipasang (QR Code, Dompdf, PhpSpreadsheet, Dotenv)'
            Write-ProjectFile 'vendor/.htaccess' $T_Deny
        }
        else {
            Say-Fail 'composer install gagal. Cuplikan pesan terakhir:'
            if ($r -and $r.Output) { ($r.Output -split "`n" | Select-Object -Last 12) | ForEach-Object { Write-Host ('      ' + $_) -ForegroundColor DarkGray } }
            Say-Info 'Anda bisa mencoba lagi nanti: buka terminal Laragon, cd ke folder project, lalu ketik: composer install'
        }
    }
    Move-Bar $pct 70 'Composer selesai'; $pct = 70

    # ---------------------------------------------------------------
    Show-Step 5 'Menyiapkan database MySQL'
    # ---------------------------------------------------------------
    $dbOk = $false
    $adminPassword = $null
    if ($SkipDatabase) { Say-Info 'Dilewati (parameter -SkipDatabase).' }
    elseif (-not $mysql) { Say-Warn 'MySQL client tidak ditemukan, langkah database dilewati.' }
    else {
        $my = @('-u', $DbUser, '--default-character-set=utf8mb4')
        if ($DbPass -ne '') { $my += ('-p' + $DbPass) }

        Show-Spin 'Menghubungi MySQL...' 800
        $t = Invoke-Native $mysql ($my + @('-N', '-B', '-e', 'SELECT VERSION();'))
        if ($t.Code -ne 0) {
            Say-Warn 'MySQL belum berjalan atau user/password salah. Klik "Start All" di Laragon lalu jalankan skrip ini lagi.'
        }
        else {
            Say-Ok ('Terhubung ke MySQL versi ' + $t.Output.Trim())
            $schemaFwd = (Join-Path $ProjectRoot 'database\schema.sql') -replace '\\', '/'
            $seedFwd   = (Join-Path $ProjectRoot 'database\seeds\001_roles.sql') -replace '\\', '/'

            Show-Spin 'Membuat database dan 17 tabel...' 900
            $s1 = Invoke-Native $mysql ($my + @('-e', ('source ' + $schemaFwd)))
            $s2 = Invoke-Native $mysql ($my + @('-e', ('source ' + $seedFwd)))
            if ($s1.Code -ne 0 -or $s2.Code -ne 0) {
                Say-Fail 'Gagal mengimpor schema.sql. Pesan MySQL:'
                ($s1.Output + "`n" + $s2.Output).Trim() -split "`n" | Select-Object -First 8 | ForEach-Object { Write-Host ('      ' + $_) -ForegroundColor DarkGray }
            }
            else {
                $cnt = (Invoke-Native $mysql ($my + @('-N', '-B', '-e', "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='nesta_evoting';"))).Output.Trim()
                Say-Ok ("Database nesta_evoting siap: $cnt tabel (target 17)")
                if ([int]$cnt -ge 17) { $dbOk = $true }

                # Akun Super Admin awal
                $has = (Invoke-Native $mysql ($my + @('-N', '-B', '-e', "SELECT COUNT(*) FROM nesta_evoting.users WHERE username='superadmin';"))).Output.Trim()
                if ($has -eq '0' -and $php) {
                    $adminPassword = New-RandomPassword 14
                    $tmpPhp = Join-Path $ProjectRoot 'storage\cache\_hash.php'
                    [System.IO.File]::WriteAllText($tmpPhp, '<?php echo password_hash($argv[1], PASSWORD_DEFAULT);')
                    $hash = (Invoke-Native $php @($tmpPhp, $adminPassword)).Output.Trim()
                    Remove-Item $tmpPhp -Force -ErrorAction SilentlyContinue
                    if ($hash.StartsWith('$2y$')) {
                        $tmpSql = Join-Path $ProjectRoot 'database\seeds\_tmp_admin.sql'
                        $sql = "INSERT INTO nesta_evoting.users (role_id, full_name, username, password_hash, must_change_password, is_active) SELECT id, 'Super Administrator', 'superadmin', '$hash', 1, 1 FROM nesta_evoting.roles WHERE role_code = 'super_admin';"
                        [System.IO.File]::WriteAllText($tmpSql, $sql)
                        $ins = Invoke-Native $mysql ($my + @('-e', ('source ' + ($tmpSql -replace '\\', '/'))))
                        Remove-Item $tmpSql -Force -ErrorAction SilentlyContinue
                        if ($ins.Code -eq 0) { Say-Ok 'Akun Super Admin awal dibuat (password acak, wajib diganti saat login pertama)' }
                        else { $adminPassword = $null; Say-Warn 'Gagal membuat akun Super Admin.' }
                    }
                    else { $adminPassword = $null; Say-Warn 'Gagal membuat hash password (cek PHP).' }
                }
                elseif ($has -ne '0') { Say-Info 'Akun superadmin sudah ada, tidak dibuat ulang.' }
            }
        }
    }
    Move-Bar $pct 90 'Database selesai'; $pct = 90

    # ---------------------------------------------------------------
    Show-Step 6 'Ringkasan'
    # ---------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 600
    Move-Bar $pct 100 'Semua langkah selesai'; $pct = 100
    Write-Host ''

    $lines = @(
        'INSTALASI SELESAI',
        '',
        ('Folder project : ' + $ProjectRoot),
        ('File dibuat    : ' + $script:Created),
        ('Composer       : ' + $(if ($composerOk) { 'OK' } else { 'belum' })),
        ('Database       : ' + $(if ($dbOk) { 'OK (17 tabel)' } else { 'belum' })),
        '',
        'Buka di browser:',
        '  http://localhost/nesta-evoting/public/',
        '  http://nesta-evoting.test  (setelah Laragon Reload)'
    )
    Show-Box $lines 'Green'

    if ($adminPassword) {
        Write-Host ''
        Show-Box @(
            'AKUN SUPER ADMIN AWAL (catat sekarang, hanya tampil sekali)',
            '',
            'Username : superadmin',
            ('Password : ' + $adminPassword),
            '',
            'Password ini wajib diganti saat halaman login selesai dibuat (Fase 02).'
        ) 'Yellow'
    }

    if ($script:Warnings.Count -gt 0) {
        Write-Host ''
        Write-Host '  Catatan yang perlu diperhatikan:' -ForegroundColor Yellow
        foreach ($w in $script:Warnings) { Write-Host ('   - ' + $w) -ForegroundColor Yellow }
    }

    Write-Host ''
    $ans = Read-Host '  Buka halaman cek status di browser sekarang? (Y/N)'
    if ($ans -match '^[Yy]') { Start-Process 'http://localhost/nesta-evoting/public/' }
    Write-Host ''
    Write-Typing '  Terima kasih! Lanjut ke Fase 02: Login dan Hak Akses.' 'Cyan' 14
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
