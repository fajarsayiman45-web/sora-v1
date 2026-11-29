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
    [$isPanitia ? '/monitoring' : '/dashboard', $isPanitia ? 'Monitoring' : 'Dashboard', $isPanitia ? 'activity' : 'home', ['super_admin', 'admin', 'kepala_sekolah']],
    ['/active-election', 'Lihat Pemilihan Berlangsung', 'eye', ['admin']],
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
    ['/banners',         'Banner Pemilihan',     'image',      ['super_admin']],
    ['/arena-pengaturan', 'Arena Perhitungan',   'activity',   ['super_admin']],
    ['/ekskul-tema',     'Tema Ekskul',          'palette',    ['super_admin']],
    ['/minutes-setting', 'Berita Acara',         'file',       ['super_admin']],   // NESTA-FASE37
    ['/reset',           'Reset Pemilihan',      'alert',      ['super_admin']],
    ['/kelola-pemilihan', 'Kelola Pemilihan',    'refresh',    ['super_admin']],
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
<title><?= e($title ?? \App\Services\BrandService::APP_NAME) ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/admin.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/elections.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/dash.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/live.css')) ?>?v=30" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
<link href="<?= e(url('/assets/css/fase32.css')) ?>?v=32" rel="stylesheet">
<link href="<?= e(url('/assets/css/mobile-fix.css')) ?>?v=2" rel="stylesheet">
</head>
<body class="app-body<?= $isDash ? ' dash-fit' : '' ?><?= $isPanitia ? ' panitia-no-auto-refresh' : '' ?>">
<nav class="navbar navbar-expand-xl navbar-nesta">
  <div class="container-fluid px-3 px-xl-4">
    <a class="navbar-brand fw-bold" href="<?= e(url('/dashboard')) ?>">
      <?= \App\Services\BrandService::identity('nav') ?>
    </a>
    <button class="navbar-toggler" type="button" data-bs-toggle="collapse" data-bs-target="#mainNav" aria-controls="mainNav" aria-expanded="false" aria-label="Menu">
      <span class="navbar-toggler-icon"></span>
    </button>
    <div class="collapse navbar-collapse" id="mainNav">
      <ul class="navbar-nav me-auto mb-2 mb-xl-0">
        <?php
        // NESTA-FASE32: menu dikelompokkan. Kelompok yang hanya punya 1 item tampil sebagai ikon biasa.
        $nGroups = [
            'Pemilihan'  => ['/elections', '/voters', '/pending', '/board', '/ceremony', '/reports', '/reset', '/arena-demo'],
            'Pengguna'   => ['/users', '/login-reset', '/audit', '/pin', '/password/change'],
            'Pengaturan' => ['/appearance', '/backgrounds', '/ekskul-tema', '/minutes-setting', '/banners', '/system', '/backup'],
        ];
        $nIcons = ['Pemilihan' => 'check', 'Pengguna' => 'users', 'Pengaturan' => 'server'];
        $nOwner = [];
        foreach ($nGroups as $gName => $gUrls) { foreach ($gUrls as $gUrl) { $nOwner[$gUrl] = $gName; } }
        $nBuckets = [];
        foreach ($navItems as $n) {
            if (!in_array($role, $n[3], true)) { continue; }
            $isMonitoringPage = $isPanitia && $n[0] === '/monitoring' && (bool) preg_match('#^/elections/\d+/monitor$#', $path);
            $act = ($path === $n[0]) || ($n[0] !== '/dashboard' && str_starts_with($path, $n[0] . '/')) || $isMonitoringPage;
            $g   = $nOwner[$n[0]] ?? '';
            $key = $g !== '' ? 'g:' . $g : 'i:' . $n[0];
            $nBuckets[$key]['g'] = $g;
            $nBuckets[$key]['items'][] = ['u' => $n[0], 'l' => $n[1], 'i' => $n[2], 'a' => $act];
        }
        ?>
        <?php foreach ($nBuckets as $bk): ?>
          <?php if ($bk['g'] === '' || count($bk['items']) === 1): ?>
            <?php $it = $bk['items'][0]; ?>
            <li class="nav-item">
              <a class="nav-link nav-ico<?= $it['a'] ? ' active' : '' ?>"<?= $it['a'] ? ' aria-current="page"' : '' ?>
                 href="<?= e(url($it['u'])) ?>" data-tip="<?= e($it['l']) ?>" aria-label="<?= e($it['l']) ?>">
                <?= $I($it['i'], 22) ?><span class="nav-label d-xl-none"><?= e($it['l']) ?></span>
              </a>
            </li>
          <?php else: ?>
            <?php $gAct = false; foreach ($bk['items'] as $it) { if ($it['a']) { $gAct = true; } } ?>
            <li class="nav-item dropdown">
              <button type="button" class="nav-link nav-ico nav-grp-toggle<?= $gAct ? ' active' : '' ?>" data-bs-toggle="dropdown" aria-expanded="false">
                <?= $I($nIcons[$bk['g']] ?? 'grid', 20) ?><span class="nav-label"><?= e($bk['g']) ?></span><span class="nav-caret"><?= $I('chevron', 14) ?></span>
              </button>
              <ul class="dropdown-menu nav-grp-menu">
                <?php foreach ($bk['items'] as $it): ?>
                  <li>
                    <a class="dropdown-item<?= $it['a'] ? ' active' : '' ?>" href="<?= e(url($it['u'])) ?>">
                      <?= $I($it['i'], 18) ?><span><?= e($it['l']) ?></span>
                    </a>
                  </li>
                <?php endforeach; ?>
              </ul>
            </li>
          <?php endif; ?>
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