<?php // NESTA-FASE40 - dashboard sebagai halaman pengenalan SORA (semua akun)
$role      = (string) $user['role'];
$u         = $stats['users'];
$elec      = $stats['elections'];
$elTotal   = array_sum($elec);
$elActive  = (int) ($elec['active'] ?? 0);
$elClosed  = (int) ($elec['closed'] ?? 0);
$isPanitia = $role === 'admin';
$ic = static fn(string $n, int $s = 22): string => \App\Helpers\Icon::svg($n, $s);
$fmt = static fn(string $dt): string => date('d/m/Y H:i', strtotime($dt));
$hasLogo = is_file(base_path('public/assets/images/sora-logo.png'));

$hari  = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
$bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
$tanggal = $hari[(int) date('w')] . ', ' . date('j') . ' ' . $bulan[(int) date('n') - 1] . ' ' . date('Y');

// ---- Pemilihan berlangsung (Panitia, dengan tombol aksi) ----
$liveRows = [];
if ($isPanitia) {
    try {
        foreach (\App\Models\Election::all() as $er) {
            if ((string) $er['status'] !== 'active') { continue; }
            $eid = (int) $er['id'];
            $sm  = \App\Services\PendingService::summary($eid);
            $liveRows[] = [
                'id' => $eid, 'code' => (string) $er['election_code'], 'name' => \App\Models\Election::displayName($er),
                'status' => (string) $er['status'], 'start' => (string) $er['start_at'], 'end' => (string) $er['end_at'],
                'active' => (int) $sm['active'], 'voted' => (int) $sm['voted'], 'pending' => (int) $sm['pending'], 'pct' => (float) $sm['pct'],
            ];
        }
    } catch (\Throwable $ex) { $liveRows = []; }
}
$sumActive  = (int) array_sum(array_column($liveRows, 'active'));
$sumVoted   = (int) array_sum(array_column($liveRows, 'voted'));
$sumPending = (int) array_sum(array_column($liveRows, 'pending'));
$sumPct     = $sumActive > 0 ? round($sumVoted / $sumActive * 100, 1) : 0.0;

// ---- Pemilihan terkini (Super Admin dan Kepala Sekolah) ----
$recent = [];
if (!$isPanitia) {
    try {
        $recent = \App\Services\PendingService::overview();
        usort($recent, static fn($a, $b) => (int) ($b['status'] === 'active') <=> (int) ($a['status'] === 'active'));
        $recent = array_slice($recent, 0, 3);
    } catch (\Throwable $ex) { $recent = []; }
}
$elBase = $role === 'kepala_sekolah' ? '/board/' : '/elections/';

// Angka sekilas: [nilai, judul, alamat atau null]
$glance = [
    'super_admin' => [
        [(string) $elTotal, 'Pemilihan dibuat', null],
        [(string) $elActive, 'Sedang berlangsung', null],
        [(string) (($u['admin'] ?? 0) + ($u['kepala_sekolah'] ?? 0)), 'Akun panel aktif', null],
    ],
    'admin' => [
        [(string) count($liveRows), 'Pemilihan berlangsung', '#aktif'],
        [(string) $sumVoted . '/' . $sumActive, 'Sudah memilih', null],
        [(string) $sumPending, 'Belum memilih', '/pending'],
    ],
    'kepala_sekolah' => [
        [$stats['has_pin'] ? 'Siap' : 'Belum', 'PIN rahasia', $stats['has_pin'] ? null : '/pin'],
        [(string) $elActive, 'Sedang berlangsung', null],
        [(string) $elClosed, 'Menunggu dibuka', null],
    ],
];

$intro = [
    'super_admin'    => 'Anda mengatur seluruh sistem: pemilihan, akun, tampilan, dan keamanan.',
    'admin'          => 'Anda menjalankan pemilihan di lapangan: pemilih, kartu QR, dan pemantauan partisipasi.',
    'kepala_sekolah' => 'Anda memegang kunci hasil. Hasil hanya terbuka dengan PIN rahasia Anda.',
];
$cta = [
    'super_admin'    => ['/elections', 'Kelola Pemilihan'],
    'admin'          => ['#aktif', 'Lihat Pemilihan Berlangsung'],
    'kepala_sekolah' => ['/board', 'Buka Dashboard Pemilihan'],
];
$ctaHref = $cta[$role][0] ?? '#aktif';
$ctaHref = $ctaHref[0] === '#' ? $ctaHref : url($ctaHref);

