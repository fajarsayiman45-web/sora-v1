<?php // NESTA-FASE05
$name = $row['full_name'] ?? '';
$elec = $row ? \App\Models\Election::displayName($row) : '';
$map = [
    'ok'         => ['ok',   '&#10003;', 'QR Code valid',          'Halo, ' . $name . '. QR Code Anda valid untuk pemilihan "' . $elec . '". Halaman pemungutan suara akan tersedia segera. Simpan kartu Anda dan ikuti arahan panitia.'],
    'voted'      => ['ok',   '&#10003;', 'Suara sudah tercatat',   'Hak pilih pada QR Code ini sudah digunakan. Terima kasih sudah berpartisipasi.'],
    'notstarted' => ['wait', '!',        'Pemilihan belum dibuka', 'QR Code valid, tetapi pemilihan "' . $elec . '" belum dimulai. Coba lagi saat pemilihan dibuka.'],
    'closed'     => ['wait', '!',        'Pemilihan sudah ditutup','Pemilihan "' . $elec . '" sudah ditutup. Suara tidak dapat diberikan lagi.'],
    'demo'       => ['wait', '!',        'Pemilihan DEMO',          'Pemilihan "' . $elec . '" menggunakan suara acak. QR Code tidak menerima suara nyata.'],
    'revoked'    => ['bad',  '&#10007;', 'QR Code tidak berlaku',  'QR Code ini sudah diganti dengan yang baru. Gunakan kartu terbaru atau hubungi panitia.'],
    'expired'    => ['bad',  '&#10007;', 'QR Code kedaluwarsa',    'Masa berlaku QR Code ini sudah habis. Hubungi panitia.'],
    'inactive'   => ['bad',  '&#10007;', 'Akun pemilih nonaktif',  'Anda tidak terdaftar sebagai pemilih aktif. Hubungi panitia.'],
    'invalid'    => ['bad',  '&#10007;', 'QR Code tidak dikenali', 'QR Code ini tidak valid. Pastikan Anda memindai kartu yang benar atau hubungi panitia.'],
    'throttled'  => ['bad',  '!',        'Terlalu banyak percobaan','Terlalu banyak percobaan gagal dari jaringan ini. Tunggu beberapa menit lalu coba lagi.'],
];
$m = $map[$state] ?? $map['invalid'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">
<section class="login-card glass qr-state">
  <div class="qr-icon <?= e($m[0]) ?>"><?= $m[1] ?></div>
  <h1 class="h4 mb-2"><?= e($m[2]) ?></h1>
  <p class="text-secondary mb-0"><?= e($m[3]) ?></p>
  <p class="foot-note mt-4 mb-0"><?= e(\App\Services\BrandService::APP_NAME) ?></p>
</section>