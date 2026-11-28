<#
.SYNOPSIS
    NESTA E-VOTING - Fase 03: Dashboard Administrator

.DESCRIPTION
    Menambahkan ke project hasil Fase 01 dan Fase 02:
      - Kelola akun pengguna (Super Admin): tambah Admin/Panitia dan Kepala Sekolah,
        ubah nama/email, aktif/nonaktif, reset password, reset PIN
      - PIN rahasia Kepala Sekolah (diatur sendiri oleh Kepala Sekolah)
      - Halaman Audit (riwayat aktivitas, pencarian, halaman)
      - Dashboard ringkasan per peran
      - Menu navigasi berbeda untuk tiap peran

    File Fase 02 yang diubah dicadangkan dulu ke storage\cache\backup-fase03-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase03-dashboard.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 03' } catch {}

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
    Write-Typing 'FASE 03  |  Dashboard Administrator' 'White' 14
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase03-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        $isMine = ($old -match 'NESTA-FASE0[23]')
        if (-not ($isStub -or $isMine -or $Force)) {
            Write-Host ('  [=] {0}  (sudah ada dan berbeda, dilewati)' -f $Rel) -ForegroundColor DarkYellow
            [void]$script:Warnings.Add("$Rel sudah Anda ubah sendiri sehingga tidak ditimpa. Jalankan ulang dengan -Force jika ingin tetap diganti (file lama dicadangkan).")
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
        Write-Host ('  [~] {0}  (DIUBAH)' -f $Rel) -ForegroundColor Yellow
        $script:Counts.Updated++
        [void]$script:Changes.Add([pscustomobject]@{ Kind = 'DIUBAH'; Rel = $Rel; Note = $Note })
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
// NESTA-FASE03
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
];
'@

# =====================================================================
#  ISI FILE - MODEL DAN SERVICE
# =====================================================================

$F_Account = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Models;