// Kartu "yang bisa dilakukan": [ikon, judul, penjelasan, alamat]
$menus = [
    'super_admin' => [
        ['check',      'Pemilihan',     'Buat pemilihan, atur kategori dan calon di surat suara.',      '/elections'],
        ['user-check', 'Akun Pengguna', 'Tambah akun panitia dan Kepala Sekolah, reset password.',      '/users'],
        ['palette',    'Tema Ekskul',   'Ubah warna seluruh aplikasi sesuai ekstrakurikuler.',          '/ekskul-tema'],
        ['droplet',    'Tampilan',      'Atur logo, identitas sekolah, dan latar halaman.',             '/appearance'],
        ['file',       'Laporan',       'Unduh laporan partisipasi, hasil, dan berita acara.',          '/reports'],
        ['database',   'Backup',        'Simpan cadangan data agar aman bila ada masalah.',             '/backup'],
        ['server',     'Sistem',        'Periksa kesiapan sebelum website dibuka untuk umum.',          '/system'],
        ['clipboard',  'Audit',         'Lihat siapa melakukan apa di sistem.',                         '/audit'],
    ],
    'admin' => [
        ['check', 'Pemilihan',     'Lihat pemilihan, kategori, dan calon di surat suara.',     '/elections'],
        ['users', 'Data Pemilih',  'Tambah siswa, impor CSV, dan terbitkan kartu QR.',         '/voters'],
        ['clock', 'Belum Memilih', 'Pantau siapa yang belum memakai hak pilihnya.',            '/pending'],
        ['file',  'Laporan',       'Unduh laporan partisipasi dan berita acara.',              '/reports'],
    ],
    'kepala_sekolah' => [
        ['monitor', 'Dashboard Pemilihan', 'Layar penuh untuk proyektor: jadwal, partisipasi, calon.', '/board'],
        ['award',   'Pembukaan Hasil',     'Buka hasil dengan PIN, scan, dan hitung mundur.',          '/ceremony'],
        ['file',    'Laporan Hasil',       'Unduh hasil resmi dan berita acara setelah dibuka.',       '/reports'],
        ['lock',    'PIN Rahasia',         'Buat atau ganti PIN 6 angka pembuka hasil.',               '/pin'],
    ],
];
$tiles = $menus[$role] ?? [];

$philosophy = [
    ['S', 'Sistem',       'Sistem pemilihan digital yang terstruktur, mudah diakses, dan efisien.',                'grid'],
    ['O', 'Organisasi',   'Wadah pemilihan bagi OSIS, MPK, dan seluruh ekstrakurikuler.',                          'users'],
    ['R', 'Representasi', 'Mewakili suara dan pilihan siswa dalam menentukan pemimpin mereka.',                    'user-check'],
    ['A', 'Aspirasi',     'Menyalurkan aspirasi, partisipasi, dan semangat demokrasi pelajar.',                    'activity'],
];
$why = [
    ['clock', 'Cepat dan efisien',   'Tanpa surat suara kertas dan tanpa hitung manual. Siswa cukup scan QR, pilih, lalu kirim.'],
    ['lock',  'Suara tetap rahasia', 'Satu kartu hanya untuk satu suara. Sistem tidak menyimpan siapa memilih siapa.'],
    ['check', 'Adil dan transparan', 'Hasil terkunci sampai Kepala Sekolah membukanya dengan PIN. Setiap tindakan tercatat di audit.'],
];
$flow = [
    ['Siapkan pemilihan', 'Panitia membuat kategori, calon, dan daftar pemilih.'],
    ['Bagikan kartu QR',  'Setiap siswa menerima kartu dengan QR Code pribadi.'],
    ['Siswa memilih',     'Scan QR, pilih calon di surat suara digital, kirim.'],
    ['Hasil dibuka',      'Kepala Sekolah membuka hasil dengan PIN rahasia.'],
];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/intro-dash.css')) ?>?v=42">

