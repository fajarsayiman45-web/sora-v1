<#
.SYNOPSIS
    NESTA E-VOTING - Fase 02: Login dan Hak Akses

.DESCRIPTION
    Menambahkan ke project yang sudah dibuat oleh setup-nesta-evoting.ps1:
      - Router + front controller (public/index.php)
      - Halaman login modern (Bootstrap 5, animasi)
      - Session aman, proteksi CSRF, batas percobaan login
      - Pembatas peran (super_admin, admin, kepala_sekolah)
      - Paksa ganti password awal
      - Log aktivitas ke tabel audit_logs
      - Dashboard sementara per peran

    File lama yang masih berupa kerangka (stub) diganti.
    File lain yang akan ditimpa dicadangkan dulu ke storage\cache\backup-fase02-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase02-login.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 02' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$BLOCK = [string][char]0x2588
$SHADE = [string][char]0x2591
$script:Frames   = @('[=   ]','[ =  ]','[  = ]','[   =]','[  = ]','[ =  ]')
$script:Written  = New-Object System.Collections.ArrayList
$script:Counts   = @{ New = 0; Updated = 0; Skipped = 0 }
$script:Warnings = New-Object System.Collections.ArrayList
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
    Write-Typing 'FASE 02  |  Login dan Hak Akses' 'White' 14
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
function Backup-ProjectFile { param([string]$FullPath,[string]$Rel)
    if (-not $script:BackupDir) {
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase02-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $dest = Join-Path $script:BackupDir ($Rel -replace '/', '\')
    $destDir = Split-Path $dest -Parent
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    Copy-Item $FullPath $dest -Force
}
function Write-ProjectFile { param([string]$Rel,[string]$Content,[switch]$AllowOverwrite)
    $full = Join-Path $ProjectRoot ($Rel -replace '/', '\')
    $dir  = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = New-Object System.Text.UTF8Encoding($false)

    if (Test-Path $full) {
        $old = [System.IO.File]::ReadAllText($full)
        $isStub = ($old -match 'Dibuat otomatis oleh installer') -or ($old -match 'Akan diisi mulai Fase')
        $isMine = ($old -match 'NESTA-FASE02')
        if (-not ($isStub -or $isMine -or $AllowOverwrite -or $Force)) {
            Write-Host ('  [=] {0}  (sudah ada dan berbeda, dilewati)' -f $Rel) -ForegroundColor DarkYellow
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
        Write-Host ('  [~] {0}  (diperbarui)' -f $Rel) -ForegroundColor Yellow
        $script:Counts.Updated++
    }
    else {
        [System.IO.File]::WriteAllText($full, $Content, $enc)
        Write-Host ('  [+] {0}' -f $Rel) -ForegroundColor Green
        $script:Counts.New++
    }
    [void]$script:Written.Add($full)
    Pause-Ms 18
}

# =====================================================================
#  ISI FILE
# =====================================================================

$F_PublicIndex = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

use App\Helpers\Router;

require dirname(__DIR__) . '/bootstrap/app.php';
require dirname(__DIR__) . '/bootstrap/database.php';
require dirname(__DIR__) . '/bootstrap/web.php';

header_remove('X-Powered-By');
header('X-Frame-Options: DENY');
header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: same-origin');
header('Cache-Control: no-store');
header("Content-Security-Policy: default-src 'self'; style-src 'self' https://cdn.jsdelivr.net; script-src 'self' https://cdn.jsdelivr.net; img-src 'self' data:; font-src 'self' https://cdn.jsdelivr.net; frame-ancestors 'none'; form-action 'self'; base-uri 'self'");

try {
    $router = new Router(require base_path('routes/web.php'));
    $router->dispatch($_SERVER['REQUEST_METHOD'] ?? 'GET', $_SERVER['REQUEST_URI'] ?? '/');
} catch (Throwable $e) {
    $line = sprintf("[%s] %s in %s:%d\n", date('c'), $e->getMessage(), $e->getFile(), $e->getLine());
    @file_put_contents(base_path('storage/logs/app-' . date('Y-m-d') . '.log'), $line, FILE_APPEND | LOCK_EX);
    if (!headers_sent()) {
        http_response_code(500);
    }
    if (config('app.debug')) {
        echo '<pre>' . e($line) . '</pre>';
    } else {
        echo 'Terjadi kesalahan pada server.';
    }
}
'@

$F_BootWeb = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

// Autoloader cadangan untuk namespace App\ (jika vendor/ belum lengkap)
spl_autoload_register(static function (string $class): void {
    $prefix = 'App\\';
    if (strncmp($class, $prefix, strlen($prefix)) !== 0) {
        return;
    }
    $file = base_path('app/' . str_replace('\\', '/', substr($class, strlen($prefix))) . '.php');
    if (is_file($file)) {
        require_once $file;
    }
});

function base_url(): string
{
    $dir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/index.php'));
    return rtrim($dir, '/');
}

function url(string $path = '/'): string
{
    return base_url() . '/' . ltrim($path, '/');
}

function redirect(string $path): never
{
    header('Location: ' . url($path));
    exit;
}

function flash(string $key, ?string $value = null): ?string
{
    if ($value !== null) {
        $_SESSION['_flash'][$key] = $value;
        return null;
    }
    $v = $_SESSION['_flash'][$key] ?? null;
    unset($_SESSION['_flash'][$key]);
    return $v;
}

function old(string $key): string
{
    return (string) ($_SESSION['_old'][$key] ?? '');
}

function csrf_token(): string
{
    if (empty($_SESSION['_csrf'])) {
        $_SESSION['_csrf'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['_csrf'];
}

function csrf_field(): string
{
    return '<input type="hidden" name="_token" value="' . e(csrf_token()) . '">';
}

function auth_user(): ?array
{
    return $_SESSION['auth'] ?? null;
}

// Hanya REMOTE_ADDR. Header X-Forwarded-For mudah dipalsukan, jangan dipercaya.
function client_ip(): string
{
    return substr((string) ($_SERVER['REMOTE_ADDR'] ?? ''), 0, 45);
}

function abort(int $code, string $message = ''): never
{
    \App\Helpers\View::error($code, $message);
    exit;
}
'@

$F_Routes = @'
<?php
// NESTA-FASE02
// Format: [metode, alamat, 'Controller@method', [middleware]]
// Middleware: auth, guest, csrf, role:nama_peran1,nama_peran2
return [
    ['GET',  '/',                 'AuthController@home',               []],
    ['GET',  '/login',            'AuthController@showLogin',          ['guest']],
    ['POST', '/login',            'AuthController@login',              ['guest', 'csrf']],
    ['POST', '/logout',           'AuthController@logout',             ['auth', 'csrf']],
    ['GET',  '/password/change',  'AuthController@showChangePassword', ['auth']],
    ['POST', '/password/change',  'AuthController@changePassword',     ['auth', 'csrf']],
    ['GET',  '/dashboard',        'DashboardController@index',         ['auth', 'role:super_admin,admin,kepala_sekolah']],
];
'@

$F_Router = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Helpers;

use App\Middleware\AuthMiddleware;
use App\Middleware\CsrfMiddleware;
use App\Middleware\RoleMiddleware;

final class Router
{
    public static string $currentPath = '/';

    public function __construct(private array $routes)
    {
    }

    public function dispatch(string $method, string $uri): void
    {
        $path = rawurldecode((string) parse_url($uri, PHP_URL_PATH));
        $base = base_url();
        if ($base !== '' && strncmp($path, $base, strlen($base)) === 0) {
            $path = substr($path, strlen($base));
        }
        $path = '/' . trim($path, '/');
        self::$currentPath = $path;

        $method      = strtoupper($method);
        $pathMatched = false;

        foreach ($this->routes as $route) {
            [$verb, $pattern, $action] = $route;
            $middleware = $route[3] ?? [];
            $regex = '#^' . preg_replace('#\{[a-zA-Z_]+\}#', '([^/]+)', $pattern) . '$#';

            if (!preg_match($regex, $path, $m)) {
                continue;
            }
            $pathMatched = true;
            if ($verb !== $method) {
                continue;
            }
            array_shift($m);
            $this->runMiddleware($middleware);

            [$controller, $fn] = explode('@', $action, 2);
            $class = 'App\\Controllers\\' . $controller;
            (new $class())->$fn(...$m);
            return;
        }

        if ($pathMatched) {
            abort(405, 'Metode permintaan tidak diizinkan.');
        }
        abort(404, 'Halaman yang Anda cari tidak ditemukan.');
    }

    private function runMiddleware(array $list): void
    {
        foreach ($list as $name) {
            [$key, $arg] = array_pad(explode(':', $name, 2), 2, '');
            match ($key) {
                'auth'  => AuthMiddleware::requireLogin(),
                'guest' => AuthMiddleware::requireGuest(),
                'csrf'  => CsrfMiddleware::verify(),
                'role'  => RoleMiddleware::allow(array_filter(explode(',', $arg))),
                default => throw new \RuntimeException('Middleware tidak dikenal: ' . $key),
            };
        }
    }
}
'@

$F_View = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Helpers;

final class View
{
    public static function render(string $view, array $data = [], string $layout = 'main', int $status = 200): void
    {
        http_response_code($status);
        extract($data, EXTR_SKIP);

        ob_start();
        require base_path('app/Views/' . $view . '.php');
        $content = ob_get_clean();

        require base_path('app/Views/layouts/' . $layout . '.php');
        unset($_SESSION['_old']);
    }

    public static function error(int $code, string $message = ''): void
    {
        $titles = [
            403 => 'Akses ditolak',
            404 => 'Halaman tidak ditemukan',
            405 => 'Metode tidak diizinkan',
            419 => 'Sesi formulir berakhir',
            500 => 'Terjadi kesalahan',
        ];
        self::render('errors/error', [
            'title'   => $titles[$code] ?? 'Kesalahan',
            'code'    => $code,
            'message' => $message,
        ], 'auth', $code);
    }
}
'@

$F_CsrfMw = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Middleware;

final class CsrfMiddleware
{
    public static function verify(): void
    {
        $sent = (string) ($_POST['_token'] ?? '');
        $real = (string) ($_SESSION['_csrf'] ?? '');
        if ($real === '' || !hash_equals($real, $sent)) {
            abort(419, 'Sesi formulir telah berakhir. Muat ulang halaman lalu coba lagi.');
        }
    }
}
'@

$F_AuthMw = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Middleware;

use App\Helpers\Router;
use App\Models\User;
use App\Services\AuthService;

final class AuthMiddleware
{
    public static function requireLogin(): void
    {
        $user = $_SESSION['auth'] ?? null;
        if (!$user) {
            flash('error', 'Silakan login terlebih dahulu.');
            redirect('/login');
        }

        $idleLimit = (int) config('security.session_lifetime', 120) * 60;
        if (time() - (int) ($_SESSION['last_activity'] ?? 0) > $idleLimit) {
            AuthService::logout();
            flash('error', 'Sesi berakhir karena tidak ada aktivitas. Silakan login kembali.');
            redirect('/login');
        }

        if (!User::stillValid((int) $user['id'])) {
            AuthService::logout();
            flash('error', 'Akun Anda sudah tidak aktif.');
            redirect('/login');
        }

        $_SESSION['last_activity'] = time();

        if (!empty($user['must_change'])
            && !in_array(Router::$currentPath, ['/password/change', '/logout'], true)) {
            redirect('/password/change');
        }
    }

    public static function requireGuest(): void
    {
        if (!empty($_SESSION['auth'])) {
            redirect('/dashboard');
        }
    }
}
'@

$F_RoleMw = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Middleware;

use App\Helpers\Router;
use App\Services\AuditService;

final class RoleMiddleware
{
    /** @param string[] $roles */
    public static function allow(array $roles): void
    {
        $role = $_SESSION['auth']['role'] ?? null;
        if ($role === null || !in_array($role, $roles, true)) {
            AuditService::log('access_denied', 'route', null, 'Akses ditolak ke ' . Router::$currentPath);
            abort(403, 'Anda tidak memiliki hak akses ke halaman ini.');
        }
    }
}
'@

$F_UserModel = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Models;

final class User
{
    public static function findByUsername(string $username): ?array
    {
        $st = db()->prepare(
            'SELECT u.*, r.role_code FROM users u JOIN roles r ON r.id = u.role_id WHERE u.username = :u LIMIT 1'
        );
        $st->execute(['u' => $username]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function findById(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT u.*, r.role_code FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function stillValid(int $id): bool
    {
        $st = db()->prepare('SELECT is_active FROM users WHERE id = :id LIMIT 1');
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row && (int) $row['is_active'] === 1;
    }

    public static function touchLogin(int $id): void
    {
        $st = db()->prepare('UPDATE users SET last_login_at = NOW() WHERE id = :id');
        $st->execute(['id' => $id]);
    }

    public static function updatePassword(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h, must_change_password = 0 WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function rehash(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }
}
'@

$F_AuditService = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Services;

final class AuditService
{
    public static function log(
        string $action,
        ?string $entityType = null,
        ?string $entityId = null,
        ?string $description = null,
        ?int $userId = null
    ): void {
        try {
            $uid = $userId ?? ($_SESSION['auth']['id'] ?? null);
            $st = db()->prepare(
                'INSERT INTO audit_logs (user_id, action, entity_type, entity_id, description, ip_address, user_agent)
                 VALUES (:u, :a, :t, :i, :d, :ip, :ua)'
            );
            $st->execute([
                'u'  => $uid,
                'a'  => substr($action, 0, 80),
                't'  => $entityType !== null ? substr($entityType, 0, 60) : null,
                'i'  => $entityId !== null ? substr($entityId, 0, 40) : null,
                'd'  => $description !== null ? substr($description, 0, 255) : null,
                'ip' => client_ip(),
                'ua' => substr((string) ($_SERVER['HTTP_USER_AGENT'] ?? ''), 0, 255),
            ]);
        } catch (\Throwable $e) {
            error_log('[audit] ' . $e->getMessage());
        }
    }
}
'@

$F_AuthService = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Services;

use App\Models\User;

final class AuthService
{
    public const LOGIN_ROLES = ['super_admin', 'admin', 'kepala_sekolah'];

    public static function roleLabel(string $role): string
    {
        return [
            'super_admin'    => 'Super Admin',
            'admin'          => 'Admin / Panitia',
            'kepala_sekolah' => 'Kepala Sekolah',
            'pemilih'        => 'Pemilih',
        ][$role] ?? $role;
    }

    /** Apakah username atau IP ini sedang diblokir sementara karena terlalu banyak gagal login? */
    public static function isLocked(string $username, string $ip): bool
    {
        $max   = max(1, (int) config('security.login_max_attempts', 5));
        $maxIp = max($max, (int) config('security.login_max_attempts_ip', 20));
        $mins  = max(1, (int) config('security.lockout_minutes', 15));

        $sql = "SELECT SUM(identifier = :u) AS by_user, SUM(ip_address = :ip) AS by_ip
                FROM login_attempts
                WHERE attempt_type = 'admin' AND success = 0
                  AND created_at > (NOW() - INTERVAL {$mins} MINUTE)";
        $st = db()->prepare($sql);
        $st->execute(['u' => $username, 'ip' => $ip]);
        $r = $st->fetch();

        return (int) ($r['by_user'] ?? 0) >= $max || (int) ($r['by_ip'] ?? 0) >= $maxIp;
    }

    public static function recordAttempt(string $username, string $ip, bool $success): void
    {
        $st = db()->prepare(
            "INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES (:u, 'admin', :ip, :s)"
        );
        $st->execute(['u' => substr($username, 0, 100), 'ip' => $ip, 's' => $success ? 1 : 0]);
    }

    public static function clearFailures(string $username): void
    {
        $st = db()->prepare("DELETE FROM login_attempts WHERE identifier = :u AND attempt_type = 'admin' AND success = 0");
        $st->execute(['u' => substr($username, 0, 100)]);
    }

    /** Mengembalikan data user jika username/password benar dan akun boleh login; selain itu null. */
    public static function attempt(string $username, string $password): ?array
    {
        $user = User::findByUsername($username);
        // Selalu menjalankan password_verify agar waktu respons tidak membocorkan keberadaan username.
        $hash  = $user['password_hash'] ?? self::dummyHash();
        $valid = password_verify($password, $hash);

        if (!$user || !$valid) {
            return null;
        }
        if ((int) $user['is_active'] !== 1) {
            return null;
        }
        if (!in_array($user['role_code'], self::LOGIN_ROLES, true)) {
            return null;
        }
        return $user;
    }

    public static function login(array $user): void
    {
        session_regenerate_id(true);
        $_SESSION['auth'] = [
            'id'          => (int) $user['id'],
            'name'        => $user['full_name'],
            'username'    => $user['username'],
            'role'        => $user['role_code'],
            'must_change' => (int) $user['must_change_password'] === 1,
        ];
        $_SESSION['last_activity'] = time();
        $_SESSION['_csrf']         = bin2hex(random_bytes(32));

        if (password_needs_rehash($user['password_hash'], PASSWORD_DEFAULT)) {
            User::rehash((int) $user['id'], password_hash($_POST['password'] ?? '', PASSWORD_DEFAULT));
        }
        User::touchLogin((int) $user['id']);
    }

    public static function logout(): void
    {
        $_SESSION = [];
        session_regenerate_id(true);
    }

    private static function dummyHash(): string
    {
        static $h = null;
        return $h ??= password_hash('nesta-dummy-password', PASSWORD_DEFAULT);
    }
}
'@

$F_AuthController = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\User;
use App\Services\AuditService;
use App\Services\AuthService;

final class AuthController
{
    public function home(): void
    {
        redirect(auth_user() ? '/dashboard' : '/login');
    }

    public function showLogin(): void
    {
        View::render('auth/login', ['title' => 'Masuk'], 'auth');
    }

    public function login(): void
    {
        $username = strtolower(trim((string) ($_POST['username'] ?? '')));
        $password = (string) ($_POST['password'] ?? '');
        $ip       = client_ip();

        $_SESSION['_old'] = ['username' => $username];

        if ($username === '' || $password === '' || strlen($username) > 50 || strlen($password) > 200) {
            flash('error', 'Username dan password wajib diisi.');
            redirect('/login');
        }

        if (AuthService::isLocked($username, $ip)) {
            AuditService::log('login_locked', 'user', null, 'Login diblokir sementara: ' . $username);
            flash('error', 'Terlalu banyak percobaan gagal. Coba lagi dalam '
                . (int) config('security.lockout_minutes', 15) . ' menit.');
            redirect('/login');
        }

        $user = AuthService::attempt($username, $password);
        if ($user === null) {
            AuthService::recordAttempt($username, $ip, false);
            AuditService::log('login_failed', 'user', null, 'Gagal login: ' . $username);
            flash('error', 'Username atau password salah.');
            redirect('/login');
        }

        AuthService::clearFailures($username);
        AuthService::login($user);
        unset($_SESSION['_old']);
        AuditService::log('login_success', 'user', (string) $user['id'], 'Login berhasil', (int) $user['id']);

        redirect(!empty($_SESSION['auth']['must_change']) ? '/password/change' : '/dashboard');
    }

    public function logout(): void
    {
        $user = auth_user();
        AuditService::log('logout', 'user', (string) ($user['id'] ?? ''), 'Logout');
        AuthService::logout();
        flash('success', 'Anda telah keluar dengan aman.');
        redirect('/login');
    }

    public function showChangePassword(): void
    {
        View::render('auth/change_password', [
            'title'      => 'Ganti Password',
            'mustChange' => !empty($_SESSION['auth']['must_change']),
            'minLength'  => (int) config('security.password_min_length', 10),
        ], 'main');
    }

    public function changePassword(): void
    {
        $user    = auth_user();
        $row     = User::findById((int) $user['id']);
        $current = (string) ($_POST['current_password'] ?? '');
        $new     = (string) ($_POST['new_password'] ?? '');
        $confirm = (string) ($_POST['confirm_password'] ?? '');
        $min     = (int) config('security.password_min_length', 10);

        $errors = [];
        if (!$row || !password_verify($current, $row['password_hash'])) {
            $errors[] = 'Password saat ini salah.';
        }
        if (mb_strlen($new) < $min) {
            $errors[] = "Password baru minimal {$min} karakter.";
        }
        if (!preg_match('/[A-Za-z]/', $new) || !preg_match('/\d/', $new)) {
            $errors[] = 'Password baru harus mengandung huruf dan angka.';
        }
        if ($new !== $confirm) {
            $errors[] = 'Konfirmasi password tidak sama.';
        }
        if ($new === $current) {
            $errors[] = 'Password baru tidak boleh sama dengan password lama.';
        }
        if (strtolower($new) === strtolower((string) $user['username'])) {
            $errors[] = 'Password tidak boleh sama dengan username.';
        }

        if ($errors) {
            AuditService::log('password_change_failed', 'user', (string) $user['id'], 'Gagal ganti password');
            flash('error', implode("\n", $errors));
            redirect('/password/change');
        }

        User::updatePassword((int) $user['id'], password_hash($new, PASSWORD_DEFAULT));
        $_SESSION['auth']['must_change'] = false;
        session_regenerate_id(true);
        AuditService::log('password_changed', 'user', (string) $user['id'], 'Password berhasil diganti');
        flash('success', 'Password berhasil diganti.');
        redirect('/dashboard');
    }
}
'@

$F_DashController = @'
<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;

final class DashboardController
{
    public function index(): void
    {
        View::render('dashboard/index', [
            'title' => 'Dashboard',
            'user'  => auth_user(),
        ], 'main');
    }
}
'@

$V_LayoutAuth = @'
<?php // NESTA-FASE02 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'NESTA E-VOTING') ?> - NESTA E-VOTING</title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
</head>
<body class="auth-body">
<div class="bg-orb orb-1"></div>
<div class="bg-orb orb-2"></div>
<div class="bg-orb orb-3"></div>
<main class="auth-wrap">
<?= $content ?>
</main>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/app.js')) ?>"></script>
</body>
</html>
'@

$V_LayoutMain = @'
<?php // NESTA-FASE02
$authUser = auth_user();
$flashError   = flash('error');
$flashSuccess = flash('success');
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
        <li class="nav-item"><a class="nav-link" href="<?= e(url('/dashboard')) ?>">Dashboard</a></li>
        <li class="nav-item"><a class="nav-link" href="<?= e(url('/password/change')) ?>">Ganti Password</a></li>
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
</body>
</html>
'@

$V_Login = @'
<?php // NESTA-FASE02
$flashError   = flash('error');
$flashSuccess = flash('success');
?>
<section class="login-card glass">
  <div class="brand text-center mb-4">
    <div class="brand-mark">N</div>
    <h1 class="brand-title">NESTA E-VOTING</h1>
    <p class="brand-sub">Panel Administrator</p>
  </div>

  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert"><?= e($flashError) ?></div>
  <?php endif; ?>
  <?php if ($flashSuccess): ?>
    <div class="alert alert-success" role="alert"><?= e($flashSuccess) ?></div>
  <?php endif; ?>

  <form method="post" action="<?= e(url('/login')) ?>" novalidate>
    <?= csrf_field() ?>
    <div class="mb-3">
      <label for="username" class="form-label">Username</label>
      <input type="text" class="form-control form-control-lg" id="username" name="username"
             value="<?= e(old('username')) ?>" maxlength="50" autofocus required autocomplete="username">
    </div>
    <div class="mb-4">
      <label for="password" class="form-label">Password</label>
      <div class="input-group input-group-lg">
        <input type="password" class="form-control" id="password" name="password"
               maxlength="200" required autocomplete="current-password">
        <button class="btn btn-outline-light" type="button" data-toggle-password="#password">Lihat</button>
      </div>
    </div>
    <button type="submit" class="btn btn-nesta btn-lg w-100" data-loading-text="Memeriksa...">Masuk</button>
  </form>

  <p class="foot-note mt-4 mb-0 text-center">Pemilih tidak login di sini. Gunakan QR Code dari panitia.</p>
</section>
'@

$V_ChangePw = @'
<?php // NESTA-FASE02 ?>
<div class="row justify-content-center">
  <div class="col-lg-6">
    <div class="glass p-4">
      <h2 class="h4 mb-1">Ganti Password</h2>
      <?php if (!empty($mustChange)): ?>
        <div class="alert alert-warning mt-3" role="alert">
          Demi keamanan, Anda wajib mengganti password awal sebelum melanjutkan.
        </div>
      <?php else: ?>
        <p class="text-secondary">Gunakan password yang kuat dan belum pernah dipakai di tempat lain.</p>
      <?php endif; ?>

      <form method="post" action="<?= e(url('/password/change')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="current_password" class="form-label">Password saat ini</label>
          <input type="password" class="form-control" id="current_password" name="current_password" required autocomplete="current-password">
        </div>
        <div class="mb-2">
          <label for="new_password" class="form-label">Password baru</label>
          <div class="input-group">
            <input type="password" class="form-control" id="new_password" name="new_password" required autocomplete="new-password" data-strength-target="#strength-bar">
            <button class="btn btn-outline-light" type="button" data-toggle-password="#new_password">Lihat</button>
          </div>
          <div class="strength mt-2"><span id="strength-bar"></span></div>
          <div class="form-text">Minimal <?= (int) $minLength ?> karakter, kombinasi huruf dan angka.</div>
        </div>
        <div class="mb-4">
          <label for="confirm_password" class="form-label">Ulangi password baru</label>
          <input type="password" class="form-control" id="confirm_password" name="confirm_password" required autocomplete="new-password">
        </div>
        <button type="submit" class="btn btn-nesta w-100" data-loading-text="Menyimpan...">Simpan Password</button>
      </form>
    </div>
  </div>
</div>
'@

$V_Dashboard = @'
<?php // NESTA-FASE02
$role = $user['role'];
$cards = [
    'super_admin' => [
        ['Administrator', 'Kelola akun admin dan kepala sekolah', 'Fase 03'],
        ['Audit', 'Riwayat aktivitas sistem', 'Fase 03'],
        ['Backup', 'Cadangan database', 'Fase 08'],
    ],
    'admin' => [
        ['Pemilihan', 'Buat dan atur pemilihan', 'Fase 04'],
        ['Calon', 'Data calon perorangan / pasangan', 'Fase 04'],
        ['Pemilih dan QR', 'Data pemilih dan cetak QR Code', 'Fase 05'],
        ['Monitoring', 'Pantau partisipasi pemilih', 'Fase 06'],
    ],
    'kepala_sekolah' => [
        ['Pembukaan Hasil', 'Otorisasi dengan PIN, animasi scan tangan', 'Fase 07'],
    ],
];
?>
<div class="mb-4">
  <h2 class="h3 mb-1">Selamat datang, <?= e($user['name']) ?></h2>
  <p class="text-secondary mb-0">
    Anda masuk sebagai <strong><?= e(\App\Services\AuthService::roleLabel($role)) ?></strong>.
    Login dan hak akses (Fase 02) sudah aktif. Menu di bawah akan tersedia di fase berikutnya.
  </p>
</div>

<div class="row g-3">
  <?php foreach (($cards[$role] ?? []) as $c): ?>
    <div class="col-md-6 col-lg-4">
      <div class="glass menu-card card-rise h-100">
        <div class="d-flex justify-content-between align-items-start mb-2">
          <h3 class="h5 mb-0"><?= e($c[0]) ?></h3>
          <span class="badge badge-soon">Segera hadir</span>
        </div>
        <p class="text-secondary small mb-2"><?= e($c[1]) ?></p>
        <span class="small text-info"><?= e($c[2]) ?></span>
      </div>
    </div>
  <?php endforeach; ?>
</div>
'@

$V_Error = @'
<?php // NESTA-FASE02 ?>
<section class="login-card glass text-center">
  <div class="error-code"><?= (int) $code ?></div>
  <h1 class="h4 mb-2"><?= e($title) ?></h1>
  <p class="text-secondary"><?= e($message !== '' ? $message : 'Terjadi kesalahan.') ?></p>
  <a class="btn btn-nesta mt-2" href="<?= e(url('/')) ?>">Kembali ke beranda</a>
</section>
'@

$A_Css = @'
/* NESTA-FASE02 */
:root {
  --nesta-bg1: #0b1020;
  --nesta-bg2: #14213d;
  --nesta-accent: #38bdf8;
  --nesta-accent2: #a78bfa;
}
body {
  min-height: 100vh;
  background: linear-gradient(160deg, var(--nesta-bg1), var(--nesta-bg2)) fixed;
  font-family: system-ui, -apple-system, 'Segoe UI', sans-serif;
}
.auth-body { display: flex; align-items: center; justify-content: center; padding: 24px 14px; position: relative; overflow: hidden; }
.auth-wrap { position: relative; z-index: 1; width: 100%; max-width: 440px; }

.bg-orb { position: fixed; border-radius: 50%; filter: blur(70px); opacity: .45; animation: float 14s ease-in-out infinite; pointer-events: none; }
.orb-1 { width: 340px; height: 340px; background: #2563eb; top: -80px; left: -80px; }
.orb-2 { width: 300px; height: 300px; background: #7c3aed; bottom: -90px; right: -60px; animation-delay: -5s; }
.orb-3 { width: 220px; height: 220px; background: #06b6d4; top: 55%; left: 55%; animation-delay: -9s; }
@keyframes float {
  0%, 100% { transform: translate(0, 0) scale(1); }
  50% { transform: translate(30px, -40px) scale(1.12); }
}

.glass {
  background: rgba(255, 255, 255, .07);
  border: 1px solid rgba(255, 255, 255, .14);
  backdrop-filter: blur(14px);
  -webkit-backdrop-filter: blur(14px);
  border-radius: 22px;
  box-shadow: 0 20px 60px rgba(0, 0, 0, .45);
}
.login-card { padding: 34px 30px; animation: rise .7s ease-out both; }
@keyframes rise { from { opacity: 0; transform: translateY(22px); } to { opacity: 1; transform: none; } }

.brand-mark {
  width: 64px; height: 64px; margin: 0 auto 14px; border-radius: 18px;
  display: grid; place-items: center; font-size: 1.9rem; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, var(--nesta-accent), var(--nesta-accent2));
  box-shadow: 0 0 0 0 rgba(56, 189, 248, .5);
  animation: pulse 2.6s ease-out infinite;
}
@keyframes pulse {
  0% { box-shadow: 0 0 0 0 rgba(56, 189, 248, .5); }
  70% { box-shadow: 0 0 0 18px rgba(56, 189, 248, 0); }
  100% { box-shadow: 0 0 0 0 rgba(56, 189, 248, 0); }
}
.brand-title {
  font-size: 1.6rem; font-weight: 800; letter-spacing: .05em; margin: 0;
  background: linear-gradient(90deg, #38bdf8, #a78bfa, #38bdf8); background-size: 200% auto;
  -webkit-background-clip: text; background-clip: text; color: transparent;
  animation: shine 4s linear infinite;
}
@keyframes shine { to { background-position: 200% center; } }
.brand-sub { color: #9aa7c7; margin: 4px 0 0; }

.form-control { background: rgba(255, 255, 255, .06); border-color: rgba(255, 255, 255, .16); }
.form-control:focus { background: rgba(255, 255, 255, .09); border-color: var(--nesta-accent); box-shadow: 0 0 0 .2rem rgba(56, 189, 248, .2); }

.btn-nesta {
  color: #fff; border: 0; font-weight: 600;
  background: linear-gradient(135deg, #2563eb, #7c3aed); background-size: 140% 140%;
  transition: transform .15s ease, box-shadow .2s ease, background-position .4s ease;
}
.btn-nesta:hover { color: #fff; transform: translateY(-1px); background-position: 100% 0; box-shadow: 0 10px 24px rgba(79, 70, 229, .45); }
.btn-nesta:active { transform: translateY(0); }
.btn-nesta:disabled { opacity: .7; }

.alert-shake { animation: shake .45s ease; }
@keyframes shake {
  0%, 100% { transform: translateX(0); }
  20%, 60% { transform: translateX(-7px); }
  40%, 80% { transform: translateX(7px); }
}
.foot-note { color: #7f8bab; font-size: .85rem; }

.navbar-nesta { background: rgba(255, 255, 255, .05); border-bottom: 1px solid rgba(255, 255, 255, .1); backdrop-filter: blur(10px); }
.brand-dot {
  width: 30px; height: 30px; border-radius: 9px; display: inline-grid; place-items: center; color: #fff; font-weight: 800;
  background: linear-gradient(135deg, var(--nesta-accent), var(--nesta-accent2));
}
.badge-role { background: rgba(56, 189, 248, .18); color: #7dd3fc; border: 1px solid rgba(56, 189, 248, .4); }
.badge-soon { background: rgba(167, 139, 250, .18); color: #c4b5fd; border: 1px solid rgba(167, 139, 250, .4); font-weight: 500; }

.page-in { animation: rise .5s ease-out both; }
.menu-card { padding: 20px; transition: transform .2s ease, border-color .2s ease; }
.menu-card:hover { transform: translateY(-4px); border-color: rgba(56, 189, 248, .5); }
.card-rise { opacity: 0; animation: rise .55s ease-out forwards; }
.col-md-6:nth-child(1) .card-rise { animation-delay: .10s; }
.col-md-6:nth-child(2) .card-rise { animation-delay: .20s; }
.col-md-6:nth-child(3) .card-rise { animation-delay: .30s; }
.col-md-6:nth-child(4) .card-rise { animation-delay: .40s; }

.strength { height: 6px; background: rgba(255, 255, 255, .1); border-radius: 99px; overflow: hidden; }
.strength > span { display: block; height: 100%; width: 0; border-radius: 99px; transition: width .3s ease, background-color .3s ease; }

.error-code {
  font-size: 4.5rem; font-weight: 800; line-height: 1;
  background: linear-gradient(135deg, #f87171, #a78bfa); -webkit-background-clip: text; background-clip: text; color: transparent;
}

@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation: none !important; transition: none !important; }
  .card-rise { opacity: 1; }
}
'@

$A_Js = @'
// NESTA-FASE02
document.addEventListener('DOMContentLoaded', function () {
  // Tombol Lihat / Sembunyi password
  document.querySelectorAll('[data-toggle-password]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var input = document.querySelector(btn.getAttribute('data-toggle-password'));
      if (!input) { return; }
      var show = input.type === 'password';
      input.type = show ? 'text' : 'password';
      btn.textContent = show ? 'Sembunyi' : 'Lihat';
    });
  });

  // Cegah klik ganda saat form dikirim
  document.querySelectorAll('form').forEach(function (form) {
    form.addEventListener('submit', function () {
      var b = form.querySelector('button[type="submit"][data-loading-text]');
      if (b) {
        setTimeout(function () {
          b.disabled = true;
          b.textContent = b.getAttribute('data-loading-text');
        }, 0);
      }
    });
  });

  // Indikator kekuatan password
  var pw = document.querySelector('[data-strength-target]');
  if (pw) {
    var bar = document.querySelector(pw.getAttribute('data-strength-target'));
    pw.addEventListener('input', function () {
      var v = pw.value, score = 0;
      if (v.length >= 10) { score++; }
      if (v.length >= 14) { score++; }
      if (/[a-z]/.test(v) && /[A-Z]/.test(v)) { score++; }
      if (/\d/.test(v)) { score++; }
      if (/[^A-Za-z0-9]/.test(v)) { score++; }
      var colors = ['#ef4444', '#f97316', '#eab308', '#22c55e', '#10b981'];
      if (bar) {
        bar.style.width = (v.length === 0 ? 0 : Math.max(1, score) * 20) + '%';
        bar.style.backgroundColor = colors[Math.max(0, Math.min(score, 5) - 1)] || colors[0];
      }
    });
  }
});
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Show-Banner
    Write-Typing ('  Lokasi project : ' + $ProjectRoot) 'Gray' 6
    $pct = 0

    # -------------------------------------------------------------
    Show-Step 1 'Memeriksa project dan prasyarat'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa hasil instalasi Fase 01...' 900

    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan. Jalankan dulu setup-nesta-evoting.ps1.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('bootstrap\helpers.php','bootstrap\database.php','config\security.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan'); throw ('File penting hilang: ' + $need) }
    }
    if (Test-Path (Join-Path $ProjectRoot 'vendor\autoload.php')) { Say-Ok 'Library Composer (vendor) ada' }
    else { Say-Warn 'Folder vendor belum ada. Login tetap bisa jalan, tapi jalankan composer install sebelum Fase 05.' }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    if ($mysql) { Say-Info ('MySQL : ' + $mysql) } else { Say-Warn 'MySQL client tidak ditemukan; pemeriksaan database dilewati.' }

    if ($mysql) {
        $my = @('-u', $DbUser)
        if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
        $q = Invoke-Native $mysql ($my + @('-N','-B','-e',
            "SELECT (SELECT COUNT(*) FROM nesta_evoting.login_attempts) + (SELECT COUNT(*) FROM nesta_evoting.audit_logs) + (SELECT COUNT(*) FROM nesta_evoting.users WHERE username='superadmin');"))
        if ($q.Code -eq 0) { Say-Ok 'Tabel users, audit_logs, login_attempts bisa diakses' }
        else { Say-Warn 'Database belum bisa diakses. Pastikan MySQL menyala (Start All) dan jalankan ulang jika perlu.' }
    }
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Menyiapkan folder dan halaman status'
    # -------------------------------------------------------------
    foreach ($d in @('app/Views/layouts','app/Views/auth','app/Views/dashboard','app/Views/errors','app/Helpers','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
    }

    # Halaman status Fase 01 dipindah ke public/status.php agar index.php bisa jadi front controller
    $idx    = Join-Path $ProjectRoot 'public\index.php'
    $status = Join-Path $ProjectRoot 'public\status.php'
    $idxIsStatus = $false
    if (Test-Path $idx) {
        $c = [System.IO.File]::ReadAllText($idx)
        if ($c -match 'Status instalasi lingkungan pengembangan') {
            $idxIsStatus = $true
            if (-not (Test-Path $status)) { Copy-Item $idx $status -Force; Say-Ok 'Halaman status dipindah ke public/status.php' }
            else { Say-Info 'public/status.php sudah ada.' }
        }
    }
    Move-Bar $pct 25 'Persiapan selesai'; $pct = 25

    # -------------------------------------------------------------
    Show-Step 3 'Menulis file Fase 02'
    # -------------------------------------------------------------
    if ($idxIsStatus) { Write-ProjectFile 'public/index.php' $F_PublicIndex -AllowOverwrite }
    else              { Write-ProjectFile 'public/index.php' $F_PublicIndex }

    Write-ProjectFile 'bootstrap/web.php'                         $F_BootWeb
    Write-ProjectFile 'routes/web.php'                             $F_Routes

    Write-ProjectFile 'app/Helpers/Router.php'                     $F_Router
    Write-ProjectFile 'app/Helpers/View.php'                       $F_View

    Write-ProjectFile 'app/Middleware/CsrfMiddleware.php'          $F_CsrfMw
    Write-ProjectFile 'app/Middleware/AuthMiddleware.php'          $F_AuthMw
    Write-ProjectFile 'app/Middleware/RoleMiddleware.php'          $F_RoleMw

    Write-ProjectFile 'app/Models/User.php'                        $F_UserModel
    Write-ProjectFile 'app/Services/AuditService.php'              $F_AuditService
    Write-ProjectFile 'app/Services/AuthService.php'               $F_AuthService

    Write-ProjectFile 'app/Controllers/AuthController.php'         $F_AuthController
    Write-ProjectFile 'app/Controllers/DashboardController.php'    $F_DashController

    Write-ProjectFile 'app/Views/layouts/auth.php'                 $V_LayoutAuth
    Write-ProjectFile 'app/Views/layouts/main.php'                 $V_LayoutMain
    Write-ProjectFile 'app/Views/auth/login.php'                   $V_Login
    Write-ProjectFile 'app/Views/auth/change_password.php'         $V_ChangePw
    Write-ProjectFile 'app/Views/dashboard/index.php'              $V_Dashboard
    Write-ProjectFile 'app/Views/errors/error.php'                 $V_Error

    Write-ProjectFile 'public/assets/css/app.css'                  $A_Css
    Write-ProjectFile 'public/assets/js/app.js'                    $A_Js

    Say-Ok ('Baru: {0}, diperbarui: {1}, dilewati: {2}' -f $script:Counts.New, $script:Counts.Updated, $script:Counts.Skipped)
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
        try {
            $resp = Invoke-WebRequest -Uri ($u + '/login') -UseBasicParsing -TimeoutSec 8
            if ($resp.StatusCode -eq 200 -and $resp.Content -match 'NESTA E-VOTING') { $baseUrl = $u; break }
        } catch { }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        try {
            [void](Invoke-WebRequest -Uri ($baseUrl + '/dashboard') -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 8 -ErrorAction Stop)
            Say-Warn 'Dashboard bisa dibuka tanpa login. Ini tidak seharusnya terjadi!'
        } catch {
            $code = 0
            try { $code = [int]$_.Exception.Response.StatusCode } catch {}
            if ($code -eq 302 -or $code -eq 301 -or $_.Exception.Message -match 'redirection') { Say-Ok 'Dashboard terlindungi (diarahkan ke halaman login)' }
            else { Say-Warn ('Hasil uji dashboard tidak jelas (kode ' + $code + ').') }
        }
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login secara manual.'
        $baseUrl = $candidates[0]
    }
    Move-Bar $pct 90 'Uji cepat selesai'; $pct = 90

    # -------------------------------------------------------------
    Show-Step 6 'Ringkasan'
    # -------------------------------------------------------------
    Show-Spin 'Menyusun ringkasan...' 500
    Move-Bar $pct 100 'Fase 02 selesai'; $pct = 100
    Write-Host ''
    Show-Box @(
        'FASE 02 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        ('Halaman status: ' + $baseUrl + '/status.php'),
        '',
        'Username : superadmin',
        'Password : yang tampil di kotak kuning saat Fase 01',
        '',
        'Saat login pertama, Anda WAJIB mengganti password.'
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
    Write-Typing '  Berikutnya: Fase 03 - Dashboard Administrator.' 'Cyan' 14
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