/** Pengelolaan akun pengguna panel (Super Admin, Admin/Panitia, Kepala Sekolah). */
final class Account
{
    public static function all(): array
    {
        $sql = "SELECT u.id, u.full_name, u.username, u.email, u.is_active, u.last_login_at,
                       u.created_at, u.must_change_password, (u.pin_hash IS NOT NULL) AS has_pin, r.role_code
                FROM users u JOIN roles r ON r.id = u.role_id
                ORDER BY r.id, u.full_name";
        return db()->query($sql)->fetchAll();
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT u.id, u.full_name, u.username, u.email, u.is_active, u.last_login_at, u.created_at,
                    (u.pin_hash IS NOT NULL) AS has_pin, r.role_code
             FROM users u JOIN roles r ON r.id = u.role_id WHERE u.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function usernameExists(string $username): bool
    {
        $st = db()->prepare('SELECT 1 FROM users WHERE username = :u LIMIT 1');
        $st->execute(['u' => $username]);
        return (bool) $st->fetchColumn();
    }

    public static function roleId(string $code): ?int
    {
        $st = db()->prepare('SELECT id FROM roles WHERE role_code = :c LIMIT 1');
        $st->execute(['c' => $code]);
        $id = $st->fetchColumn();
        return $id === false ? null : (int) $id;
    }

    public static function create(string $roleCode, string $name, string $username, ?string $email, string $hash): int
    {
        $roleId = self::roleId($roleCode);
        if ($roleId === null) {
            throw new \RuntimeException('Peran tidak ditemukan: ' . $roleCode);
        }
        $st = db()->prepare(
            'INSERT INTO users (role_id, full_name, username, email, password_hash, must_change_password, is_active)
             VALUES (:r, :n, :u, :e, :h, 1, 1)'
        );
        $st->execute(['r' => $roleId, 'n' => $name, 'u' => $username, 'e' => $email, 'h' => $hash]);
        return (int) db()->lastInsertId();
    }

    public static function updateProfile(int $id, string $name, ?string $email): void
    {
        $st = db()->prepare('UPDATE users SET full_name = :n, email = :e WHERE id = :id');
        $st->execute(['n' => $name, 'e' => $email, 'id' => $id]);
    }

    public static function setActive(int $id, bool $active): void
    {
        $st = db()->prepare('UPDATE users SET is_active = :a WHERE id = :id');
        $st->execute(['a' => $active ? 1 : 0, 'id' => $id]);
    }

    /** Password sementara: pengguna wajib menggantinya saat login berikutnya. */
    public static function resetPassword(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET password_hash = :h, must_change_password = 1 WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function setPin(int $id, string $hash): void
    {
        $st = db()->prepare('UPDATE users SET pin_hash = :h WHERE id = :id');
        $st->execute(['h' => $hash, 'id' => $id]);
    }

    public static function clearPin(int $id): void
    {
        $st = db()->prepare('UPDATE users SET pin_hash = NULL WHERE id = :id');
        $st->execute(['id' => $id]);
    }

    public static function randomPassword(int $length = 12): string
    {
        $all = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
        do {
            $out = '';
            for ($i = 0; $i < $length; $i++) {
                $out .= $all[random_int(0, strlen($all) - 1)];
            }
        } while (!preg_match('/[A-Za-z]/', $out) || !preg_match('/\d/', $out));
        return $out;
    }
}
'@

$F_AuditLog = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Models;

/** Membaca riwayat aktivitas (audit_logs). Penulisan log tetap lewat AuditService. */
final class AuditLog
{
    private const JOIN = ' FROM audit_logs a LEFT JOIN users u ON u.id = a.user_id';

    /** @return array{0:string,1:array<string,string>} */
    private static function where(string $q): array
    {
        if ($q === '') {
            return ['', []];
        }
        $like = '%' . str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $q) . '%';
        return [
            ' WHERE (a.action LIKE :q1 OR a.description LIKE :q2 OR u.username LIKE :q3 OR a.ip_address LIKE :q4)',
            ['q1' => $like, 'q2' => $like, 'q3' => $like, 'q4' => $like],
        ];
    }

    public static function count(string $q): int
    {
        [$where, $params] = self::where($q);
        $st = db()->prepare('SELECT COUNT(*)' . self::JOIN . $where);
        $st->execute($params);
        return (int) $st->fetchColumn();
    }

    public static function search(string $q, int $limit, int $offset): array
    {
        [$where, $params] = self::where($q);
        $limit  = max(1, $limit);
        $offset = max(0, $offset);
        $st = db()->prepare(
            'SELECT a.id, a.action, a.description, a.ip_address, a.created_at, u.username, u.full_name'
            . self::JOIN . $where . " ORDER BY a.id DESC LIMIT {$limit} OFFSET {$offset}"
        );
        $st->execute($params);
        return $st->fetchAll();
    }

    public static function recent(int $limit = 6): array
    {
        return self::search('', $limit, 0);
    }

    /** Kelas warna lencana untuk jenis aktivitas. */
    public static function badgeClass(string $action): string
    {
        $bad = ['login_failed', 'login_locked', 'access_denied', 'password_change_failed', 'pin_change_failed'];
        if (in_array($action, $bad, true)) {
            return 'text-bg-danger';
        }
        if (in_array($action, ['login_success', 'logout'], true)) {
            return 'text-bg-secondary';
        }
        return 'text-bg-info';
    }
}
'@

$F_StatsService = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Services;

use App\Models\AuditLog;

/** Angka ringkasan untuk dashboard. */
final class StatsService
{
    public static function summary(string $role, int $userId): array
    {
        $pdo = db();
        $s = [
            'users'     => [],
            'elections' => [],
            'voters'    => 0,
            'failed24'  => 0,
            'recent'    => [],
            'has_pin'   => false,
        ];

        $q = $pdo->query(
            'SELECT r.role_code, COUNT(*) AS c FROM users u JOIN roles r ON r.id = u.role_id
             WHERE u.is_active = 1 GROUP BY r.role_code'
        );
        foreach ($q as $r) {
            $s['users'][$r['role_code']] = (int) $r['c'];
        }

        $q = $pdo->query('SELECT status, COUNT(*) AS c FROM elections GROUP BY status');
        foreach ($q as $r) {
            $s['elections'][$r['status']] = (int) $r['c'];
        }

        $s['voters'] = (int) $pdo->query('SELECT COUNT(*) FROM voters WHERE is_active = 1')->fetchColumn();

        $s['failed24'] = (int) $pdo->query(
            'SELECT COUNT(*) FROM login_attempts WHERE success = 0 AND created_at > (NOW() - INTERVAL 1 DAY)'
        )->fetchColumn();

        if ($role === 'super_admin') {
            $s['recent'] = AuditLog::recent(6);
        }
        if ($role === 'kepala_sekolah') {
            $st = $pdo->prepare('SELECT pin_hash IS NOT NULL FROM users WHERE id = :id');
            $st->execute(['id' => $userId]);
            $s['has_pin'] = (bool) $st->fetchColumn();
        }
        return $s;
    }
}
'@

# =====================================================================
#  ISI FILE - CONTROLLER
# =====================================================================

$F_DashController = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\StatsService;

final class DashboardController
{
    public function index(): void
    {
        $user = auth_user();
        View::render('dashboard/index', [
            'title' => 'Dashboard',
            'user'  => $user,
            'stats' => StatsService::summary((string) $user['role'], (int) $user['id']),
        ], 'main');
    }
}
'@

$F_UserController = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Services\AuditService;

final class UserController
{
    /** Peran yang boleh dibuat dan dikelola dari halaman ini. */
    private const MANAGEABLE = ['admin', 'kepala_sekolah'];

    private static function roleOptions(): array
    {
        return ['admin' => 'Admin / Panitia', 'kepala_sekolah' => 'Kepala Sekolah'];
    }

    public function index(): void
    {
        View::render('users/index', [
            'title' => 'Akun Pengguna',
            'users' => Account::all(),
            'me'    => auth_user(),
        ], 'main');
    }

    public function create(): void
    {
        View::render('users/create', [
            'title' => 'Tambah Akun',
            'roles' => self::roleOptions(),
        ], 'main');
    }

