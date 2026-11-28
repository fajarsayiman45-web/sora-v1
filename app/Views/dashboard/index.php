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
        ['palette',    'Tema Ekskul',    'Pilih tema warna sesuai ekstrakurikuler (16 pilihan).',          '/ekskul-tema', 'violet'],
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