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
<title>꠹оᏒ⩜ - Status Instalasi</title>
<link rel="icon" type="image/png" href="assets/images/sora.png">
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
  <h1>꠹оᏒ⩜</h1>
  <p class="sub">Sistem Organisasi Representasi Aspirasi</p>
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