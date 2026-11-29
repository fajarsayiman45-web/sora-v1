<?php
// SORA: panel pratinjau Berita Acara (kolom kanan). Dipasang di app/Views/minutes/settings.php.
// Butuh variabel dari settings.php: $S (MinutesSettings), $m (pengaturan), $contoh (tanggal dalam kata).
$mpB  = \App\Services\BrandService::all();
$mpUrl = static fn(?string $u): string => e((string) ($u ?? ''));
?>
<link href="<?= e(url('/assets/css/minutes-preview.css')) ?>?v=3" rel="stylesheet">
<aside class="mp-side" id="mp-panel" aria-label="Pratinjau berita acara"
  data-school="<?= e(trim((string) $mpB['school_name'])) ?>"
  data-city="<?= e(trim((string) $mpB['school_city'])) ?>"
  data-tanggal="<?= e($contoh) ?>"
  data-document-date="<?= e((string) $m['document_date']) ?>"
  data-tanggal-angka="<?= e(\App\Services\MinutesService::tanggal((string) $m['document_date'], false)) ?>"
  data-default-title="<?= e($S::DEFAULT_TITLE) ?>"
  data-default-desc="<?= e($S::DEFAULT_DESC) ?>"
  data-logo-left="<?= $mpUrl($S::logoUrl((string) $m['logo_left'])) ?>"
  data-logo-right="<?= $mpUrl($S::logoUrl((string) $m['logo_right'])) ?>"
  data-brand-left="<?= $mpUrl(\App\Services\BrandService::fileUrl('logo_school')) ?>"
  data-brand-right="<?= $mpUrl(\App\Services\BrandService::fileUrl('logo_app')) ?>">
  <div class="mp-bar">
    <h2 class="mp-h">Pratinjau</h2>
    <button type="button" class="btn btn-sm btn-nesta" id="mp-refresh">Perbarui pratinjau</button>
  </div>
  <div class="mp-hint">Ikut berubah saat Anda mengetik. Isinya data contoh, bukan suara asli. PDF resmi memakai data pemilihan yang dipilih.</div>
  <div class="mp-frame"><div class="mp-paper" id="mp-paper"></div></div>
</aside>
<script src="<?= e(url('/assets/js/minutes-preview.js')) ?>?v=2"></script>