    public function store(): void
    {
        $input = [
            'full_name' => trim((string) ($_POST['full_name'] ?? '')),
            'username'  => strtolower(trim((string) ($_POST['username'] ?? ''))),
            'email'     => trim((string) ($_POST['email'] ?? '')),
            'role'      => (string) ($_POST['role'] ?? ''),
        ];
        $_SESSION['_old'] = $input;

        $errors = self::validateProfile($input['full_name'], $input['email']);
        if (!preg_match('/^[a-z0-9._-]{4,30}$/', $input['username'])) {
            $errors[] = 'Username 4-30 karakter: huruf kecil, angka, titik, garis bawah, atau strip.';
        }
        if (!in_array($input['role'], self::MANAGEABLE, true)) {
            $errors[] = 'Peran yang dipilih tidak valid.';
        }
        if (!$errors && Account::usernameExists($input['username'])) {
            $errors[] = 'Username sudah dipakai. Pilih username lain.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/users/create');
        }

        $temp = Account::randomPassword();
        try {
            $id = Account::create(
                $input['role'],
                $input['full_name'],
                $input['username'],
                $input['email'] !== '' ? $input['email'] : null,
                password_hash($temp, PASSWORD_DEFAULT)
            );
        } catch (\PDOException $e) {
            flash('error', 'Akun gagal disimpan. Username mungkin sudah dipakai.');
            redirect('/users/create');
        }

        unset($_SESSION['_old']);
        AuditService::log('user_created', 'user', (string) $id, 'Membuat akun ' . $input['username'] . ' (' . $input['role'] . ')');
        flash('success', 'Akun ' . $input['username'] . ' berhasil dibuat.');
        flash('credential', $input['username'] . "\n" . $temp);
        redirect('/users');
    }

    public function edit(string $id): void
    {
        $row = $this->target($id);
        View::render('users/edit', [
            'title' => 'Kelola Akun',
            'row'   => $row,
        ], 'main');
    }

    public function update(string $id): void
    {
        $row   = $this->target($id);
        $name  = trim((string) ($_POST['full_name'] ?? ''));
        $email = trim((string) ($_POST['email'] ?? ''));
        $_SESSION['_old'] = ['full_name' => $name, 'email' => $email];

        $errors = self::validateProfile($name, $email);
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect('/users/' . (int) $row['id'] . '/edit');
        }

        Account::updateProfile((int) $row['id'], $name, $email !== '' ? $email : null);
        unset($_SESSION['_old']);
        AuditService::log('user_updated', 'user', (string) $row['id'], 'Mengubah data akun ' . $row['username']);
        flash('success', 'Data akun berhasil disimpan.');
        redirect('/users');
    }

    public function toggle(string $id): void
    {
        $row    = $this->target($id);
        $enable = (int) $row['is_active'] !== 1;
        Account::setActive((int) $row['id'], $enable);
        AuditService::log(
            $enable ? 'user_activated' : 'user_deactivated',
            'user',
            (string) $row['id'],
            ($enable ? 'Mengaktifkan akun ' : 'Menonaktifkan akun ') . $row['username']
        );
        flash('success', 'Akun ' . $row['username'] . ($enable ? ' diaktifkan.' : ' dinonaktifkan.'));
        redirect('/users');
    }

    public function resetPassword(string $id): void
    {
        $row  = $this->target($id);
        $temp = Account::randomPassword();
        Account::resetPassword((int) $row['id'], password_hash($temp, PASSWORD_DEFAULT));
        AuditService::log('password_reset_by_admin', 'user', (string) $row['id'], 'Reset password akun ' . $row['username']);
        flash('success', 'Password akun ' . $row['username'] . ' sudah direset.');
        flash('credential', $row['username'] . "\n" . $temp);
        redirect('/users');
    }

    public function clearPin(string $id): void
    {
        $row = $this->target($id);
        if ($row['role_code'] !== 'kepala_sekolah') {
            abort(403, 'Hanya akun Kepala Sekolah yang memiliki PIN.');
        }
        Account::clearPin((int) $row['id']);
        AuditService::log('pin_cleared_by_admin', 'user', (string) $row['id'], 'Reset PIN akun ' . $row['username']);
        flash('success', 'PIN akun ' . $row['username'] . ' dihapus. Kepala Sekolah harus membuat PIN baru.');
        redirect('/users');
    }

    /** Mengambil akun target; menolak jika tidak ada, bukan peran yang boleh dikelola, atau akun sendiri. */
    private function target(string $id): array
    {
        $row = ctype_digit($id) ? Account::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Akun tidak ditemukan.');
        }
        if (!in_array($row['role_code'], self::MANAGEABLE, true)
            || (int) $row['id'] === (int) (auth_user()['id'] ?? 0)) {
            AuditService::log('access_denied', 'user', (string) $row['id'], 'Mencoba mengelola akun yang tidak diizinkan');
            abort(403, 'Akun ini tidak dapat dikelola dari halaman ini.');
        }
        return $row;
    }

    private static function validateProfile(string $name, string $email): array
    {
        $errors = [];
        $len = mb_strlen($name);
        if ($len < 3 || $len > 120) {
            $errors[] = 'Nama lengkap 3-120 karakter.';
        }
        if ($email !== '' && (mb_strlen($email) > 120 || !filter_var($email, FILTER_VALIDATE_EMAIL))) {
            $errors[] = 'Format email tidak valid.';
        }
        return $errors;
    }
}
'@

$F_AuditController = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\AuditLog;

final class AuditController
{
    private const PER_PAGE = 25;

