<#
.SYNOPSIS
    NESTA E-VOTING - Fase 30: Dashboard Panitia = Monitoring Pemilihan Berlangsung, 1 Akun 1 Perangkat, Reset Login

.DESCRIPTION
    1. Dashboard Panitia (Admin) diubah menjadi "Monitoring Pemilihan Berlangsung": hanya pemilihan yang
       statusnya Berlangsung tampil, lengkap dengan progres dan tombol Monitoring, Pemilih dan QR,
       Belum Memilih, Hasil, Laporan, Ubah, Tutup Pemilihan.
    2. Untuk Panitia dihapus: menu Pemilihan, menu Pemilih (data pemilih), menu Ganti Password,
       tombol "+ Buat Pemilihan", tombol "Kartu Login", dan kotak "Buat dan cetak QR Code".
    3. Di halaman Pemilih dan QR, Belum Memilih, Hasil, Laporan, Ubah, dan halaman Tutup Pemilihan
       (halaman pemilihan) Panitia mendapat tombol "Ke Pemilihan Aktif / Berlangsung".
    4. 1 akun = 1 perangkat (Panitia dan Kepala Sekolah): akun yang sedang login tidak bisa login lagi
       di perangkat lain.  Super Admin sengaja dikecualikan agar tidak bisa terkunci sendiri.
    5. Menu baru khusus Super Admin: "Reset Login" (lepas login Panitia dan Kepala Sekolah yang tertahan).

    PERUBAHAN DATABASE: hanya menambah 2 kolom di tabel users (session_token, session_seen_at).
    File lama yang diganti dicadangkan dulu ke storage\cache\backup-fase30-...
    Aman dijalankan berulang kali.
    Syarat: Fase 02 sampai 29 sudah dijalankan, Laragon (Apache + MySQL) menyala.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase30-monitoring-panitia.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
#>

