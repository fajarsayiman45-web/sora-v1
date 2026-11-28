<?php // NESTA-FASE04C
$id  = (int) $e['id'];
$eid = $id;
$o   = $design['orientation'] === 'portrait' ? 'portrait' : 'landscape';
$preview = false;
?>
<div class="no-print p-3 d-flex flex-wrap gap-2 align-items-center border-bottom bg-light">
  <button type="button" class="btn btn-primary btn-sm" data-print>Cetak</button>
  <a class="btn btn-outline-secondary btn-sm" href="<?= e(url('/elections/' . $id . '/card')) ?>">&larr; Kembali ke desain</a>
  <span class="small text-secondary">
    Kertas A4, skala 100% ("Actual size"), margin "Default" atau "None". Ini contoh dengan QR palsu untuk menguji ukuran dan tata letak cetak.
  </span>
</div>
<div class="vsheet vsheet-<?= $o ?>">
  <?php foreach ($cards as $card): ?>
    <div class="vcard-cell">
      <?php require base_path('app/Views/cards/_card.php'); ?>
    </div>
  <?php endforeach; ?>
</div>