    public function index(): void
    {
        $q     = mb_substr(trim((string) ($_GET['q'] ?? '')), 0, 100);
        $total = AuditLog::count($q);
        $pages = max(1, (int) ceil($total / self::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        View::render('audit/index', [
            'title' => 'Riwayat Aktivitas',
            'rows'  => AuditLog::search($q, self::PER_PAGE, ($page - 1) * self::PER_PAGE),
            'q'     => $q,
            'total' => $total,
            'page'  => $page,
            'pages' => $pages,
        ], 'main');
    }
}
'@

$F_PinController = @'
<?php
// NESTA-FASE03
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Account;
use App\Models\User;
use App\Services\AuditService;

/** PIN rahasia diatur sendiri oleh Kepala Sekolah agar Super Admin tidak pernah mengetahuinya. */
final class PinController
{
    private const WEAK = ['123456', '654321', '012345', '123123', '112233', '121212', '987654'];

    public function show(): void
    {
        $row = User::findById((int) auth_user()['id']);
        View::render('pin/form', [
            'title'  => 'PIN Rahasia',
            'hasPin' => $row && $row['pin_hash'] !== null,
        ], 'main');
    }

    public function save(): void
    {
        $user     = auth_user();
        $row      = User::findById((int) $user['id']);
        $password = (string) ($_POST['password'] ?? '');
        $pin      = (string) ($_POST['pin'] ?? '');
        $confirm  = (string) ($_POST['pin_confirm'] ?? '');
        $hadPin   = $row && $row['pin_hash'] !== null;

        $errors = [];
        if (!$row || !password_verify($password, $row['password_hash'])) {
            $errors[] = 'Password akun salah.';
        }
        if (!preg_match('/^\d{6}$/', $pin)) {
            $errors[] = 'PIN harus tepat 6 angka.';
        } elseif (preg_match('/^(\d)\1{5}$/', $pin) || in_array($pin, self::WEAK, true)) {
            $errors[] = 'PIN terlalu mudah ditebak. Hindari angka berulang atau berurutan.';
        }
        if ($pin !== $confirm) {
            $errors[] = 'Konfirmasi PIN tidak sama.';
        }

        if ($errors) {
            AuditService::log('pin_change_failed', 'user', (string) $user['id'], 'Gagal mengatur PIN');
            flash('error', implode("\n", $errors));
            redirect('/pin');
        }

        Account::setPin((int) $user['id'], password_hash($pin, PASSWORD_DEFAULT));
        AuditService::log($hadPin ? 'pin_changed' : 'pin_set', 'user', (string) $user['id'], $hadPin ? 'PIN diganti' : 'PIN dibuat');
        flash('success', 'PIN rahasia berhasil disimpan. Jangan bagikan PIN ini kepada siapa pun.');
        redirect('/dashboard');
    }
}
'@

# =====================================================================
#  ISI FILE - TAMPILAN (VIEW)
# =====================================================================

$V_LayoutMain = @'
<?php // NESTA-FASE03
$authUser     = auth_user();
$flashError   = flash('error');
$flashSuccess = flash('success');
$flashCred    = flash('credential');
$role         = $authUser['role'] ?? '';
$path         = \App\Helpers\Router::$currentPath;

$navItems = [
    ['/dashboard',       'Dashboard',      ['super_admin', 'admin', 'kepala_sekolah']],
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
<?php // NESTA-FASE03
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
        ['Pemilihan aktif',   (string) $elActive],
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
        ['Akun Pengguna', 'Tambah dan kelola akun Admin / Panitia dan Kepala Sekolah', 'Aktif', '/users'],
        ['Audit',         'Riwayat aktivitas seluruh sistem',                          'Aktif', '/audit'],
        ['Backup',        'Cadangan database',                                         'Fase 08', null],
    ],
    'admin' => [
        ['Pemilihan',      'Buat dan atur pemilihan',               'Fase 04', null],
        ['Calon',          'Data calon perorangan / pasangan',      'Fase 04', null],
        ['Pemilih dan QR', 'Data pemilih dan cetak QR Code',        'Fase 05', null],
        ['Monitoring',     'Pantau partisipasi pemilih',            'Fase 06', null],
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

$V_UsersIndex = @'
<?php // NESTA-FASE03
$manageable = ['admin', 'kepala_sekolah'];
?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Akun Pengguna</h2>
    <p class="text-secondary mb-0">Akun yang bisa login ke panel. Pemilih tidak termasuk, mereka masuk lewat QR Code.</p>
  </div>
  <a class="btn btn-nesta" href="<?= e(url('/users/create')) ?>">+ Tambah Akun</a>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr>
          <th>Nama</th><th>Username</th><th>Peran</th><th>Status</th><th>PIN</th><th>Login terakhir</th><th></th>
        </tr>
      </thead>
      <tbody>
      <?php foreach ($users as $u): ?>
        <?php $isMe = (int) $u['id'] === (int) $me['id']; ?>
        <tr>
          <td><?= e($u['full_name']) ?><?= $isMe ? ' <span class="text-secondary small">(Anda)</span>' : '' ?></td>
          <td><code><?= e($u['username']) ?></code></td>
          <td><?= e(\App\Services\AuthService::roleLabel($u['role_code'])) ?></td>
          <td>
            <?php if ((int) $u['is_active'] === 1): ?>
              <span class="badge text-bg-success">Aktif</span>
            <?php else: ?>
              <span class="badge text-bg-secondary">Nonaktif</span>
            <?php endif; ?>
          </td>
          <td>
            <?php if ($u['role_code'] === 'kepala_sekolah'): ?>
              <?= (int) $u['has_pin'] === 1 ? 'Sudah' : '<span class="text-warning">Belum</span>' ?>
            <?php else: ?>
              <span class="text-secondary">-</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap small text-secondary"><?= e($u['last_login_at'] ?? 'Belum pernah') ?></td>
          <td class="text-end">
            <?php if (!$isMe && in_array($u['role_code'], $manageable, true)): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/users/' . (int) $u['id'] . '/edit')) ?>">Kelola</a>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>
'@

$V_UsersCreate = @'
<?php // NESTA-FASE03 ?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="glass p-4">
      <h2 class="h4 mb-1">Tambah Akun</h2>
      <p class="text-secondary">Password sementara dibuat otomatis dan ditampilkan sekali setelah akun disimpan.</p>

      <form method="post" action="<?= e(url('/users')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120"
                 value="<?= e(old('full_name')) ?>" required autofocus>
        </div>
        <div class="mb-3">
          <label for="username" class="form-label">Username</label>
          <input type="text" class="form-control" id="username" name="username" maxlength="30"
                 value="<?= e(old('username')) ?>" required autocomplete="off">
          <div class="form-text">4-30 karakter: huruf kecil, angka, titik, garis bawah, atau strip.</div>
        </div>
        <div class="mb-3">
          <label for="email" class="form-label">Email <span class="text-secondary">(boleh kosong)</span></label>
          <input type="email" class="form-control" id="email" name="email" maxlength="120"
                 value="<?= e(old('email')) ?>" autocomplete="off">
        </div>
        <div class="mb-4">
          <label for="role" class="form-label">Peran</label>
          <select class="form-select" id="role" name="role" required>
            <option value="">Pilih peran...</option>
            <?php foreach ($roles as $code => $label): ?>
              <option value="<?= e($code) ?>"<?= old('role') === $code ? ' selected' : '' ?>><?= e($label) ?></option>
            <?php endforeach; ?>
          </select>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Akun</button>
          <a class="btn btn-outline-light" href="<?= e(url('/users')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>
'@

$V_UsersEdit = @'
<?php // NESTA-FASE03
$hasOld = !empty($_SESSION['_old']);
$nameVal  = $hasOld ? old('full_name') : (string) $row['full_name'];
$emailVal = $hasOld ? old('email')     : (string) ($row['email'] ?? '');
$id = (int) $row['id'];
$active = (int) $row['is_active'] === 1;
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3">
      <a class="small" href="<?= e(url('/users')) ?>">&larr; Kembali ke daftar akun</a>
    </div>

    <div class="glass p-4 mb-3">
      <h2 class="h4 mb-1">Kelola Akun</h2>
      <p class="text-secondary">
        <code><?= e($row['username']) ?></code> &middot;
        <?= e(\App\Services\AuthService::roleLabel($row['role_code'])) ?> &middot;
        <?= $active ? 'Aktif' : 'Nonaktif' ?>
      </p>

      <form method="post" action="<?= e(url('/users/' . $id . '/update')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120"
                 value="<?= e($nameVal) ?>" required>
        </div>
        <div class="mb-4">
          <label for="email" class="form-label">Email <span class="text-secondary">(boleh kosong)</span></label>
          <input type="email" class="form-control" id="email" name="email" maxlength="120"
                 value="<?= e($emailVal) ?>" autocomplete="off">
        </div>
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Perubahan</button>
      </form>
    </div>

    <div class="glass p-4">
      <h3 class="h5 mb-3">Tindakan akun</h3>

      <div class="action-row">
        <div>
          <div class="fw-semibold"><?= $active ? 'Nonaktifkan akun' : 'Aktifkan akun' ?></div>
          <div class="small text-secondary">
            <?= $active ? 'Pengguna langsung tidak bisa login dan sesi yang sedang berjalan terputus.' : 'Pengguna bisa login kembali.' ?>
          </div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/toggle')) ?>"
              data-confirm="<?= $active ? 'Nonaktifkan akun ini?' : 'Aktifkan akun ini?' ?>">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm <?= $active ? 'btn-outline-danger' : 'btn-outline-success' ?>">
            <?= $active ? 'Nonaktifkan' : 'Aktifkan' ?>
          </button>
        </form>
      </div>

      <div class="action-row">
        <div>
          <div class="fw-semibold">Reset password</div>
          <div class="small text-secondary">Membuat password sementara baru. Pengguna wajib menggantinya saat login.</div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/reset-password')) ?>"
              data-confirm="Reset password akun ini? Password lama tidak berlaku lagi.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-warning">Reset Password</button>
        </form>
      </div>

      <?php if ($row['role_code'] === 'kepala_sekolah'): ?>
      <div class="action-row">
        <div>
          <div class="fw-semibold">Reset PIN</div>
          <div class="small text-secondary">
            PIN saat ini: <?= (int) $row['has_pin'] === 1 ? 'sudah diatur' : 'belum diatur' ?>.
            Menghapus PIN agar Kepala Sekolah membuat yang baru (misalnya jika lupa).
          </div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/clear-pin')) ?>"
              data-confirm="Hapus PIN akun ini? Kepala Sekolah harus membuat PIN baru.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-warning">Reset PIN</button>
        </form>
      </div>
      <?php endif; ?>
    </div>
  </div>
</div>
'@

$V_AuditIndex = @'
<?php // NESTA-FASE03
$pageUrl = static function (int $n) use ($q): string {
    $params = ['page' => $n];
    if ($q !== '') { $params['q'] = $q; }
    return url('/audit') . '?' . http_build_query($params);
};
?>
<div class="mb-3">
  <h2 class="h3 mb-1">Riwayat Aktivitas</h2>
  <p class="text-secondary mb-0">Setiap login, kegagalan, dan perubahan akun tercatat di sini. Catatan tidak dapat diubah dari aplikasi.</p>
</div>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/audit')) ?>" class="row g-2 align-items-center">
    <div class="col-sm">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100"
             placeholder="Cari username, aktivitas, keterangan, atau IP">
    </div>
    <div class="col-sm-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Cari</button>
      <?php if ($q !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/audit')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<div class="glass p-2 p-md-3">
  <div class="small text-secondary mb-2 px-1"><?= (int) $total ?> catatan ditemukan. Halaman <?= (int) $page ?> dari <?= (int) $pages ?>.</div>
  <div class="table-responsive">
    <table class="table table-nesta table-sm align-middle mb-0">
      <thead><tr><th>Waktu</th><th>Pengguna</th><th>Aktivitas</th><th>Keterangan</th><th>IP</th></tr></thead>
      <tbody>
      <?php if (!$rows): ?>
        <tr><td colspan="5" class="text-center text-secondary py-4">Tidak ada catatan.</td></tr>
      <?php endif; ?>
      <?php foreach ($rows as $r): ?>
        <tr>
          <td class="text-nowrap"><?= e($r['created_at']) ?></td>
          <td><?= e($r['username'] ?? '-') ?></td>
          <td><span class="badge <?= e(\App\Models\AuditLog::badgeClass($r['action'])) ?>"><?= e($r['action']) ?></span></td>
          <td class="text-secondary"><?= e($r['description'] ?? '') ?></td>
          <td class="text-nowrap small text-secondary"><?= e($r['ip_address'] ?? '') ?></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>

<?php if ($pages > 1): ?>
  <nav class="d-flex justify-content-between align-items-center mt-3" aria-label="Halaman">
    <?php if ($page > 1): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page - 1)) ?>">&larr; Sebelumnya</a>
    <?php else: ?><span></span><?php endif; ?>
    <?php if ($page < $pages): ?>
      <a class="btn btn-sm btn-outline-light" href="<?= e($pageUrl($page + 1)) ?>">Berikutnya &rarr;</a>
    <?php else: ?><span></span><?php endif; ?>
  </nav>
<?php endif; ?>
'@

$V_PinForm = @'
<?php // NESTA-FASE03 ?>
<div class="row justify-content-center">
  <div class="col-lg-6">
    <div class="glass p-4">
      <h2 class="h4 mb-1">PIN Rahasia</h2>
      <p class="text-secondary">
        PIN dipakai untuk mengotorisasi pembukaan hasil pemilihan.
        Status: <strong><?= $hasPin ? 'sudah diatur' : 'belum diatur' ?></strong>.
        Hanya Anda yang mengetahui PIN ini. Super Admin dan panitia tidak dapat melihatnya.
      </p>

      <form method="post" action="<?= e(url('/pin')) ?>" novalidate autocomplete="off">
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="password" class="form-label">Password akun Anda</label>
          <input type="password" class="form-control" id="password" name="password" required autocomplete="current-password">
          <div class="form-text">Dibutuhkan untuk memastikan ini benar-benar Anda.</div>
        </div>
        <div class="mb-3">
          <label for="pin" class="form-label"><?= $hasPin ? 'PIN baru' : 'PIN' ?> (6 angka)</label>
          <div class="input-group">
            <input type="password" class="form-control" id="pin" name="pin" inputmode="numeric"
                   pattern="[0-9]*" maxlength="6" required autocomplete="off">
            <button class="btn btn-outline-light" type="button" data-toggle-password="#pin">Lihat</button>
          </div>
        </div>
        <div class="mb-4">
          <label for="pin_confirm" class="form-label">Ulangi PIN</label>
          <input type="password" class="form-control" id="pin_confirm" name="pin_confirm" inputmode="numeric"
                 pattern="[0-9]*" maxlength="6" required autocomplete="off">
        </div>
        <button type="submit" class="btn btn-nesta w-100" data-loading-text="Menyimpan...">Simpan PIN</button>
      </form>
    </div>
  </div>
</div>
'@

# =====================================================================
#  ISI FILE - CSS DAN JAVASCRIPT
# =====================================================================

$A_AdminCss = @'
/* NESTA-FASE03 - gaya tambahan untuk panel administrator */
.navbar-nesta .nav-link { color: #b6c1de; transition: color .15s ease; }
.navbar-nesta .nav-link:hover { color: #fff; }
.navbar-nesta .nav-link.active { color: #7dd3fc; font-weight: 600; }

.badge-live { background: rgba(52, 211, 153, .16); color: #6ee7b7; border: 1px solid rgba(52, 211, 153, .45); font-weight: 500; }

a.menu-link { display: block; color: inherit; text-decoration: none; height: 100%; }
a.menu-link:focus-visible { outline: 2px solid var(--nesta-accent); outline-offset: 3px; border-radius: 22px; }

.stat-tile { padding: 18px 20px; }
.stat-value { font-size: 1.9rem; font-weight: 700; line-height: 1.1; color: #e8ecf7; }
.stat-label { color: #9aa7c7; font-size: .85rem; margin-top: 4px; }

.table-nesta {
  --bs-table-bg: transparent;
  --bs-table-color: #e8ecf7;
  --bs-table-border-color: rgba(255, 255, 255, .1);
  --bs-table-hover-bg: rgba(255, 255, 255, .04);
}
.table-nesta thead th { color: #9aa7c7; font-weight: 600; font-size: .8rem; text-transform: uppercase; letter-spacing: .04em; }

.credential-box {
  margin-bottom: 1rem; padding: 16px 18px; border-radius: 14px;
  background: rgba(250, 204, 21, .1); border: 1px solid rgba(250, 204, 21, .5);
}
.credential-box code { font-size: 1.05rem; color: #fde68a; }

.action-row {
  display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px;
  padding: 14px 0; border-top: 1px solid rgba(255, 255, 255, .1);
}
.action-row:first-of-type { border-top: 0; padding-top: 0; }
'@

$A_AdminJs = @'
// NESTA-FASE03
document.addEventListener('DOMContentLoaded', function () {
  // Konfirmasi sebelum tindakan penting: <form data-confirm="Pesan ...">
  document.querySelectorAll('form[data-confirm]').forEach(function (form) {
    form.addEventListener('submit', function (ev) {
      if (!window.confirm(form.getAttribute('data-confirm'))) {
        ev.preventDefault();
      }
    });
  });

  // Tombol Salin: <button data-copy="#idElemen">
  document.querySelectorAll('[data-copy]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var el = document.querySelector(btn.getAttribute('data-copy'));
      if (!el) { return; }
      var text = el.textContent.trim();
      var done = function () {
        var old = btn.textContent;
        btn.textContent = 'Tersalin';
        setTimeout(function () { btn.textContent = old; }, 1500);
      };
      try {
        navigator.clipboard.writeText(text).then(done, function () {
          var r = document.createRange(); r.selectNodeContents(el);
          var s = window.getSelection(); s.removeAllRanges(); s.addRange(r);
        });
      } catch (e) {
        var r = document.createRange(); r.selectNodeContents(el);
        var s = window.getSelection(); s.removeAllRanges(); s.addRange(r);
      }
    });
  });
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
    Show-Step 1 'Memeriksa project dan hasil Fase 02'
    # -------------------------------------------------------------
    Show-Spin 'Memeriksa file Fase 02...' 900

    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) {
        Say-Fail 'Project belum ditemukan. Jalankan dulu setup-nesta-evoting.ps1 dan setup-fase02-login.ps1.'
        throw 'Project NESTA belum ada di ' + $ProjectRoot
    }
    Say-Ok 'Folder project ditemukan'

    foreach ($need in @('bootstrap\web.php','app\Helpers\Router.php','app\Helpers\View.php','app\Services\AuthService.php','app\Services\AuditService.php','app\Models\User.php','app\Views\layouts\main.php','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan. Fase 02 belum lengkap.'); throw ('File Fase 02 hilang: ' + $need) }
    }

    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    if ($routesNow -notmatch 'NESTA-FASE0[23]') {
        Say-Warn 'routes/web.php tidak berasal dari Fase 02 (sudah Anda ubah). File itu akan dilewati; gunakan -Force jika ingin diganti.'
    }

    $php   = if ($PhpPath   -and (Test-Path $PhpPath))   { $PhpPath }   else { Find-Tool 'php'   @('C:\laragon\bin\php\php-*\php.exe') }
    $mysql = if ($MysqlPath -and (Test-Path $MysqlPath)) { $MysqlPath } else { Find-Tool 'mysql' @('C:\laragon\bin\mysql\*\bin\mysql.exe') }
    if ($php)   { Say-Info ('PHP   : ' + $php) }   else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }
    if ($mysql) { Say-Info ('MySQL : ' + $mysql) } else { Say-Warn 'MySQL client tidak ditemukan; pemeriksaan database dilewati.' }

    if ($mysql) {
        $my = @('-u', $DbUser)
        if ($DbPass -ne '') { $my += ('-p' + $DbPass) }
        $q = Invoke-Native $mysql ($my + @('-N','-B','-e',
            'SELECT (SELECT COUNT(*) FROM nesta_evoting.users) + (SELECT COUNT(*) FROM nesta_evoting.audit_logs) + (SELECT COUNT(*) FROM nesta_evoting.elections) + (SELECT COUNT(*) FROM nesta_evoting.voters) + (SELECT COUNT(*) FROM nesta_evoting.login_attempts);'))
        if ($q.Code -eq 0) { Say-Ok 'Tabel users, audit_logs, elections, voters, login_attempts bisa diakses' }
        else { Say-Warn 'Database belum bisa diakses. Pastikan MySQL menyala (Start All). Halaman baru butuh database saat dibuka.' }
    }
    Move-Bar $pct 15 'Pemeriksaan selesai'; $pct = 15

    # -------------------------------------------------------------
    Show-Step 2 'Menyiapkan folder'
    # -------------------------------------------------------------
    foreach ($d in @('app/Views/users','app/Views/audit','app/Views/pin','app/Models','app/Services','public/assets/css','public/assets/js')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }
    Move-Bar $pct 25 'Folder siap'; $pct = 25

    # -------------------------------------------------------------
    Show-Step 3 'Menulis file Fase 03'
    # -------------------------------------------------------------
    Write-ProjectFile 'app/Models/Account.php'                  $F_Account         'Model akun: daftar, tambah, ubah, aktif/nonaktif, reset password, PIN'
    Write-ProjectFile 'app/Models/AuditLog.php'                  $F_AuditLog        'Model pembaca riwayat aktivitas (cari dan halaman)'
    Write-ProjectFile 'app/Services/StatsService.php'            $F_StatsService    'Menghitung angka ringkasan dashboard'

    Write-ProjectFile 'app/Controllers/UserController.php'       $F_UserController  'Halaman kelola akun (hanya Super Admin)'
    Write-ProjectFile 'app/Controllers/AuditController.php'      $F_AuditController 'Halaman riwayat aktivitas (hanya Super Admin)'
    Write-ProjectFile 'app/Controllers/PinController.php'        $F_PinController   'Halaman PIN rahasia (hanya Kepala Sekolah)'

    Write-ProjectFile 'app/Views/users/index.php'                $V_UsersIndex      'Tampilan daftar akun'
    Write-ProjectFile 'app/Views/users/create.php'               $V_UsersCreate     'Tampilan form tambah akun'
    Write-ProjectFile 'app/Views/users/edit.php'                 $V_UsersEdit       'Tampilan kelola satu akun'
    Write-ProjectFile 'app/Views/audit/index.php'                $V_AuditIndex      'Tampilan riwayat aktivitas'
    Write-ProjectFile 'app/Views/pin/form.php'                   $V_PinForm         'Tampilan form PIN'

    Write-ProjectFile 'public/assets/css/admin.css'              $A_AdminCss        'Gaya tabel, kartu statistik, kotak password sementara'
    Write-ProjectFile 'public/assets/js/admin.js'                $A_AdminJs         'Konfirmasi tindakan dan tombol Salin'

    # File Fase 02 yang diperbarui
    Write-ProjectFile 'routes/web.php'                           $F_Routes          'Ditambah 11 rute baru di bagian bawah (users, audit, pin). Rute Fase 02 tidak berubah'
    Write-ProjectFile 'app/Controllers/DashboardController.php'  $F_DashController  'Sekarang mengirim data statistik ke tampilan dashboard'
    Write-ProjectFile 'app/Views/layouts/main.php'              $V_LayoutMain      'Menu navigasi per peran, kotak password sementara, memuat admin.css dan admin.js'
    Write-ProjectFile 'app/Views/dashboard/index.php'            $V_Dashboard       'Kartu statistik, kartu menu aktif, aktivitas terbaru'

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
        if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break }
    }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        foreach ($pth in @('/dashboard','/users','/users/create','/audit','/pin')) {
            $code = Get-HttpStatus ($baseUrl + $pth)
            if ($code -eq 302 -or $code -eq 301) { Say-Ok ($pth + ' terlindungi (tanpa login diarahkan ke halaman login)') }
            else { Say-Warn ($pth + ' memberi kode ' + $code + ' tanpa login. Seharusnya 302.') }
        }
        foreach ($asset in @('/assets/css/admin.css','/assets/js/admin.js')) {
            $code = Get-HttpStatus ($baseUrl + $asset)
            if ($code -eq 200) { Say-Ok ($asset + ' dapat dimuat') }
            else { Say-Warn ($asset + ' memberi kode ' + $code) }
        }
        Say-Info 'Uji di balik login (menu, tambah akun, audit, PIN) dilakukan manual, lihat daftar uji di chat.'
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
    Move-Bar $pct 100 'Fase 03 selesai'; $pct = 100
    Write-Host ''

    $changed = @($script:Changes | Where-Object { $_.Kind -eq 'DIUBAH' })
    $added   = @($script:Changes | Where-Object { $_.Kind -eq 'BARU' })

    if ($changed.Count -gt 0) {
        Write-Host '  FILE LAMA YANG DIUBAH:' -ForegroundColor Yellow
        foreach ($c in $changed) {
            Write-Host ('   ~ ' + $c.Rel) -ForegroundColor Yellow
            Write-Host ('       ' + $c.Note) -ForegroundColor Gray
        }
        Write-Host ''
    }
    if ($added.Count -gt 0) {
        Write-Host '  FILE BARU:' -ForegroundColor Green
        foreach ($c in $added) { Write-Host ('   + ' + $c.Rel) -ForegroundColor Green }
        Write-Host ''
    }

    Show-Box @(
        'FASE 03 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Super Admin  : menu Akun Pengguna dan Audit',
        'Kepala Sekolah: menu PIN Rahasia',
        '',
        'Password akun baru tampil SEKALI setelah akun dibuat.'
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
    Write-Typing '  Berikutnya: Fase 04 - Multi-Election dan Calon.' 'Cyan' 14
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