param(
    [string]$BasePath    = 'C:\laragon\www',
    [string]$ProjectName = 'nesta-evoting',
    [string]$DbUser      = 'root',
    [string]$DbPass      = '',
    [string]$PhpPath     = '',
    [string]$MysqlPath   = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 30' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 7
$MARK_RE     = 'NESTA-FASE(0[2-9]|[12][0-9]|30)'
$script:Written   = New-Object System.Collections.ArrayList
$script:Changes   = New-Object System.Collections.ArrayList
$script:Warnings  = New-Object System.Collections.ArrayList
$script:BackupDir = $null
$script:mysql     = $null
$script:my        = @()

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
function Mysql-Scalar { param([string]$Sql)
    $r = Invoke-Native $script:mysql ($script:my + @('-N','-B','-e',$Sql))
    if ($r.Code -ne 0) { throw ('MySQL: ' + $r.Output) }
    return $r.Output.Trim()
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase30-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        if ($ms.Count -ne 1) { Say-Warn "$Rel : bagian yang diganti ditemukan $($ms.Count) kali (harus 1). Dilewati, kirim pesan ini ke saya."; return }
        $text = $text.Substring(0, $ms[0].Index) + $newN + $text.Substring($ms[0].Index + $ms[0].Length)
    } else {
        $idx = $text.IndexOf($oldN)
        if ($idx -lt 0 -or $text.IndexOf($oldN, $idx + 1) -ge 0) { Say-Warn "$Rel : bagian yang diganti tidak ditemukan tepat 1 kali. Dilewati, kirim pesan ini ke saya."; return }
        $text = $text.Substring(0, $idx) + $newN + $text.Substring($idx + $oldN.Length)
    }
    Backup-ProjectFile $full $Rel
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [~] $Rel (DITAMBAL)" -ForegroundColor Yellow
    [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DITAMBAL'; Rel = $Rel; Note = $Note })
    [void]$script:Written.Add($full)
}

# =====================================================================
#  ISI FILE - LOGIN 1 PERANGKAT
# =====================================================================

$F_SessionGuard = @'
<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Services;

/**
 * Aturan "1 akun = 1 perangkat" untuk akun Panitia (admin) dan Kepala Sekolah.
 * Penanda perangkat disimpan di users.session_token. Super Admin sengaja dikecualikan
 * supaya tidak bisa terkunci sendiri (tidak ada yang bisa mereset Super Admin).
 */
final class SessionGuard
{
    /** Peran yang dibatasi satu perangkat, sekaligus peran yang boleh direset oleh Super Admin. */
    public const ROLES = ['admin', 'kepala_sekolah'];

    /** Apakah kolom session_token sudah ada di database? Bila belum, aturan ini tidak dijalankan (tidak ada yang terkunci). */
    public static function enabled(): bool
    {
        static $ok = null;
        if ($ok === null) {
            try {
                $ok = (bool) db()->query("SHOW COLUMNS FROM users LIKE 'session_token'")->fetch();
            } catch (\Throwable $e) {
                $ok = false;
            }
        }
        return $ok;
    }

    public static function appliesTo(string $role): bool
    {
        return in_array($role, self::ROLES, true) && self::enabled();
    }

    /** Lama tidak aktif (detik) sebelum sebuah login dianggap sudah mati. Sama dengan batas sesi di AuthMiddleware. */
    public static function idleSeconds(): int
    {
        return max(60, (int) config('security.session_lifetime', 120) * 60);
    }

    /** Mengklaim akun untuk satu perangkat. False bila akun masih dipakai perangkat lain. Atomik (satu perintah SQL). */
    public static function claim(int $userId, string $token): bool
    {
        $sec = self::idleSeconds();
        $st  = db()->prepare(
            "UPDATE users SET session_token = :t, session_seen_at = NOW()
             WHERE id = :id
               AND (session_token IS NULL OR session_seen_at IS NULL
                    OR session_seen_at < (NOW() - INTERVAL {$sec} SECOND))"
        );
        $st->execute(['t' => $token, 'id' => $userId]);
        return $st->rowCount() === 1;
    }

    /** Apakah perangkat ini masih pemegang sah akun? */
    public static function matches(int $userId, string $token): bool
    {
        $st = db()->prepare('SELECT session_token FROM users WHERE id = :id LIMIT 1');
        $st->execute(['id' => $userId]);
        $cur = $st->fetchColumn();
        return is_string($cur) && $cur !== '' && hash_equals($cur, $token);
    }

    /** Menandai perangkat ini masih aktif. */
    public static function touch(int $userId, string $token): void
    {
        $st = db()->prepare('UPDATE users SET session_seen_at = NOW() WHERE id = :id AND session_token = :t');
        $st->execute(['id' => $userId, 't' => $token]);
    }

    /** Melepas akun saat logout. Hanya jika penandanya masih milik perangkat ini. */
    public static function release(int $userId, string $token): void
    {
        $st = db()->prepare('UPDATE users SET session_token = NULL, session_seen_at = NULL WHERE id = :id AND session_token = :t');
        $st->execute(['id' => $userId, 't' => $token]);
    }

    private static function roleList(): string
    {
        return "'" . implode("','", self::ROLES) . "'";
    }

    /** Daftar akun Panitia dan Kepala Sekolah beserta status login mereka (untuk halaman Reset Login). */
    public static function rows(): array
    {
        $roles = self::roleList();
        if (!self::enabled()) {
            $sql = "SELECT u.id, u.full_name, u.username, u.is_active, u.last_login_at,
                           NULL AS session_seen_at, 0 AS has_token, 0 AS busy, r.role_code
                    FROM users u JOIN roles r ON r.id = u.role_id
                    WHERE r.role_code IN ({$roles}) ORDER BY r.id, u.full_name";
            return db()->query($sql)->fetchAll();
        }
        $sec = self::idleSeconds();
        $sql = "SELECT u.id, u.full_name, u.username, u.is_active, u.last_login_at, u.session_seen_at,
                       (u.session_token IS NOT NULL) AS has_token,
                       (u.session_token IS NOT NULL AND u.session_seen_at >= (NOW() - INTERVAL {$sec} SECOND)) AS busy,
                       r.role_code
                FROM users u JOIN roles r ON r.id = u.role_id
                WHERE r.role_code IN ({$roles}) ORDER BY r.id, u.full_name";
        return db()->query($sql)->fetchAll();
    }

    /** Reset login satu akun (hanya Panitia / Kepala Sekolah). Perangkat yang sedang login ikut keluar saat klik berikutnya. */
    public static function clear(int $userId): int
    {
        $roles = self::roleList();
        $st = db()->prepare(
            "UPDATE users u JOIN roles r ON r.id = u.role_id
             SET u.session_token = NULL, u.session_seen_at = NULL
             WHERE u.id = :id AND r.role_code IN ({$roles})"
        );
        $st->execute(['id' => $userId]);
        return $st->rowCount();
    }

    /** Reset login semua akun Panitia dan Kepala Sekolah. */
    public static function clearAll(): int
    {
        $roles = self::roleList();
        $st = db()->query(
            "UPDATE users u JOIN roles r ON r.id = u.role_id
             SET u.session_token = NULL, u.session_seen_at = NULL
             WHERE r.role_code IN ({$roles}) AND u.session_token IS NOT NULL"
        );
        return $st->rowCount();
    }
}
'@

$F_AuthService = @'
<?php
// NESTA-FASE30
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

    /** $deviceToken: penanda perangkat untuk aturan 1 akun 1 perangkat (null untuk Super Admin). */
    public static function login(array $user, ?string $deviceToken = null): void
    {
        session_regenerate_id(true);
        $_SESSION['auth'] = [
            'id'          => (int) $user['id'],
            'name'        => $user['full_name'],
            'username'    => $user['username'],
            'role'        => $user['role_code'],
            'must_change' => (int) $user['must_change_password'] === 1,
            'dev'         => $deviceToken ?? '',
        ];
        $_SESSION['last_activity'] = time();
        $_SESSION['dev_touch']     = time();
        $_SESSION['_csrf']         = bin2hex(random_bytes(32));

        if (password_needs_rehash($user['password_hash'], PASSWORD_DEFAULT)) {
            User::rehash((int) $user['id'], password_hash($_POST['password'] ?? '', PASSWORD_DEFAULT));
        }
        User::touchLogin((int) $user['id']);
    }

    public static function logout(): void
    {
        // Lepas penanda perangkat (jika ada) agar akun bisa dipakai login lagi.
        $a = $_SESSION['auth'] ?? null;
        if (is_array($a) && !empty($a['dev'])) {
            try {
                SessionGuard::release((int) $a['id'], (string) $a['dev']);
            } catch (\Throwable $e) {
                error_log('[session] ' . $e->getMessage());
            }
        }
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

$F_AuthMiddleware = @'
<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Middleware;

use App\Helpers\Router;
use App\Models\User;
use App\Services\AuthService;
use App\Services\SessionGuard;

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

        // Fase 30: 1 akun = 1 perangkat. Jika penanda perangkat di database sudah berganti
        // (login di perangkat lain, atau direset Super Admin), perangkat ini dikeluarkan.
        $dev = (string) ($user['dev'] ?? '');
        if ($dev !== '' && SessionGuard::enabled()) {
            if (!SessionGuard::matches((int) $user['id'], $dev)) {
                AuthService::logout();
                flash('error', 'Login Anda diakhiri karena akun ini dipakai di perangkat lain atau direset oleh Super Admin. Silakan login kembali.');
                redirect('/login');
            }
            if (time() - (int) ($_SESSION['dev_touch'] ?? 0) >= 60) {
                SessionGuard::touch((int) $user['id'], $dev);
                $_SESSION['dev_touch'] = time();
            }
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

$F_AuthController = @'
<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\User;
use App\Services\AuditService;
use App\Services\AuthService;
use App\Services\SessionGuard;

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

        // Fase 30: 1 akun = 1 perangkat (Panitia dan Kepala Sekolah).
        // Pemeriksaan ini dilakukan SETELAH password benar, jadi orang asing tidak bisa menebak status akun.
        $deviceToken = null;
        if (SessionGuard::appliesTo((string) $user['role_code'])) {
            $deviceToken = bin2hex(random_bytes(32));
            if (!SessionGuard::claim((int) $user['id'], $deviceToken)) {
                AuditService::log('login_busy', 'user', (string) $user['id'],
                    'Login ditolak, akun sedang dipakai di perangkat lain: ' . $username, (int) $user['id']);
                flash('error', 'Akun ini sedang login di perangkat lain, jadi belum bisa dipakai di sini. '
                    . 'Keluar (logout) dulu dari perangkat itu, atau minta Super Admin menekan Reset Login.');
                redirect('/login');
            }
        }

        AuthService::login($user, $deviceToken);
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

$F_LoginResetController = @'
<?php
// NESTA-FASE30
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Services\AuditService;
use App\Services\SessionGuard;

/** Reset login Panitia dan Kepala Sekolah. Hanya Super Admin (diatur di routes/web.php). */
final class LoginResetController
{
    public function index(): void
    {
        View::render('loginreset/index', [
            'title'   => 'Reset Login',
            'rows'    => SessionGuard::rows(),
            'idle'    => SessionGuard::idleSeconds(),
            'enabled' => SessionGuard::enabled(),
        ], 'main');
    }

    public function reset(string $id): void
    {
        if (!SessionGuard::enabled()) {
            flash('error', 'Aturan 1 akun 1 perangkat belum aktif (kolom database belum ada). Jalankan ulang skrip Fase 30.');
            redirect('/login-reset');
        }
        $acc = ctype_digit($id) ? Account::find((int) $id) : null;
        if (!$acc || !in_array($acc['role_code'], SessionGuard::ROLES, true)) {
            flash('error', 'Akun tidak ditemukan atau bukan akun Panitia / Kepala Sekolah.');
            redirect('/login-reset');
        }

        SessionGuard::clear((int) $acc['id']);
        AuditService::log('login_reset', 'user', (string) $acc['id'], 'Reset login: ' . $acc['username']);
        flash('success', 'Login ' . $acc['full_name'] . ' sudah direset. Akun ini bisa login lagi.');
        redirect('/login-reset');
    }

    public function resetAll(): void
    {
        if (!SessionGuard::enabled()) {
            flash('error', 'Aturan 1 akun 1 perangkat belum aktif (kolom database belum ada). Jalankan ulang skrip Fase 30.');
            redirect('/login-reset');
        }
        $n = SessionGuard::clearAll();
        AuditService::log('login_reset_all', 'user', null, 'Reset login semua akun Panitia dan Kepala Sekolah (' . $n . ' akun)');
        flash('success', $n > 0
            ? 'Login ' . $n . ' akun sudah direset. Akun-akun itu bisa login lagi.'
            : 'Tidak ada akun yang sedang tertahan login.');
        redirect('/login-reset');
    }
}
'@

$V_LoginResetIndex = @'
<?php // NESTA-FASE30
$idleMin = (int) round($idle / 60);
$stale   = static fn(array $r): bool => (int) $r['has_token'] === 1 && (int) $r['busy'] === 0;
$anyHeld = false;
foreach ($rows as $r) { if ((int) $r['has_token'] === 1) { $anyHeld = true; break; } }
?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Reset Login</h2>
    <p class="text-secondary mb-0">
      Satu akun Panitia atau Kepala Sekolah hanya bisa dipakai di satu perangkat. Jika seseorang lupa logout atau
      perangkatnya mati, tekan <strong>Reset Login</strong> agar akunnya bisa dipakai lagi. Perangkat lama otomatis keluar.
    </p>
  </div>
  <?php if ($enabled && $anyHeld): ?>
    <form method="post" action="<?= e(url('/login-reset-all')) ?>" class="m-0"
          data-confirm="Reset login SEMUA akun Panitia dan Kepala Sekolah? Semua perangkat yang sedang login akan keluar.">
      <?= csrf_field() ?>
      <button type="submit" class="btn btn-outline-warning">Reset semua</button>
    </form>
  <?php endif; ?>
</div>

<?php if (!$enabled): ?>
  <div class="alert alert-warning" role="alert">
    Aturan 1 akun 1 perangkat belum aktif karena kolom database belum ada.
    Jalankan ulang <code>setup-fase30-monitoring-panitia.ps1</code>.
  </div>
<?php endif; ?>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr><th>Nama</th><th>Username</th><th>Peran</th><th>Status login</th><th>Terakhir aktif</th><th></th></tr>
      </thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="6" class="text-center text-secondary py-4">Belum ada akun Panitia atau Kepala Sekolah.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td><?= e($r['full_name']) ?><?= (int) $r['is_active'] === 1 ? '' : ' <span class="badge text-bg-secondary">Nonaktif</span>' ?></td>
          <td><code><?= e($r['username']) ?></code></td>
          <td><?= e(\App\Services\AuthService::roleLabel($r['role_code'])) ?></td>
          <td>
            <?php if ((int) $r['busy'] === 1): ?>
              <span class="badge text-bg-warning">Sedang login</span>
            <?php elseif ($stale($r)): ?>
              <span class="badge text-bg-secondary">Sesi lama</span>
              <span class="small text-secondary">sudah lewat <?= $idleMin ?> menit, bisa login lagi</span>
            <?php else: ?>
              <span class="badge text-bg-success">Tidak login</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap small text-secondary"><?= e($r['session_seen_at'] ?? '-') ?></td>
          <td class="text-end">
            <?php if ($enabled && (int) $r['has_token'] === 1): ?>
              <form method="post" action="<?= e(url('/login-reset/' . (int) $r['id'])) ?>" class="d-inline"
                    data-confirm="Reset login <?= e($r['full_name']) ?>? Perangkat yang sedang memakai akun ini akan keluar.">
                <?= csrf_field() ?>
                <button type="submit" class="btn btn-sm btn-outline-warning">Reset Login</button>
              </form>
            <?php else: ?>
              <span class="text-secondary">-</span>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
<p class="small text-secondary mt-3 mb-0">
  Catatan: login yang dibiarkan (tab ditutup tanpa logout) otomatis dianggap mati setelah <?= $idleMin ?> menit tanpa aktivitas.
  Akun Super Admin tidak dibatasi satu perangkat.
</p>
'@

# =====================================================================
#  ISI FILE - LAYOUT, DASHBOARD, GAYA
# =====================================================================

$V_LayoutMain = @'
<?php // NESTA-FASE30
$authUser     = auth_user();
$flashError   = flash('error');
$flashSuccess = flash('success');
$flashCred    = flash('credential');
$role         = $authUser['role'] ?? '';
$path         = \App\Helpers\Router::$currentPath;
$isDash       = $path === '/dashboard';
$isPanitia    = $role === 'admin';
$I = static fn(string $n, int $s = 22): string => \App\Helpers\Icon::svg($n, $s);

// Panitia: tombol "Ke Pemilihan Aktif / Berlangsung" muncul di halaman-halaman ini
$showLiveBack = $isPanitia && (bool) preg_match(
    '#^/(pending|reports|results/\d+|elections/\d+(/(edit|voters|voters/add|pending|monitor|participants))?)$#',
    $path
);

// [alamat, nama (tampil saat kursor di atas ikon), ikon, peran yang boleh melihat]
$navItems = [
    ['/dashboard',       $isPanitia ? 'Monitoring' : 'Dashboard', $isPanitia ? 'activity' : 'home', ['super_admin', 'admin', 'kepala_sekolah']],
    ['/elections',       'Pemilihan',            'check',      ['super_admin']],
    ['/voters',          'Pemilih',              'users',      ['super_admin']],
    ['/pending',         'Belum Memilih',        'clock',      ['super_admin', 'admin']],
    ['/users',           'Akun Pengguna',        'user-check', ['super_admin']],
    ['/login-reset',     'Reset Login',          'refresh',    ['super_admin']],
    ['/audit',           'Audit',                'clipboard',  ['super_admin']],
    ['/reports',         'Laporan',              'file',       ['super_admin', 'admin', 'kepala_sekolah']],
    ['/backup',          'Backup',               'database',   ['super_admin']],
    ['/system',          'Sistem',               'server',     ['super_admin']],
    ['/appearance',      'Tampilan',             'droplet',    ['super_admin']],
    ['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/reset',           'Reset Pemilihan',      'alert',      ['super_admin']],
    ['/pin',             'PIN Rahasia',          'lock',       ['kepala_sekolah']],
    ['/board',           'Dashboard Pemilihan',  'monitor',    ['kepala_sekolah']],
    ['/ceremony',        'Pembukaan Hasil',      'award',      ['kepala_sekolah']],
    ['/password/change', 'Ganti Password',       'key',        ['super_admin', 'kepala_sekolah']],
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
<link href="<?= e(url('/assets/css/dash.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/live.css')) ?>?v=30" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
</head>
<body class="app-body<?= $isDash ? ' dash-fit' : '' ?>">
<nav class="navbar navbar-expand-xl navbar-nesta">
  <div class="container-fluid px-3 px-xl-4">
    <a class="navbar-brand fw-bold d-flex align-items-center gap-2" href="<?= e(url('/dashboard')) ?>">
      <?= \App\Services\BrandService::navMarks() ?> <span class="d-xl-none d-xxl-inline">NESTA E-VOTING</span>
    </a>
    <button class="navbar-toggler" type="button" data-bs-toggle="collapse" data-bs-target="#mainNav" aria-controls="mainNav" aria-expanded="false" aria-label="Menu">
      <span class="navbar-toggler-icon"></span>
    </button>
    <div class="collapse navbar-collapse" id="mainNav">
      <ul class="navbar-nav me-auto mb-2 mb-xl-0">
        <?php foreach ($navItems as $n): ?>
          <?php if (!in_array($role, $n[3], true)) { continue; } ?>
          <?php $active = ($path === $n[0]) || ($n[0] !== '/dashboard' && str_starts_with($path, $n[0] . '/')); ?>
          <li class="nav-item">
            <a class="nav-link nav-ico<?= $active ? ' active' : '' ?>"<?= $active ? ' aria-current="page"' : '' ?>
               href="<?= e(url($n[0])) ?>" data-tip="<?= e($n[1]) ?>" aria-label="<?= e($n[1]) ?>">
              <?= $I($n[2], 22) ?><span class="nav-label d-xl-none"><?= e($n[1]) ?></span>
            </a>
          </li>
        <?php endforeach; ?>
      </ul>
      <?php if ($authUser): ?>
      <div class="d-flex align-items-center gap-2 nav-user">
        <span class="user-avatar" aria-hidden="true"><?= e(mb_strtoupper(mb_substr((string) $authUser['name'], 0, 1))) ?></span>
        <span class="user-meta d-xl-none d-xxl-flex">
          <span class="user-name"><?= e($authUser['name']) ?></span>
          <span class="badge badge-role"><?= e(\App\Services\AuthService::roleLabel($authUser['role'])) ?></span>
        </span>
        <form method="post" action="<?= e(url('/logout')) ?>" class="m-0">
          <?= csrf_field() ?>
          <button type="submit" class="nav-ico nav-ico-btn" data-tip="Keluar" aria-label="Keluar">
            <?= $I('logout', 22) ?><span class="nav-label d-xl-none">Keluar</span>
          </button>
        </form>
      </div>
      <?php endif; ?>
    </div>
  </div>
</nav>

<main class="<?= $isDash ? 'dash-main' : 'container py-4' ?> page-in">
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
  <?php if ($showLiveBack): ?>
    <div class="live-back">
      <a class="btn-live-back" href="<?= e(url('/dashboard')) ?>"><?= $I('back', 16) ?><span>Ke Pemilihan Aktif / Berlangsung</span></a>
    </div>
  <?php endif; ?>
  <?= $content ?>
</main>
<?= \App\Services\BrandService::footer('page') ?>

<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/app.js')) ?>"></script>
<script src="<?= e(url('/assets/js/admin.js')) ?>"></script>
</body>
</html>
'@

$V_Dashboard = @'
<?php // NESTA-FASE30
$role   = (string) $user['role'];
$u      = $stats['users'];
$elec   = $stats['elections'];
$elTotal  = array_sum($elec);
$elActive = (int) ($elec['active'] ?? 0);
$elClosed = (int) ($elec['closed'] ?? 0);
$isPanitia = $role === 'admin';
$ic = static fn(string $n, int $s = 22): string => \App\Helpers\Icon::svg($n, $s);

$hari  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
$bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
$tanggal = $hari[(int) date('w')] . ', ' . date('j') . ' ' . $bulan[(int) date('n') - 1] . ' ' . date('Y');
$fmt = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));

// ---- Panitia: hanya pemilihan yang sedang BERLANGSUNG ----
$liveRows = [];
if ($isPanitia) {
    try {
        foreach (\App\Models\Election::all() as $er) {
            if ((string) $er['status'] !== 'active') { continue; }
            $eid = (int) $er['id'];
            $sm  = \App\Services\PendingService::summary($eid);
            $liveRows[] = [
                'id'      => $eid,
                'code'    => (string) $er['election_code'],
                'name'    => (string) $er['election_name'],
                'status'  => (string) $er['status'],
                'start'   => (string) $er['start_at'],
                'end'     => (string) $er['end_at'],
                'active'  => (int) $sm['active'],
                'voted'   => (int) $sm['voted'],
                'pending' => (int) $sm['pending'],
                'pct'     => (float) $sm['pct'],
            ];
        }
    } catch (\Throwable $ex) {
        $liveRows = [];
    }
}
$sumActive  = (int) array_sum(array_column($liveRows, 'active'));
$sumVoted   = (int) array_sum(array_column($liveRows, 'voted'));
$sumPending = (int) array_sum(array_column($liveRows, 'pending'));
$sumPct     = $sumActive > 0 ? round($sumVoted / $sumActive * 100, 1) : 0.0;

// Kartu angka: [ikon, nilai, judul, penjelasan singkat, warna, alamat (null = tidak bisa diklik)]
$statsRow = [
    'super_admin' => [
        ['users',      (string) ($u['admin'] ?? 0),          'Admin / Panitia',  'Akun panitia yang aktif',                   'blue',    null],
        ['user-check', (string) ($u['kepala_sekolah'] ?? 0), 'Kepala Sekolah',   'Akun Kepala Sekolah yang aktif',            'violet',  null],
        ['check',      (string) $elTotal,                    'Total pemilihan',  'Semua pemilihan yang pernah dibuat',        'teal',    null],
        ['alert',      (string) $stats['failed24'],          'Gagal login (24 jam)', 'Percobaan masuk yang gagal. Makin banyak, makin perlu dicek', ((int) $stats['failed24'] > 0 ? 'amber' : 'emerald'), null],
    ],
    'admin' => [
        ['activity', (string) count($liveRows), 'Pemilihan berlangsung', 'Pemilih bisa memilih saat ini',              'emerald', null],
        ['users',    (string) $sumActive,       'Pemilih aktif',         'Total di pemilihan yang berlangsung',        'blue',    null],
        ['check',    (string) $sumVoted,        'Sudah memilih',         $sumPct . '% dari seluruh pemilih aktif',     'teal',    null],
        ['clock',    (string) $sumPending,      'Belum memilih',         'Klik untuk melihat daftarnya',               'amber',   '/pending'],
    ],
    'kepala_sekolah' => [
        ['lock',     $stats['has_pin'] ? 'Sudah' : 'Belum', 'PIN rahasia', $stats['has_pin'] ? 'PIN siap dipakai membuka hasil' : 'Klik untuk membuat PIN', $stats['has_pin'] ? 'emerald' : 'amber', $stats['has_pin'] ? null : '/pin'],
        ['activity', (string) $elActive,          'Sedang berlangsung',  'Pemilih sedang memberikan suara',     'blue',    null],
        ['award',    (string) $elClosed,          'Siap dibuka',         'Sudah ditutup, hasil menunggu Anda',  'rose',    null],
        ['check',    (string) $elTotal,           'Total pemilihan',     'Semua pemilihan yang pernah dibuat',  'teal',    null],
    ],
];

// Kartu menu: [ikon, judul, penjelasan, alamat, warna]  (Panitia memakai daftar pemilihan berlangsung, bukan kartu menu)
$menus = [
    'super_admin' => [
        ['check',      'Pemilihan',      'Buat pemilihan baru, atur kategori dan calon di surat suara.',  '/elections',   'blue'],
        ['user-check', 'Akun Pengguna',  'Tambah akun panitia dan Kepala Sekolah, reset password.',       '/users',       'violet'],
        ['refresh',    'Reset Login',    'Lepas login Panitia dan Kepala Sekolah yang tertahan di perangkat lain.', '/login-reset', 'orange'],
        ['clipboard',  'Audit',          'Lihat siapa melakukan apa di sistem (login, perubahan, dll).',  '/audit',       'amber'],
        ['file',       'Laporan',        'Unduh laporan partisipasi dan hasil dalam PDF atau Excel.',     '/reports',     'teal'],
        ['database',   'Backup',         'Salin data ke berkas cadangan agar aman bila ada masalah.',     '/backup',      'emerald'],
        ['server',     'Sistem',         'Cek kesiapan sebelum website dibuka untuk umum.',               '/system',      'rose'],
        ['droplet',    'Tampilan',       'Atur logo, tagline, tema warna, dan identitas sekolah.',        '/appearance',  'orange'],
        ['image',      'Latar Halaman',  'Ganti gambar latar tiap halaman (komputer dan HP).',            '/backgrounds', 'indigo'],
    ],
    'kepala_sekolah' => [
        ['monitor', 'Dashboard Pemilihan', 'Layar penuh untuk proyektor: jadwal, partisipasi, dan calon.', '/board',    'blue'],
        ['award',   'Pembukaan Hasil',     'Buka hasil dengan PIN rahasia, scan tangan, dan hitung mundur.', '/ceremony', 'rose'],
        ['file',    'Laporan Hasil',       'Unduh hasil resmi setelah hasil dibuka (PDF dan Excel).',        '/reports',  'teal'],
        ['lock',    'PIN Rahasia',         'Buat atau ganti PIN 6 angka untuk membuka hasil.',               '/pin',      'amber'],
    ],
];
$tiles = $menus[$role] ?? [];
$n     = count($tiles);
$cols  = $n <= 4 ? 'c2' : (($n <= 6 || $n === 9) ? 'c3' : 'c4');

// Pemilihan terkini (dari Fase 12) untuk panel samping Super Admin dan Kepala Sekolah.
$live = [];
if (!$isPanitia) {
    try {
        $live = \App\Services\PendingService::overview();
        usort($live, static fn($a, $b) => (int) ($b['status'] === 'active') <=> (int) ($a['status'] === 'active'));
        $live = array_slice($live, 0, 3);
    } catch (\Throwable $ex) {
        $live = [];
    }
}
$elBase = $role === 'kepala_sekolah' ? '/board/' : '/elections/';

$steps = [
    'kepala_sekolah' => [
        ['Buat PIN rahasia',        'Hanya Anda yang mengetahui PIN ini.'],
        ['Tunggu pemilihan ditutup', 'Panitia menutup pemilihan setelah waktunya habis.'],
        ['Buka hasil',              'Masukkan PIN, lalu tunggu scan dan hitung mundur.'],
        ['Unduh laporan',           'Simpan hasil resmi dalam PDF atau Excel.'],
    ],
];
?>
<div class="dash"<?= $isPanitia ? ' data-live-refresh="30"' : '' ?>>

  <section class="dash-head">
    <div>
      <?php if ($isPanitia): ?>
        <h1 class="dash-title"><span class="grad">Monitoring</span> Pemilihan Berlangsung</h1>
      <?php else: ?>
        <h1 class="dash-title">Selamat datang, <span class="grad"><?= e($user['name']) ?></span></h1>
      <?php endif; ?>
      <div class="dash-sub">
        <span class="badge badge-role"><?= e(\App\Services\AuthService::roleLabel($role)) ?></span>
        <?php if ($isPanitia): ?><span><?= e($user['name']) ?></span><?php endif; ?>
        <span class="dash-date"><?= e($tanggal) ?></span>
      </div>
    </div>
  </section>

  <section class="dash-stats">
    <?php foreach (($statsRow[$role] ?? []) as $s): ?>
      <?php $tag = $s[5] !== null ? 'a' : 'div'; ?>
      <<?= $tag ?> class="stat-card glass tone-<?= e($s[4]) ?>"<?= $s[5] !== null ? ' href="' . e(url($s[5])) . '"' : '' ?>>
        <span class="stat-ico"><?= $ic($s[0], 24) ?></span>
        <span class="stat-txt">
          <span class="stat-value"><?= e($s[1]) ?></span>
          <span class="stat-label"><?= e($s[2]) ?></span>
          <span class="stat-hint"><?= e($s[3]) ?></span>
        </span>
      </<?= $tag ?>>
    <?php endforeach; ?>
  </section>

<?php if ($isPanitia): ?>
  <section class="dash-body live-body">
    <?php if (!$liveRows): ?>
      <div class="live-empty glass">
        <span class="live-empty-ico"><?= $ic('activity', 34) ?></span>
        <h2 class="live-empty-title">Belum ada pemilihan yang berlangsung</h2>
        <p class="live-empty-text">Pemilihan akan tampil di sini otomatis setelah berstatus Berlangsung. Halaman ini diperbarui tiap 30 detik.</p>
      </div>
    <?php else: ?>
      <div class="live-list">
        <?php foreach ($liveRows as $r): ?>
          <?php $id = (int) $r['id']; ?>
          <article class="live-card glass tone-emerald">
            <header class="live-head">
              <div class="live-title"><?= e($r['name']) ?></div>
              <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
            </header>
            <div class="live-meta"><code><?= e($r['code']) ?></code> &middot; <?= e($fmt($r['start'])) ?> s/d <?= e($fmt($r['end'])) ?></div>
            <progress class="pg" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <div class="live-num">
              <strong><?= (int) $r['voted'] ?></strong> dari <strong><?= (int) $r['active'] ?></strong> pemilih sudah memilih
              (<strong><?= e((string) $r['pct']) ?>%</strong>) &middot; belum memilih: <strong><?= (int) $r['pending'] ?></strong>
            </div>
            <div class="live-actions">
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum Memilih</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>">Hasil</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/reports')) ?>">Laporan</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/edit')) ?>">Ubah</a>
              <form method="post" action="<?= e(url('/elections/' . $id . '/status')) ?>" class="m-0"
                    data-confirm="Tutup pemilihan? Setelah ditutup tidak ada suara yang dapat masuk dan tidak bisa dibuka kembali.">
                <?= csrf_field() ?>
                <input type="hidden" name="to" value="closed">
                <button type="submit" class="btn btn-sm btn-warning">Tutup Pemilihan</button>
              </form>
            </div>
          </article>
        <?php endforeach; ?>
      </div>
    <?php endif; ?>
  </section>
  <script src="<?= e(url('/assets/js/live.js')) ?>?v=30"></script>

<?php else: ?>
  <section class="dash-body">
    <div class="dash-tiles <?= e($cols) ?>">
      <?php foreach ($tiles as $t): ?>
        <a class="tile tone-<?= e($t[4]) ?>" href="<?= e(url($t[3])) ?>">
          <div class="tile-top">
            <span class="tile-ico"><?= $ic($t[0], 28) ?></span>
            <span class="tile-go"><?= $ic('chevron', 18) ?></span>
          </div>
          <h3 class="tile-title"><?= e($t[1]) ?></h3>
          <p class="tile-desc"><?= e($t[2]) ?></p>
        </a>
      <?php endforeach; ?>
    </div>

    <aside class="dash-side">
      <div class="side-card glass">
        <div class="side-title"><?= $ic('activity', 16) ?> Pemilihan terkini</div>
        <?php if (!$live): ?>
          <p class="side-empty">Belum ada pemilihan yang dijadwalkan atau berlangsung.</p>
        <?php endif; ?>
        <?php foreach ($live as $r): ?>
          <a class="el-item" href="<?= e(url($elBase . (int) $r['id'])) ?>">
            <span class="el-row">
              <span class="el-name"><?= e($r['name']) ?></span>
              <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
            </span>
            <progress class="pg" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <span class="el-meta"><?= (int) $r['voted'] ?> dari <?= (int) $r['active'] ?> pemilih sudah memilih (<?= e((string) $r['pct']) ?>%)</span>
          </a>
        <?php endforeach; ?>
      </div>

      <?php if ($role === 'super_admin'): ?>
        <div class="side-card glass side-grow">
          <div class="side-title"><?= $ic('clipboard', 16) ?> Aktivitas terbaru
            <a class="side-link" href="<?= e(url('/audit')) ?>">Semua</a></div>
          <?php if (!$stats['recent']): ?><p class="side-empty">Belum ada aktivitas.</p><?php endif; ?>
          <?php foreach (array_slice($stats['recent'], 0, 4) as $r): ?>
            <div class="act-item">
              <div class="act-row">
                <span class="badge <?= e(\App\Models\AuditLog::badgeClass($r['action'])) ?>"><?= e($r['action']) ?></span>
                <span class="act-time"><?= e(date('H:i d/m', strtotime((string) $r['created_at']))) ?></span>
              </div>
              <div class="act-desc"><strong><?= e($r['username'] ?? '-') ?></strong> &middot; <?= e(mb_strimwidth((string) ($r['description'] ?? ''), 0, 56, '...')) ?></div>
            </div>
          <?php endforeach; ?>
        </div>
      <?php else: ?>
        <div class="side-card glass side-grow">
          <div class="side-title"><?= $ic('check', 16) ?> Alur kerja singkat</div>
          <ol class="steps">
            <?php foreach (($steps[$role] ?? []) as $st): ?>
              <li><strong><?= e($st[0]) ?></strong><span><?= e($st[1]) ?></span></li>
            <?php endforeach; ?>
          </ol>
        </div>
      <?php endif; ?>
    </aside>
  </section>
<?php endif; ?>
</div>
'@

$A_LiveCss = @'
/* NESTA-FASE30 - Monitoring Panitia, tombol "Ke Pemilihan Aktif", halaman Reset Login.
   Tanpa style="" di HTML karena diblokir CSP. Dimuat setelah dash.css. */

/* ---------- Dashboard Panitia: daftar pemilihan berlangsung ---------- */
.dash-body.live-body { grid-template-columns: minmax(0, 1fr); }
.live-list {
  min-height: 0; overflow-y: auto; display: grid; align-content: start; gap: 14px;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 470px), 1fr));
  padding: 2px 6px 8px 2px;
}
.live-card {
  position: relative; display: flex; flex-direction: column; gap: 10px; overflow: hidden;
  padding: 16px 20px 16px 22px; border-radius: 22px;
}
.live-card::after {
  content: ''; position: absolute; left: 0; top: 14%; bottom: 14%; width: 4px; border-radius: 0 4px 4px 0;
  background: linear-gradient(var(--c1), var(--c2));
}
.live-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 10px; }
.live-title { min-width: 0; overflow-wrap: anywhere; font-size: clamp(1.05rem, 1.6vw, 1.3rem); font-weight: 800; color: #fff; }
.live-meta { font-size: .8rem; color: #9fb0d0; }
.live-card progress.pg { height: 12px; }
.live-num { font-size: .86rem; color: #cbd5e1; }
.live-num strong { color: #fff; }
.live-actions { display: flex; flex-wrap: wrap; gap: 8px; margin-top: auto; padding-top: 4px; }

.live-empty {
  display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center;
  gap: 8px; padding: 36px 24px; border-radius: 24px; align-self: start;
}
.live-empty-ico {
  width: 68px; height: 68px; display: grid; place-items: center; border-radius: 20px; color: #fff;
  background: linear-gradient(135deg, #34d399, #059669); box-shadow: 0 10px 24px rgba(0, 0, 0, .35);
}
.live-empty-title { margin: 6px 0 0; font-size: 1.25rem; font-weight: 800; color: #fff; }
.live-empty-text { margin: 0; max-width: 460px; font-size: .9rem; color: #aab6d3; }

/* ---------- Tombol "Ke Pemilihan Aktif / Berlangsung" ---------- */
.live-back { margin: 0 0 14px; }
.btn-live-back {
  display: inline-flex; align-items: center; gap: 8px; padding: 8px 16px; border-radius: 12px;
  font-size: .88rem; font-weight: 700; color: #eaf0ff; text-decoration: none;
  background: linear-gradient(135deg, rgba(37, 99, 235, .40), rgba(124, 58, 237, .40));
  border: 1px solid rgba(255, 255, 255, .26);
  transition: transform .15s ease, border-color .15s ease, background-color .15s ease;
}
.btn-live-back:hover, .btn-live-back:focus-visible {
  color: #fff; border-color: #7dd3fc; transform: translateY(-1px); outline: none;
  background: linear-gradient(135deg, rgba(37, 99, 235, .65), rgba(124, 58, 237, .65));
}

@media (max-width: 767.98px) {
  .live-list { grid-template-columns: minmax(0, 1fr); overflow: visible; }
}
@media (prefers-reduced-motion: reduce) {
  .btn-live-back { transition: none; }
  .btn-live-back:hover { transform: none; }
}
'@

$A_LiveJs = @'
// NESTA-FASE30 - memuat ulang dashboard Panitia tiap 30 detik agar angka partisipasi selalu baru.
(function () {
  var root = document.querySelector('[data-live-refresh]');
  if (!root) { return; }
  var every = parseInt(root.getAttribute('data-live-refresh'), 10) || 30;
  function tick() {
    if (document.hidden) { setTimeout(tick, 5000); return; }
    window.location.reload();
  }
  setTimeout(tick, every * 1000);
})();
'@

$T_Test = @'
<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/bootstrap/app.php';
require dirname(__DIR__, 2) . '/bootstrap/web.php';
try {
    $on   = App\Services\SessionGuard::enabled() ? 'ON' : 'OFF';
    $rows = App\Services\SessionGuard::rows();
    echo 'GUARD_' . $on . ' ROWS_' . count($rows) . ' IDLE_' . App\Services\SessionGuard::idleSeconds();
} catch (Throwable $e) {
    echo 'GAGAL: ' . $e->getMessage();
}
'@

# =====================================================================
#  TAMBALAN (perubahan kecil pada file yang sudah ada)
# =====================================================================

# --- routes/web.php: 3 rute baru di paling bawah ---
$P_RoutesRegex = '\n\];\s*$'
$P_RoutesNew   = "`n`n    // ---- Fase 30: reset login Panitia dan Kepala Sekolah (HANYA Super Admin) ----`n" +
                 "    ['GET',  '/login-reset',        'LoginResetController@index',    ['auth', 'role:super_admin']],`n" +
                 "    ['POST', '/login-reset/{id}',   'LoginResetController@reset',    ['auth', 'role:super_admin', 'csrf']],`n" +
                 "    ['POST', '/login-reset-all',    'LoginResetController@resetAll', ['auth', 'role:super_admin', 'csrf']],`n" +
                 "];`n"

# --- Icon.php: dua ikon baru (refresh dan back) ---
$P_IconOld = '<polyline points="9 18 15 12 9 6"/>'','
$P_IconNew = @'
<polyline points="9 18 15 12 9 6"/>',
        'refresh'    => '<polyline points="1 4 1 10 7 10"/><path d="M3.51 15a9 9 0 1 0 2.13-9.36L1 10"/>',
        'back'       => '<line x1="19" y1="12" x2="5" y2="12"/><polyline points="12 19 5 12 12 5"/>',
'@
$P_IconNew = $P_IconNew.TrimEnd("`r","`n")

# --- elections/show.php: tombol "Kartu Login" disembunyikan untuk Panitia ---
$P_CardOld = '<a class="btn btn-sm btn-outline-light" href="<?= e(url(''/elections/'' . $id . ''/card'')) ?>">Kartu Login</a>'
$P_CardNew = '<?php if ((auth_user()[''role''] ?? '''') !== ''admin''): ?><a class="btn btn-sm btn-outline-light" href="<?= e(url(''/elections/'' . $id . ''/card'')) ?>">Kartu Login</a><?php endif; ?>'

# --- elections/show.php: tautan "Kembali ke daftar pemilihan" disembunyikan untuk Panitia ---
$P_BackOld = '<div class="mb-3"><a class="small" href="<?= e(url(''/elections'')) ?>">&larr; Kembali ke daftar pemilihan</a></div>'
$P_BackNew = '<?php if ((auth_user()[''role''] ?? '''') !== ''admin''): ?><div class="mb-3"><a class="small" href="<?= e(url(''/elections'')) ?>">&larr; Kembali ke daftar pemilihan</a></div><?php endif; ?>'

# --- elections/index.php: tombol "+ Buat Pemilihan" disembunyikan untuk Panitia ---
$P_NewOld = '<a class="btn btn-nesta" href="<?= e(url(''/elections/create'')) ?>">+ Buat Pemilihan</a>'
$P_NewNew = '<?php if ((auth_user()[''role''] ?? '''') !== ''admin''): ?><a class="btn btn-nesta" href="<?= e(url(''/elections/create'')) ?>">+ Buat Pemilihan</a><?php endif; ?>'

# --- evoters/index.php: kotak "Buat dan cetak QR Code" disembunyikan untuk Panitia ---
$P_QrOld = @'
<?php if ($open): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Buat dan cetak QR Code</h3>
'@
$P_QrNew = @'
<?php if ($open && (auth_user()['role'] ?? '') !== 'admin'): ?>
<div class="glass p-4 mb-3">
  <h3 class="h5 mb-1">Buat dan cetak QR Code</h3>
'@
$P_QrOld = $P_QrOld.TrimEnd("`r","`n")
$P_QrNew = $P_QrNew.TrimEnd("`r","`n")

# --- AuditLog.php: aktivitas "login_busy" (login ditolak) tampil merah di halaman Audit ---
$P_AuditOld = "'result_locked', 'result_blocked'];"
$P_AuditNew = "'result_locked', 'result_blocked', 'login_busy'];"

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 30  |  Monitoring Panitia, 1 Akun 1 Perangkat, Reset Login' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 80)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Services\AuthService.php','app\Middleware\AuthMiddleware.php','app\Controllers\AuthController.php','app\Models\User.php','app\Models\Account.php','app\Models\Election.php','app\Models\AuditLog.php','app\Services\PendingService.php','app\Services\BrandService.php','app\Helpers\Icon.php','app\Views\layouts\main.php','app\Views\dashboard\index.php','app\Views\elections\show.php','app\Views\elections\index.php','app\Views\evoters\index.php','public\assets\css\dash.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need + '. Pastikan Fase 02 sampai 29 sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP   : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dan uji layanan dilewati.' }
    $script:mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if (-not $script:mysql) { Say-Fail 'MySQL client tidak ditemukan.'; throw 'mysql.exe tidak ditemukan. Pakai parameter -MysqlPath.' }
    Say-Info ('MySQL : ' + $script:mysql)
    $script:my = @('-u', $DbUser, '--default-character-set=utf8mb4')
    if ($DbPass -ne '') { $script:my += ('-p' + $DbPass) }
    $t = Invoke-Native $script:mysql ($script:my + @('-N','-B','-e','SELECT COUNT(*) FROM nesta_evoting.users;'))
    if ($t.Code -ne 0) { Say-Fail 'Database tidak bisa diakses. Klik Start All di Laragon lalu ulangi.'; throw ('MySQL: ' + $t.Output) }
    Say-Ok 'Database nesta_evoting bisa diakses'

    # ---------------- 2 ----------------
    Show-Step 2 'Database: menambah 2 kolom di tabel users (untuk 1 akun 1 perangkat)'
    Say-Info 'Hanya menambah kolom. Data akun, pemilihan, dan suara TIDAK disentuh.'
    foreach ($c in @(@('session_token', 'CHAR(64) NULL AFTER last_login_at'), @('session_seen_at', 'DATETIME NULL AFTER session_token'))) {
        $n = Mysql-Scalar ("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='users' AND column_name='" + $c[0] + "';")
        if ($n -eq '1') { Say-Info ('Kolom ' + $c[0] + ' sudah ada') }
        else {
            [void](Mysql-Scalar ('ALTER TABLE nesta_evoting.users ADD COLUMN ' + $c[0] + ' ' + $c[1] + ';'))
            Say-Ok ('Kolom ' + $c[0] + ' ditambahkan')
        }
    }
    $have = Mysql-Scalar "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema='nesta_evoting' AND table_name='users' AND column_name IN ('session_token','session_seen_at');"
    if ($have -eq '2') { Say-Ok 'Kedua kolom sudah siap' } else { throw 'Kolom session_token / session_seen_at belum lengkap setelah ditambahkan.' }

    # ---------------- 3 ----------------
    Show-Step 3 'Menyiapkan folder'
    foreach ($d in @('app/Services','app/Controllers','app/Views/loginreset','app/Views/layouts','app/Views/dashboard','public/assets/css','public/assets/js','storage/cache')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 4 ----------------
    Show-Step 4 'Menulis file'
    Write-Full 'app/Services/SessionGuard.php'            $F_SessionGuard         'BARU: logika 1 akun 1 perangkat (klaim, cek, lepas, reset)'
    Write-Full 'app/Services/AuthService.php'             $F_AuthService          'login() menyimpan penanda perangkat; logout() melepas penanda'
    Write-Full 'app/Middleware/AuthMiddleware.php'       $F_AuthMiddleware       'Tiap halaman memeriksa penanda perangkat; perangkat lama dikeluarkan'
    Write-Full 'app/Controllers/AuthController.php'      $F_AuthController       'login(): ditolak bila akun Panitia/Kepala Sekolah masih dipakai di perangkat lain'
    Write-Full 'app/Controllers/LoginResetController.php' $F_LoginResetController 'BARU: halaman Reset Login (Super Admin)'
    Write-Full 'app/Views/loginreset/index.php'          $V_LoginResetIndex      'BARU: tampilan menu Reset Login'
    Write-Full 'app/Views/layouts/main.php'               $V_LayoutMain           'Menu atas per peran, tombol Ke Pemilihan Aktif, menu Reset Login'
    Write-Full 'app/Views/dashboard/index.php'            $V_Dashboard            'Dashboard Panitia = Monitoring Pemilihan Berlangsung; kartu Reset Login di Super Admin'
    Write-Full 'public/assets/css/live.css'               $A_LiveCss              'BARU: gaya kartu pemilihan berlangsung dan tombol Ke Pemilihan Aktif'
    Write-Full 'public/assets/js/live.js'                 $A_LiveJs               'BARU: dashboard Panitia dimuat ulang otomatis tiap 30 detik'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # ---------------- 5 ----------------
    Show-Step 5 'Menambal file yang sudah ada (perubahan kecil)'
    Patch-File 'routes/web.php'                    $P_RoutesRegex $P_RoutesNew 'Ditambah 3 rute di paling bawah: /login-reset, /login-reset/{id}, /login-reset-all' -Regex -Guard 'LoginResetController@index'
    Patch-File 'app/Helpers/Icon.php'              $P_IconOld     $P_IconNew   'Ditambah ikon refresh dan back' -Guard "'refresh'"
    Patch-File 'app/Views/elections/show.php'      $P_CardOld     $P_CardNew   'Tombol Kartu Login disembunyikan untuk Panitia'
    Patch-File 'app/Views/elections/show.php'      $P_BackOld     $P_BackNew   'Tautan Kembali ke daftar pemilihan disembunyikan untuk Panitia'
    Patch-File 'app/Views/elections/index.php'     $P_NewOld      $P_NewNew    'Tombol + Buat Pemilihan disembunyikan untuk Panitia'
    Patch-File 'app/Views/evoters/index.php'       $P_QrOld       $P_QrNew     'Kotak Buat dan cetak QR Code disembunyikan untuk Panitia'
    Patch-File 'app/Models/AuditLog.php'           $P_AuditOld    $P_AuditNew  'Aktivitas login_busy tampil merah di Audit' -Guard 'login_busy'

    # ---------------- 6 ----------------
    Show-Step 6 'Memeriksa sintaks kode PHP dan uji layanan'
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

        $tmp = Join-Path $ProjectRoot 'storage\cache\_fase30test.php'
        [System.IO.File]::WriteAllText($tmp, $T_Test, (New-Object System.Text.UTF8Encoding($false)))
        $r = Invoke-Native $php @($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        if ($r.Output -match 'GUARD_ON ROWS_(\d+) IDLE_(\d+)') { Say-Ok ('Aturan 1 akun 1 perangkat AKTIF. Akun Panitia + Kepala Sekolah terdaftar: ' + $Matches[1] + '. Batas tidak aktif: ' + [int]([int]$Matches[2] / 60) + ' menit') }
        else { Say-Warn ('Uji layanan SessionGuard gagal. Pesan: ' + $r.Output.Trim()) }
    }

    # ---------------- 7 ----------------
    Show-Step 7 'Uji cepat lewat Apache dan ringkasan perubahan'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        $c = Get-HttpStatus ($baseUrl + '/login-reset')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/login-reset terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/login-reset memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        $c = Get-HttpStatus ($baseUrl + '/assets/css/live.css')
        if ($c -eq 200) { Say-Ok '/assets/css/live.css dapat dimuat' } else { Say-Warn ('/assets/css/live.css memberi kode ' + $c) }
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    Write-Host ''
    foreach ($grp in @(@('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('DITAMBAL','FILE LAMA YANG DITAMBAL (hanya bagian kecil):','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 30 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'PANITIA   : dashboard = Monitoring Pemilihan Berlangsung (hanya yang aktif).',
        '            Menu Pemilihan, Pemilih, Ganti Password, + Buat Pemilihan,',
        '            Kartu Login, dan kotak Buat dan cetak QR Code sudah dihapus.',
        '            Tombol "Ke Pemilihan Aktif / Berlangsung" ada di halaman:',
        '            Pemilih dan QR, Belum Memilih, Hasil, Laporan, Ubah, Tutup Pemilihan.',
        'SEMUA     : Panitia dan Kepala Sekolah hanya bisa login di 1 perangkat.',
        'SUPERADMIN: menu baru "Reset Login" (ikon panah melingkar di bar atas).',
        '',
        'Tekan Ctrl+F5 di browser agar CSS baru terpakai.'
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