<div class="sx"<?= $isPanitia ? ' data-live-refresh="30"' : '' ?>>

  <!-- ================= HERO ================= -->
  <section class="sx-hero sx-rv">
    <div class="sx-hero-txt">
      <div class="sx-chips-top">
        <span class="badge badge-role"><?= e(\App\Services\AuthService::roleLabel($role)) ?></span>
        <span class="sx-date"><?= e($tanggal) ?></span>
      </div>
      <p class="sx-kicker">Halo, <?= e($user['name']) ?></p>
      <h1 class="sx-h1">Satu platform untuk <span class="sx-grad">suara seluruh siswa</span></h1>
      <p class="sx-lead">
        <strong>SORA</strong> adalah sistem pemilihan digital sekolah untuk OSIS, MPK, dan seluruh ekstrakurikuler.
        Aman, rahasia, dan hasilnya transparan.
      </p>
      <p class="sx-role"><?= e($intro[$role] ?? '') ?></p>
      <div class="sx-cta">
        <a class="btn btn-nesta btn-lg" href="<?= e($ctaHref) ?>"><?= e($cta[$role][1] ?? 'Mulai') ?></a>
        <a class="btn btn-outline-light btn-lg" href="#filosofi">Kenali SORA</a>
      </div>
      <div class="sx-glance">
        <?php foreach (($glance[$role] ?? []) as $g): ?>
          <?php $tag = $g[2] !== null ? 'a' : 'div'; $href = $g[2] !== null ? ($g[2][0] === '#' ? $g[2] : url($g[2])) : ''; ?>
          <<?= $tag ?> class="sx-gl"<?= $g[2] !== null ? ' href="' . e($href) . '"' : '' ?>>
            <b><?= e($g[0]) ?></b><span><?= e($g[1]) ?></span>
          </<?= $tag ?>>
        <?php endforeach; ?>
      </div>
    </div>

    <div class="sx-hero-art" aria-hidden="true">
      <?php if ($hasLogo): ?>
        <div class="sx-logo-card"><img src="<?= e(url('/assets/images/sora-logo.png')) ?>" alt="Logo SORA"></div>
      <?php else: ?>
        <svg class="sx-art" viewBox="0 0 320 300" focusable="false">
          <defs>
            <linearGradient id="sxg1" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#22e5d3"/><stop offset="1" stop-color="#0b6fd6"/></linearGradient>
            <linearGradient id="sxg2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d8bf0"/><stop offset="1" stop-color="#0a3a8a"/></linearGradient>
            <clipPath id="sxslot"><path d="M-20 -60H280V75H190L160 88L88 73H-20Z"/></clipPath>
          </defs>
          <circle cx="160" cy="160" r="135" fill="url(#sxg1)" opacity=".14"/>
          <g transform="translate(45 30) scale(0.8984)">
            <image href="<?= e(url('/assets/images/sora-kotak.png')) ?>" x="0" y="0" width="256" height="256"/>
            <g clip-path="url(#sxslot)">
              <g class="sx-card"><image href="<?= e(url('/assets/images/sora-surat.png')) ?>" x="0" y="0" width="256" height="256"/></g>
            </g>
          </g>
        </svg>
      <?php endif; ?>
    </div>
  </section>

  <!-- ================= FILOSOFI ================= -->
  <section class="sx-sec sx-rv" id="filosofi">
    <header class="sx-sec-head">
      <p class="sx-kicker">Filosofi nama</p>
      <h2 class="sx-h2">Apa arti <span class="sx-grad">SORA</span>?</h2>
    </header>
    <div class="sx-phil">
      <?php foreach ($philosophy as $i => $p): ?>
        <article class="sx-pcard sx-rv sx-d<?= $i ?>">
          <span class="sx-letter"><?= e($p[0]) ?></span>
          <h3><?= e($p[1]) ?></h3>
          <p><?= e($p[2]) ?></p>
        </article>
      <?php endforeach; ?>
    </div>
  </section>

  <!-- ================= MENGAPA ================= -->
  <section class="sx-sec sx-rv">
    <header class="sx-sec-head">
      <p class="sx-kicker">Mengapa SORA dibuat</p>
      <h2 class="sx-h2">Pemilihan yang lebih <span class="sx-grad">adil dan mudah</span></h2>
    </header>
    <div class="sx-why">
      <?php foreach ($why as $i => $w): ?>
        <article class="sx-wcard sx-rv sx-d<?= $i ?>">
          <span class="sx-ico"><?= $ic($w[0], 26) ?></span>
          <h3><?= e($w[1]) ?></h3>
          <p><?= e($w[2]) ?></p>
        </article>
      <?php endforeach; ?>
    </div>
  </section>

  <!-- ================= ALUR ================= -->
  <section class="sx-sec sx-rv">
    <header class="sx-sec-head">
      <p class="sx-kicker">Cara kerja</p>
      <h2 class="sx-h2">Empat langkah dari persiapan sampai hasil</h2>
    </header>
    <ol class="sx-flow">
      <?php foreach ($flow as $i => $f): ?>
        <li class="sx-rv sx-d<?= $i ?>"><span class="sx-no"><?= $i + 1 ?></span><strong><?= e($f[0]) ?></strong><span><?= e($f[1]) ?></span></li>
      <?php endforeach; ?>
    </ol>
  </section>

  <!-- ================= PEMILIHAN BERLANGSUNG ================= -->
  <section class="sx-sec sx-rv" id="aktif">
    <header class="sx-sec-head">
      <p class="sx-kicker"><?= $isPanitia ? 'Sedang berlangsung' : 'Pemilihan terkini' ?></p>
      <h2 class="sx-h2"><?= $isPanitia ? 'Pantau pemilihan yang berjalan' : 'Kondisi pemilihan saat ini' ?></h2>
    </header>

    <?php if ($isPanitia): ?>
      <?php if (!$liveRows): ?>
        <p class="sx-empty">Belum ada pemilihan yang berlangsung. Pemilihan tampil di sini otomatis setelah berstatus Berlangsung.</p>
      <?php endif; ?>
      <div class="sx-live">
        <?php foreach ($liveRows as $r): ?>
          <?php $id = (int) $r['id']; ?>
          <article class="sx-lcard">
            <div class="sx-lhead">
              <strong><?= e($r['name']) ?></strong>
              <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
            </div>
            <div class="sx-lmeta"><code><?= e($r['code']) ?></code> &middot; <?= e($fmt($r['start'])) ?> s/d <?= e($fmt($r['end'])) ?></div>
            <progress class="pg" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <div class="sx-lnum"><b><?= (int) $r['voted'] ?></b> dari <b><?= (int) $r['active'] ?></b> sudah memilih (<b><?= e((string) $r['pct']) ?>%</b>) &middot; belum: <b><?= (int) $r['pending'] ?></b></div>
            <div class="sx-lact">
              <a class="btn btn-sm btn-nesta" href="<?= e(url('/elections/' . $id . '/monitor')) ?>">Monitoring</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters')) ?>">Pemilih dan QR</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/elections/' . $id . '/pending')) ?>">Belum Memilih</a>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/results/' . $id)) ?>">Hasil</a>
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
    <?php else: ?>
      <?php if (!$recent): ?><p class="sx-empty">Belum ada pemilihan yang dijadwalkan atau berlangsung.</p><?php endif; ?>
      <div class="sx-live">
        <?php foreach ($recent as $r): ?>
          <a class="sx-lcard sx-lcard-link" href="<?= e(url($elBase . (int) $r['id'])) ?>">
            <div class="sx-lhead">
              <strong><?= e($r['name']) ?></strong>
              <span class="badge <?= e(\App\Models\Election::statusBadge($r['status'])) ?>"><?= e(\App\Models\Election::statusLabel($r['status'])) ?></span>
            </div>
            <progress class="pg" max="100" value="<?= e((string) $r['pct']) ?>"></progress>
            <div class="sx-lnum"><b><?= (int) $r['voted'] ?></b> dari <b><?= (int) $r['active'] ?></b> pemilih sudah memilih (<b><?= e((string) $r['pct']) ?>%</b>)</div>
          </a>
        <?php endforeach; ?>
      </div>
    <?php endif; ?>
  </section>

  <!-- ================= YANG BISA DILAKUKAN ================= -->
  <section class="sx-sec sx-rv">
    <header class="sx-sec-head">
      <p class="sx-kicker">Mulai dari sini</p>
      <h2 class="sx-h2">Apa yang bisa Anda <span class="sx-grad">lakukan</span></h2>
    </header>
    <div class="sx-tiles">
      <?php foreach ($tiles as $i => $t): ?>
        <a class="sx-tile sx-rv sx-d<?= $i % 4 ?>" href="<?= e(url($t[3])) ?>">
          <span class="sx-ico"><?= $ic($t[0], 24) ?></span>
          <h3><?= e($t[1]) ?></h3>
          <p><?= e($t[2]) ?></p>
          <span class="sx-go"><?= $ic('chevron', 18) ?></span>
        </a>
      <?php endforeach; ?>
    </div>
  </section>

</div>
<script src="<?= e(url('/assets/js/intro-dash.js')) ?>?v=40"></script>
<?php if ($isPanitia): ?><script src="<?= e(url('/assets/js/live.js')) ?>?v=31"></script><?php endif; ?>