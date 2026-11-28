<?php // NESTA-FASE05
$eid     = (int) $e['id'];
$o       = $design['orientation'] === 'portrait' ? 'portrait' : 'landscape';
$preview = false;
?>
<div class="no-print p-3 border-bottom bg-light">
  <div class="d-flex flex-wrap gap-2 align-items-center mb-2">
    <button type="button" class="btn btn-primary btn-sm" data-print>Cetak <?= count($cards) ?> kartu</button>
    <a class="btn btn-outline-secondary btn-sm" href="<?= e($back) ?>">Selesai, kembali ke daftar pemilih</a>
  </div>
  <div class="alert alert-warning py-2 mb-2" role="alert">
    <strong>Halaman ini hanya tampil SEKALI.</strong> QR Code tidak disimpan di server dan tidak bisa ditampilkan lagi.
    Cetak sekarang (atau simpan sebagai PDF lewat dialog cetak) sebelum menutup halaman. Jika terlanjur tertutup, gunakan "Terbitkan ulang".
  </div>
  <span class="small text-secondary">
    Kertas A4, skala 100% ("Actual size"). Kartu ini bersifat rahasia: serahkan kepada pemilik masing-masing dan jangan difoto atau disebarkan.
  </span>
</div>
<div class="vsheet vsheet-<?= $o ?>">
  <?php foreach ($cards as $card): ?>
    <div class="vcard-cell">
      <?php require base_path('app/Views/cards/_card.php'); ?>
    </div>
  <?php endforeach; ?>
</div>