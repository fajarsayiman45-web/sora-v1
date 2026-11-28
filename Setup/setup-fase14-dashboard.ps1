<#
.SYNOPSIS
    NESTA E-VOTING - Fase 14: Dashboard Modern Satu Layar (Super Admin, Panitia, Kepala Sekolah) + Menu Ikon

.DESCRIPTION
    1. Menu navigasi di bagian atas diganti IKON (nama tampil saat kursor diarahkan ke ikon).
       Di HP/tablet menu tetap berupa tombol hamburger dengan ikon + tulisan.
    2. Dashboard tiga peran dibuat ulang: kartu statistik berikon, kartu menu besar berwarna,
       panel "Pemilihan terkini", dan panel pendamping (aktivitas terbaru / alur kerja).
    3. Dashboard muat dalam SATU layar penuh: tidak ada geser atas-bawah maupun kiri-kanan
       (di layar komputer/laptop; di HP tetap boleh digeser agar semua isi terbaca).

    TIDAK ADA perubahan database dan TIDAK ADA perubahan rute.
    File lama yang diganti dicadangkan dulu ke storage\cache\backup-fase14-...
    Aman dijalankan berulang kali.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\setup-fase14-dashboard.ps1 -PhpPath "C:\laragon\bin\php\php-8.3.37-Win32-vs16-x64\php.exe" -MysqlPath "C:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe"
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
try { $Host.UI.RawUI.WindowTitle = 'NESTA E-VOTING - Fase 14' } catch {}

$ProjectRoot = Join-Path $BasePath $ProjectName
$TotalSteps  = 6
$MARK_RE     = 'NESTA-FASE(0[2-9]|1[0-4])'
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
        $script:BackupDir = Join-Path $ProjectRoot ('storage\cache\backup-fase14-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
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

# =====================================================================
#  ISI FILE
# =====================================================================

$F_Icon = @'
<?php
// NESTA-FASE14
declare(strict_types=1);

namespace App\Helpers;

/** Kumpulan ikon garis (SVG ditanam langsung, tanpa internet). Pemakaian: Icon::svg('home', 22) */
final class Icon
{
    private const PATHS = [
        'home'       => '<path d="M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><polyline points="9 22 9 12 15 12 15 22"/>',
        'check'      => '<polyline points="9 11 12 14 22 4"/><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/>',
        'users'      => '<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
        'user-check' => '<path d="M16 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="8.5" cy="7" r="4"/><polyline points="17 11 19 13 23 9"/>',
        'clock'      => '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
        'monitor'    => '<rect x="2" y="3" width="20" height="14" rx="2" ry="2"/><line x1="8" y1="21" x2="16" y2="21"/><line x1="12" y1="17" x2="12" y2="21"/>',
        'clipboard'  => '<path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><rect x="8" y="2" width="8" height="4" rx="1" ry="1"/>',
        'file'       => '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="16" y1="13" x2="8" y2="13"/><line x1="16" y1="17" x2="8" y2="17"/>',
        'database'   => '<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M21 12c0 1.66-4 3-9 3s-9-1.34-9-3"/><path d="M3 5v14c0 1.66 4 3 9 3s9-1.34 9-3V5"/>',
        'server'     => '<rect x="2" y="2" width="20" height="8" rx="2" ry="2"/><rect x="2" y="14" width="20" height="8" rx="2" ry="2"/><line x1="6" y1="6" x2="6.01" y2="6"/><line x1="6" y1="18" x2="6.01" y2="18"/>',
        'droplet'    => '<path d="M12 2.69l5.66 5.66a8 8 0 1 1-11.31 0z"/>',
        'image'      => '<rect x="3" y="3" width="18" height="18" rx="2" ry="2"/><circle cx="8.5" cy="8.5" r="1.5"/><polyline points="21 15 16 10 5 21"/>',
        'lock'       => '<rect x="3" y="11" width="18" height="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
        'key'        => '<path d="M21 2l-2 2m-7.61 7.61a5.5 5.5 0 1 1-7.778 7.778 5.5 5.5 0 0 1 7.777-7.777zm0 0L15.5 7.5m0 0l3 3L22 7l-3-3m-3.5 3.5L19 4"/>',
        'award'      => '<circle cx="12" cy="8" r="7"/><polyline points="8.21 13.89 7 23 12 20 17 23 15.79 13.88"/>',
        'activity'   => '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
        'grid'       => '<rect x="3" y="3" width="7" height="7"/><rect x="14" y="3" width="7" height="7"/><rect x="14" y="14" width="7" height="7"/><rect x="3" y="14" width="7" height="7"/>',
        'alert'      => '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>',
        'logout'     => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" y1="12" x2="9" y2="12"/>',
        'chevron'    => '<polyline points="9 18 15 12 9 6"/>',
    ];

    public static function svg(string $name, int $size = 22): string
    {
        $p = self::PATHS[$name] ?? self::PATHS['grid'];
        $s = max(8, $size);
        return '<svg class="ico" xmlns="http://www.w3.org/2000/svg" width="' . $s . '" height="' . $s
            . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">'
            . $p . '</svg>';
    }
}
'@

$V_LayoutMain = @'
<?php // NESTA-FASE14
$authUser     = auth_user();
$flashError   = flash('error');
$flashSuccess = flash('success');
$flashCred    = flash('credential');
$role         = $authUser['role'] ?? '';
$path         = \App\Helpers\Router::$currentPath;
$isDash       = $path === '/dashboard';
$I = static fn(string $n, int $s = 22): string => \App\Helpers\Icon::svg($n, $s);

// [alamat, nama (tampil saat kursor di atas ikon), ikon, peran yang boleh melihat]
$navItems = [
    ['/dashboard',       'Dashboard',            'home',       ['super_admin', 'admin', 'kepala_sekolah']],
    ['/elections',       'Pemilihan',            'check',      ['super_admin', 'admin']],
    ['/voters',          'Pemilih',              'users',      ['super_admin', 'admin']],
    ['/pending',         'Belum Memilih',        'clock',      ['super_admin', 'admin']],
    ['/users',           'Akun Pengguna',        'user-check', ['super_admin']],
    ['/audit',           'Audit',                'clipboard',  ['super_admin']],
    ['/reports',         'Laporan',              'file',       ['super_admin', 'admin', 'kepala_sekolah']],
    ['/backup',          'Backup',               'database',   ['super_admin']],
    ['/system',          'Sistem',               'server',     ['super_admin']],
    ['/appearance',      'Tampilan',             'droplet',    ['super_admin']],
    ['/backgrounds',     'Latar Halaman',        'image',      ['super_admin']],
    ['/pin',             'PIN Rahasia',          'lock',       ['kepala_sekolah']],
    ['/board',           'Dashboard Pemilihan',  'monitor',    ['kepala_sekolah']],
    ['/ceremony',        'Pembukaan Hasil',      'award',      ['kepala_sekolah']],
    ['/password/change', 'Ganti Password',       'key',        ['super_admin', 'admin', 'kepala_sekolah']],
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
<?php // NESTA-FASE14
$role   = (string) $user['role'];
$u      = $stats['users'];
$elec   = $stats['elections'];
$elTotal  = array_sum($elec);
$elActive = (int) ($elec['active'] ?? 0);
$elClosed = (int) ($elec['closed'] ?? 0);
$ic = static fn(string $n, int $s = 22): string => \App\Helpers\Icon::svg($n, $s);

$hari  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
$bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
$tanggal = $hari[(int) date('w')] . ', ' . date('j') . ' ' . $bulan[(int) date('n') - 1] . ' ' . date('Y');

// Kartu angka: [ikon, nilai, judul, penjelasan singkat, warna, alamat (null = tidak bisa diklik)]
$statsRow = [
    'super_admin' => [
        ['users',      (string) ($u['admin'] ?? 0),          'Admin / Panitia',  'Akun panitia yang aktif',                   'blue',    null],
        ['user-check', (string) ($u['kepala_sekolah'] ?? 0), 'Kepala Sekolah',   'Akun Kepala Sekolah yang aktif',            'violet',  null],
        ['check',      (string) $elTotal,                    'Total pemilihan',  'Semua pemilihan yang pernah dibuat',        'teal',    null],
        ['alert',      (string) $stats['failed24'],          'Gagal login (24 jam)', 'Percobaan masuk yang gagal. Makin banyak, makin perlu dicek', ((int) $stats['failed24'] > 0 ? 'amber' : 'emerald'), null],
    ],
    'admin' => [
        ['check',    (string) $elTotal,           'Total pemilihan',     'Semua pemilihan yang pernah dibuat',  'teal',    null],
        ['activity', (string) $elActive,          'Sedang berlangsung',  'Pemilih bisa memilih saat ini',       'emerald', null],
        ['users',    (string) $stats['voters'],   'Pemilih terdaftar',   'Siswa aktif di data pemilih',         'blue',    null],
    ],
    'kepala_sekolah' => [
        ['lock',     $stats['has_pin'] ? 'Sudah' : 'Belum', 'PIN rahasia', $stats['has_pin'] ? 'PIN siap dipakai membuka hasil' : 'Klik untuk membuat PIN', $stats['has_pin'] ? 'emerald' : 'amber', $stats['has_pin'] ? null : '/pin'],
        ['activity', (string) $elActive,          'Sedang berlangsung',  'Pemilih sedang memberikan suara',     'blue',    null],
        ['award',    (string) $elClosed,          'Siap dibuka',         'Sudah ditutup, hasil menunggu Anda',  'rose',    null],
        ['check',    (string) $elTotal,           'Total pemilihan',     'Semua pemilihan yang pernah dibuat',  'teal',    null],
    ],
];

// Kartu menu: [ikon, judul, penjelasan, alamat, warna]
$menus = [
    'super_admin' => [
        ['check',      'Pemilihan',      'Buat pemilihan baru, atur kategori dan calon di surat suara.',  '/elections',   'blue'],
        ['user-check', 'Akun Pengguna',  'Tambah akun panitia dan Kepala Sekolah, reset password.',       '/users',       'violet'],
        ['clipboard',  'Audit',          'Lihat siapa melakukan apa di sistem (login, perubahan, dll).',  '/audit',       'amber'],
        ['file',       'Laporan',        'Unduh laporan partisipasi dan hasil dalam PDF atau Excel.',     '/reports',     'teal'],
        ['database',   'Backup',         'Salin data ke berkas cadangan agar aman bila ada masalah.',     '/backup',      'emerald'],
        ['server',     'Sistem',         'Cek kesiapan sebelum website dibuka untuk umum.',               '/system',      'rose'],
        ['droplet',    'Tampilan',       'Atur logo, tagline, tema warna, dan identitas sekolah.',        '/appearance',  'orange'],
        ['image',      'Latar Halaman',  'Ganti gambar latar tiap halaman (komputer dan HP).',            '/backgrounds', 'indigo'],
    ],
    'admin' => [
        ['check',    'Pemilihan dan Calon', 'Buat pemilihan, kategori, dan calon di surat suara.',        '/elections', 'blue'],
        ['grid',     'Pemilih dan QR',      'Data siswa pemilih dan cetak kartu QR untuk login.',          '/voters',    'violet'],
        ['activity', 'Monitoring',          'Pantau partisipasi langsung. Buka pemilihan lalu klik Monitoring.', '/elections', 'emerald'],
        ['clock',    'Belum Memilih',       'Lihat siapa yang belum memakai hak pilihnya.',                '/pending',   'amber'],
        ['file',     'Laporan',             'Unduh laporan partisipasi dan hasil (PDF, Excel).',           '/reports',   'teal'],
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
$cols  = $n <= 4 ? 'c2' : ($n <= 6 ? 'c3' : 'c4');

// Pemilihan terkini (dari Fase 12). Jika gagal dibaca, panel menampilkan keterangan kosong.
$live = [];
try {
    $live = \App\Services\PendingService::overview();
    usort($live, static fn($a, $b) => (int) ($b['status'] === 'active') <=> (int) ($a['status'] === 'active'));
    $live = array_slice($live, 0, 3);
} catch (\Throwable $ex) {
    $live = [];
}
$elBase = $role === 'kepala_sekolah' ? '/board/' : '/elections/';

$steps = [
    'admin' => [
        ['Siapkan calon',       'Buat pemilihan, kategori, dan calon di surat suara.'],
        ['Daftarkan pemilih',   'Tambah pemilih ke pemilihan lalu cetak kartu QR.'],
        ['Jadwalkan dan mulai', 'Jika daftar periksa sudah hijau, jadwalkan lalu mulai.'],
        ['Pantau dan tutup',    'Lihat partisipasi, ingatkan yang belum memilih, lalu tutup.'],
    ],
    'kepala_sekolah' => [
        ['Buat PIN rahasia',        'Hanya Anda yang mengetahui PIN ini.'],
        ['Tunggu pemilihan ditutup', 'Panitia menutup pemilihan setelah waktunya habis.'],
        ['Buka hasil',              'Masukkan PIN, lalu tunggu scan dan hitung mundur.'],
        ['Unduh laporan',           'Simpan hasil resmi dalam PDF atau Excel.'],
    ],
];
?>
<div class="dash">

  <section class="dash-head">
    <div>
      <h1 class="dash-title">Selamat datang, <span class="grad"><?= e($user['name']) ?></span></h1>
      <div class="dash-sub">
        <span class="badge badge-role"><?= e(\App\Services\AuthService::roleLabel($role)) ?></span>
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
</div>
'@

$A_DashCss = @'
/* NESTA-FASE14 - dashboard satu layar dan menu ikon. Tanpa style="" di HTML karena diblokir CSP. */
html { overflow-x: hidden; }
.ico { display: block; flex: 0 0 auto; }

/* ---------- Warna kartu ---------- */
.tone-blue    { --c1: #38bdf8; --c2: #2563eb; }
.tone-violet  { --c1: #a78bfa; --c2: #7c3aed; }
.tone-teal    { --c1: #2dd4bf; --c2: #0d9488; }
.tone-emerald { --c1: #34d399; --c2: #059669; }
.tone-amber   { --c1: #fbbf24; --c2: #d97706; }
.tone-rose    { --c1: #fb7185; --c2: #e11d48; }
.tone-orange  { --c1: #fb923c; --c2: #ea580c; }
.tone-indigo  { --c1: #818cf8; --c2: #4f46e5; }

/* ---------- Menu ikon di bar atas ---------- */
.navbar-nesta .navbar-nav { gap: 4px; align-items: center; }
.nav-ico {
  position: relative; display: grid; place-items: center; width: 42px; height: 42px; padding: 0;
  border: 0; border-radius: 12px; background: transparent; color: #b6c1de; cursor: pointer;
  transition: background-color .15s ease, color .15s ease, transform .15s ease;
}
.nav-ico:hover, .nav-ico:focus-visible { background: rgba(255, 255, 255, .12); color: #fff; transform: translateY(-1px); outline: none; }
.nav-ico.active { color: #fff; background: linear-gradient(135deg, #2563eb, #7c3aed); box-shadow: 0 6px 16px rgba(79, 70, 229, .45); }
.nav-ico::after {
  content: attr(data-tip); position: absolute; top: calc(100% + 10px); left: 50%; transform: translateX(-50%) translateY(-4px);
  padding: 5px 10px; border-radius: 8px; white-space: nowrap; font-size: .75rem; font-weight: 600; color: #fff;
  background: rgba(5, 8, 22, .95); border: 1px solid rgba(255, 255, 255, .18); box-shadow: 0 8px 20px rgba(0, 0, 0, .45);
  opacity: 0; pointer-events: none; z-index: 60; transition: opacity .15s ease, transform .15s ease;
}
.nav-ico:hover::after, .nav-ico:focus-visible::after { opacity: 1; transform: translateX(-50%) translateY(0); }
.nav-ico-btn:hover { background: rgba(248, 113, 113, .22); color: #fecaca; }
.nav-user { margin-left: 8px; }
.user-avatar {
  width: 38px; height: 38px; display: grid; place-items: center; border-radius: 50%; font-weight: 800; color: #fff;
  background: linear-gradient(135deg, #38bdf8, #a78bfa); box-shadow: 0 0 0 2px rgba(255, 255, 255, .25);
}
.user-meta { flex-direction: column; line-height: 1.2; }
.user-name { font-size: .85rem; font-weight: 600; color: #e8ecf7; }

@media (max-width: 1199.98px) {
  .navbar-nesta .navbar-nav { align-items: stretch; gap: 2px; }
  .nav-ico { display: flex; align-items: center; justify-content: flex-start; gap: 12px; width: 100%; height: auto; padding: 10px 12px; }
  .nav-ico::after { display: none; }
  .nav-label { font-weight: 600; }
  .nav-user { margin: 10px 0 6px; }
}

/* ---------- Dashboard satu layar ---------- */
body.dash-fit { height: 100vh; height: 100dvh; overflow: hidden; }
.dash-fit .app-foot { flex: 0 0 auto; padding: 4px 12px 7px; font-size: .72rem; }
.dash-main { flex: 1 1 0; min-height: 0; width: 100%; display: flex; flex-direction: column; padding: 14px 24px 2px; }
.dash-main .alert, .dash-main .credential-box { flex: 0 0 auto; margin-bottom: 10px; padding: 8px 14px; }
.dash { flex: 1 1 0; min-height: 0; display: flex; flex-direction: column; gap: 14px; }

.dash-head { flex: 0 0 auto; display: flex; align-items: center; justify-content: space-between; gap: 16px; }
.dash-title { margin: 0; font-size: clamp(1.3rem, 2.3vw, 2rem); font-weight: 800; letter-spacing: -.01em; color: #fff; }
.dash-title .grad { background: linear-gradient(90deg, #7dd3fc, #c4b5fd); -webkit-background-clip: text; background-clip: text; color: transparent; }
.dash-sub { display: flex; flex-wrap: wrap; align-items: center; gap: 10px; margin-top: 4px; color: #aab6d3; font-size: .9rem; }

/* Kartu angka */
.dash-stats { flex: 0 0 auto; display: grid; gap: 14px; grid-template-columns: repeat(auto-fit, minmax(210px, 1fr)); }
.stat-card {
  display: flex; align-items: center; gap: 14px; padding: 14px 18px; border-radius: 20px;
  color: inherit; text-decoration: none; position: relative; overflow: hidden;
}
a.stat-card:hover { border-color: var(--c1); transform: translateY(-2px); }
.stat-card::after {
  content: ''; position: absolute; left: 0; top: 18%; bottom: 18%; width: 4px; border-radius: 0 4px 4px 0;
  background: linear-gradient(var(--c1), var(--c2));
}
.stat-ico {
  flex: 0 0 auto; width: 48px; height: 48px; display: grid; place-items: center; border-radius: 14px; color: #fff;
  background: linear-gradient(135deg, var(--c1), var(--c2)); box-shadow: 0 8px 18px rgba(0, 0, 0, .3);
}
.stat-txt { min-width: 0; display: flex; flex-direction: column; }
.stat-value { font-size: 1.9rem; font-weight: 800; line-height: 1.05; color: #fff; }
.stat-label { font-size: .85rem; font-weight: 700; color: #e2e8f0; }
.stat-hint { font-size: .72rem; line-height: 1.3; color: #94a3b8; }

/* Bagian utama: kartu menu + panel samping */
.dash-body { flex: 1 1 0; min-height: 0; display: grid; gap: 14px; grid-template-columns: minmax(0, 1fr) 340px; }
.dash-tiles { min-height: 0; min-width: 0; display: grid; gap: 14px; grid-auto-rows: minmax(0, 1fr); }
.dash-tiles.c2 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.dash-tiles.c3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }
.dash-tiles.c4 { grid-template-columns: repeat(4, minmax(0, 1fr)); }
.dash-tiles.c3 .tile:last-child:nth-child(3n + 2) { grid-column: span 2; }

.tile {
  position: relative; display: flex; flex-direction: column; min-height: 0; min-width: 0; overflow: hidden;
  padding: 18px 20px; border-radius: 24px; color: inherit; text-decoration: none;
  background: linear-gradient(150deg, rgba(255, 255, 255, .10), rgba(255, 255, 255, .03));
  border: 1px solid rgba(255, 255, 255, .14); box-shadow: 0 14px 34px rgba(0, 0, 0, .32);
  -webkit-backdrop-filter: blur(12px); backdrop-filter: blur(12px);
  transition: transform .22s ease, border-color .22s ease, box-shadow .22s ease;
}
.tile::before {
  content: ''; position: absolute; right: -50px; top: -50px; width: 200px; height: 200px; border-radius: 50%;
  background: radial-gradient(circle, var(--c1), transparent 70%); opacity: .2; transition: opacity .25s ease;
}
.tile > * { position: relative; }
.tile:hover, .tile:focus-visible {
  transform: translateY(-5px); border-color: var(--c1); outline: none;
  box-shadow: 0 22px 46px rgba(0, 0, 0, .42), 0 0 0 1px var(--c1);
}
.tile:hover::before { opacity: .38; }
.tile-top { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: auto; }
.tile-ico {
  width: clamp(48px, 7vh, 66px); height: clamp(48px, 7vh, 66px); display: grid; place-items: center; border-radius: 18px; color: #fff;
  background: linear-gradient(135deg, var(--c1), var(--c2)); box-shadow: 0 10px 24px rgba(0, 0, 0, .38);
}
.tile-go {
  width: 32px; height: 32px; display: grid; place-items: center; border-radius: 50%; color: #cbd5e1;
  background: rgba(255, 255, 255, .08); transition: transform .2s ease, background-color .2s ease, color .2s ease;
}
.tile:hover .tile-go { transform: translateX(4px); background: var(--c1); color: #04101f; }
.tile-title { margin: 12px 0 4px; font-size: clamp(1.05rem, 1.7vw, 1.35rem); font-weight: 800; color: #fff; }
.tile-desc { margin: 0; font-size: .85rem; line-height: 1.45; color: #b3bfd9; }

/* Panel samping */
.dash-side { min-height: 0; display: flex; flex-direction: column; gap: 14px; }
.side-card { padding: 14px 18px; border-radius: 22px; min-height: 0; overflow: hidden; }
.side-grow { flex: 1 1 0; }
.side-title { display: flex; align-items: center; gap: 8px; margin-bottom: 8px; font-size: .74rem; font-weight: 700; letter-spacing: .14em; text-transform: uppercase; color: #8fa0c4; }
.side-link { margin-left: auto; font-size: .72rem; letter-spacing: 0; text-transform: none; color: #7dd3fc; text-decoration: none; }
.side-empty { margin: 4px 0; font-size: .85rem; color: #94a3b8; }

.el-item { display: block; padding: 9px 0; text-decoration: none; color: inherit; border-top: 1px solid rgba(255, 255, 255, .08); }
.el-item:first-of-type { border-top: 0; }
.el-item:hover .el-name { color: #7dd3fc; }
.el-row { display: flex; justify-content: space-between; align-items: center; gap: 8px; margin-bottom: 6px; }
.el-name { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-weight: 600; font-size: .9rem; color: #fff; }
.el-meta { display: block; margin-top: 4px; font-size: .72rem; color: #94a3b8; }
progress.pg {
  display: block; width: 100%; height: 8px; border: 0; border-radius: 99px; overflow: hidden;
  background: rgba(255, 255, 255, .12); appearance: none; -webkit-appearance: none;
}
progress.pg::-webkit-progress-bar { background: rgba(255, 255, 255, .12); }
progress.pg::-webkit-progress-value { background: linear-gradient(90deg, #38bdf8, #34d399); border-radius: 99px; }
progress.pg::-moz-progress-bar { background: #34d399; border-radius: 99px; }

.act-item { padding: 8px 0; border-top: 1px solid rgba(255, 255, 255, .08); }
.act-item:first-of-type { border-top: 0; }
.act-row { display: flex; justify-content: space-between; align-items: center; gap: 8px; }
.act-time { font-size: .7rem; color: #7f8bab; }
.act-desc { margin-top: 3px; font-size: .78rem; color: #aab6d3; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.act-desc strong { color: #e2e8f0; }

.steps { counter-reset: st; list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px; }
.steps li { position: relative; display: flex; flex-direction: column; padding-left: 38px; min-height: 30px; }
.steps li::before {
  counter-increment: st; content: counter(st); position: absolute; left: 0; top: 0; width: 28px; height: 28px; display: grid; place-items: center;
  border-radius: 50%; font-size: .8rem; font-weight: 800; color: #fff; background: linear-gradient(135deg, #38bdf8, #7c3aed);
}
.steps strong { font-size: .88rem; color: #fff; }
.steps span { font-size: .75rem; line-height: 1.35; color: #94a3b8; }

/* ---------- Penyesuaian ukuran layar ---------- */
@media (max-height: 880px) {
  .side-card .el-item:nth-of-type(n + 3) { display: none; }
  .act-item:nth-of-type(n + 3) { display: none; }
  .stat-hint { display: none; }
}
@media (max-height: 760px) {
  .tile-desc, .dash-date { display: none; }
  .dash-side .steps span { display: none; }
  .dash-main { padding-top: 8px; }
  .dash, .dash-body, .dash-tiles, .dash-stats { gap: 10px; }
}
@media (max-width: 1399.98px) { .dash-body { grid-template-columns: minmax(0, 1fr) 300px; } .dash-tiles.c4 { grid-template-columns: repeat(4, minmax(0, 1fr)); } }
@media (max-width: 1199.98px) {
  .dash-body { grid-template-columns: minmax(0, 1fr); }
  .dash-side { display: none; }
  .dash-tiles.c3 { grid-template-columns: repeat(3, minmax(0, 1fr)); }
}
/* HP: layar sempit tidak muat tanpa geser, jadi boleh digeser ke bawah agar semua terbaca */
@media (max-width: 767.98px) {
  body.dash-fit { height: auto; overflow: auto; }
  .dash-main { padding: 12px 14px; }
  .dash-body, .dash-tiles { min-height: auto; }
  .dash-tiles.c2, .dash-tiles.c3, .dash-tiles.c4 { grid-template-columns: repeat(2, minmax(0, 1fr)); grid-auto-rows: auto; }
  .dash-tiles.c3 .tile:last-child:nth-child(3n + 2) { grid-column: auto; }
  .tile { min-height: 170px; }
  .tile-desc { display: block; }
  .dash-stats { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (prefers-reduced-motion: reduce) {
  .tile, .nav-ico, .tile-go, .tile::before { transition: none; }
  .tile:hover, .nav-ico:hover { transform: none; }
}
'@

# =====================================================================
#  PROGRAM UTAMA
# =====================================================================
try {
    Write-Host ''
    Write-Host '    NESTA E-VOTING  |  FASE 14  |  Dashboard Modern Satu Layar dan Menu Ikon' -ForegroundColor Cyan
    Write-Host ('    ' + ('=' * 72)) -ForegroundColor DarkGray
    Write-Host ('  Lokasi project : ' + $ProjectRoot) -ForegroundColor Gray

    # ---------------- 1 ----------------
    Show-Step 1 'Memeriksa project dan hasil fase sebelumnya'
    if (-not (Test-Path (Join-Path $ProjectRoot 'bootstrap\app.php'))) { throw ('Project NESTA belum ada di ' + $ProjectRoot) }
    Say-Ok 'Folder project ditemukan'
    foreach ($need in @('app\Services\BrandService.php','app\Services\PendingService.php','app\Services\StatsService.php','app\Models\AuditLog.php','app\Models\Election.php','app\Views\layouts\main.php','app\Views\dashboard\index.php','public\assets\css\admin.css','public\assets\css\elections.css','routes\web.php','.env')) {
        if (Test-Path (Join-Path $ProjectRoot $need)) { Say-Ok ($need + ' ada') }
        else { Say-Fail ($need + ' tidak ditemukan.'); throw ('File hilang: ' + $need) }
    }
    $routesNow = [System.IO.File]::ReadAllText((Join-Path $ProjectRoot 'routes\web.php'))
    foreach ($r in @("'/pending'", "'/board'", "'/backgrounds'", "'/appearance'")) {
        if ($routesNow -notmatch [regex]::Escape($r)) { Say-Warn ('Rute ' + $r + ' tidak ditemukan di routes/web.php. Kartu/ikon menu itu akan menuju halaman 404. Pastikan fase terkait sudah dijalankan.') }
    }
    $php = if ($PhpPath -and (Test-Path $PhpPath)) { $PhpPath } else { Find-Tool 'php' @('C:\laragon\bin\php\php-*\php.exe') }
    if ($php) { Say-Info ('PHP : ' + $php) } else { Say-Warn 'PHP tidak ditemukan; pemeriksaan sintaks dilewati.' }

    # ---------------- 2 ----------------
    Show-Step 2 'Menyiapkan folder (tanpa perubahan database dan rute)'
    foreach ($d in @('app/Helpers','app/Views/layouts','app/Views/dashboard','public/assets/css')) {
        $p = Join-Path $ProjectRoot ($d -replace '/', '\')
        if (-not (Test-Path $p)) { New-Item -ItemType Directory -Path $p -Force | Out-Null; Say-Ok ('Folder baru: ' + $d) }
        else { Say-Info ('Folder sudah ada: ' + $d) }
    }

    # ---------------- 3 ----------------
    Show-Step 3 'Menulis file'
    Write-Full 'app/Helpers/Icon.php'               $F_Icon        'Kumpulan ikon SVG (home, users, lock, dll) yang dipakai menu dan dashboard'
    Write-Full 'app/Views/layouts/main.php'          $V_LayoutMain  'Menu atas diganti ikon (nama tampil saat kursor diarahkan), dashboard dikunci satu layar'
    Write-Full 'app/Views/dashboard/index.php'       $V_Dashboard   'Dashboard 3 peran dibuat ulang: kartu angka, kartu menu berikon, panel pemilihan terkini, aktivitas / alur kerja'
    Write-Full 'public/assets/css/dash.css'          $A_DashCss     'Gaya menu ikon, dashboard satu layar, kartu berwarna, panel samping'
    if ($script:BackupDir) { Say-Info ('File lama dicadangkan di: ' + $script:BackupDir) }

    # ---------------- 4 ----------------
    Show-Step 4 'Memeriksa sintaks kode PHP'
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
    }

    # ---------------- 5 ----------------
    Show-Step 5 'Uji cepat lewat Apache'
    $baseUrl = $null
    $candidates = @(('http://localhost/' + $ProjectName + '/public'), ('http://' + $ProjectName + '.test'))
    foreach ($u in $candidates) { if ((Get-HttpStatus ($u + '/login')) -eq 200) { $baseUrl = $u; break } }
    if ($baseUrl) {
        Say-Ok ('Halaman login tampil normal: ' + $baseUrl + '/login')
        $c = Get-HttpStatus ($baseUrl + '/dashboard')
        if ($c -eq 302 -or $c -eq 301) { Say-Ok '/dashboard terlindungi (tanpa login diarahkan ke login)' } else { Say-Warn ('/dashboard memberi kode ' + $c + ' tanpa login. Seharusnya 302.') }
        $c = Get-HttpStatus ($baseUrl + '/assets/css/dash.css')
        if ($c -eq 200) { Say-Ok '/assets/css/dash.css dapat dimuat' } else { Say-Warn ('/assets/css/dash.css memberi kode ' + $c) }
        Say-Info 'Tampilan dashboard diuji manual: login sebagai Super Admin, Panitia, dan Kepala Sekolah.'
    }
    else {
        Say-Warn 'Halaman login belum bisa diuji otomatis. Pastikan Apache menyala (Start All), lalu buka alamat login manual.'
        $baseUrl = $candidates[0]
    }

    # ---------------- 6 ----------------
    Show-Step 6 'Ringkasan perubahan'
    foreach ($grp in @(@('DIGANTI','FILE LAMA YANG DIGANTI UTUH:','Yellow','~'), @('BARU','FILE BARU:','Green','+'))) {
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
        'FASE 14 SELESAI',
        '',
        ('Halaman login : ' + $baseUrl + '/login'),
        '',
        'Menu atas kini berupa IKON. Arahkan kursor untuk melihat namanya.',
        'Dashboard Super Admin, Panitia, dan Kepala Sekolah muat satu layar.',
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
