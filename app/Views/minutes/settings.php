<?php
$S = \App\Services\MinutesSettings::class;
$label = static fn(string $id, string $text): string => '<label class="form-label" for="' . e($id) . '">' . e($text) . '</label>';
$input = static function (string $key, string $labelText, string $placeholder = '', string $type = 'text') use ($m, $label): void {
    $id = 'minutes-' . $key;
    echo '<div class="mb-3">' . $label($id, $labelText) . '<input class="form-control" id="' . e($id) . '" name="' . e($key) . '" type="' . e($type) . '" value="' . e((string) $m[$key]) . '" placeholder="' . e($placeholder) . '"></div>';
};
$checked = static fn(string $key): string => !empty($m[$key]) ? ' checked' : '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/minutes-settings.css')) ?>?v=3">
<div class="row justify-content-center">
  <div class="col-12">
<div class="minutes-settings">
  <div class="mb-3"><a class="small" href="<?= e(url('/reports')) ?>">&larr; Kembali ke Laporan</a></div>
  <h2 class="h3 mb-1">Atur Berita Acara</h2>
  <p class="text-secondary">Atur kop, isi, penandatangan, templat, dan pratinjau Berita Acara. Perubahan hanya memengaruhi dokumen, bukan data pemilihan.</p>

  <div class="row g-3">
    <div class="col-xl-6">
  <form id="minutes-form" method="post" action="<?= e(url('/minutes-setting')) ?>" enctype="multipart/form-data" novalidate data-print-url="<?= e(url('/minutes-setting/preview')) ?>">
    <?= csrf_field() ?>
    <section class="glass p-4 mb-3">
      <h3 class="h5">1. Kop (header)</h3>
      <div class="row g-3 mb-3">
        <?php foreach (['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'] as $key => $title): ?>
          <?php $logoUrl = $S::logoUrl((string) $m[$key]); ?>
          <div class="col-md-6">
            <fieldset class="minutes-logo">
              <legend><?= e($title) ?></legend>
              <?php if ($logoUrl): ?>
                <div class="minutes-logo-current"><img src="<?= e($logoUrl) ?>" alt="<?= e($title) ?>"></div>
                <div class="form-check mb-2"><input class="form-check-input" type="checkbox" id="remove-<?= e($key) ?>" name="remove_<?= e($key) ?>" value="1"><label class="form-check-label" for="remove-<?= e($key) ?>">Hapus logo ini</label></div>
              <?php endif; ?>
              <label class="form-label" for="<?= e($key) ?>">Unggah gambar (JPG/PNG/WEBP maks 2 MB)</label>
              <input class="form-control minutes-logo-file" type="file" id="<?= e($key) ?>" name="<?= e($key) ?>" accept="image/jpeg,image/png,image/webp">
              <div class="form-check mt-2"><input class="form-check-input" type="checkbox" id="<?= e($key) ?>_show" name="<?= e($key) ?>_show" value="1"<?= $checked($key . '_show') ?>><label class="form-check-label" for="<?= e($key) ?>_show">Tampilkan di kop</label></div>
              <label class="form-label mt-2" for="<?= e($key) ?>_width">Lebar logo (px, 30-200)</label>
              <input class="form-control" type="number" min="30" max="200" id="<?= e($key) ?>_width" name="<?= e($key) ?>_width" value="<?= (int) $m[$key . '_width'] ?>">
            </fieldset>
          </div>
        <?php endforeach; ?>
      </div>
      <?php
      $input('org', 'Nama organisasi / lembaga', 'mis. GUGUS DEPAN 05.123 - 05.124');
      $input('school', 'Nama sekolah / instansi', 'mis. SMP NEGERI 1 CONTOH');
      $input('title', 'Judul kegiatan / pemilihan');
      $input('period', 'Periode / tahun', 'mis. Tahun Ajaran 2026/2027');
      $input('address', 'Alamat / sekretariat');
      $input('extra', 'Baris informasi tambahan');
      ?>
      <div class="row g-3">
        <div class="col-md-4"><label class="form-label" for="minutes-align">Rata teks kop</label><select class="form-select" id="minutes-align" name="align">
          <option value="center"<?= $m['align'] === 'center' ? ' selected' : '' ?>>Tengah</option><option value="left"<?= $m['align'] === 'left' ? ' selected' : '' ?>>Kiri</option><option value="right"<?= $m['align'] === 'right' ? ' selected' : '' ?>>Kanan</option>
        </select></div>
        <div class="col-md-4"><label class="form-label" for="minutes-border">Garis pembatas</label><select class="form-select" id="minutes-border" name="border">
          <option value="double"<?= $m['border'] === 'double' ? ' selected' : '' ?>>Garis ganda</option><option value="single"<?= $m['border'] === 'single' ? ' selected' : '' ?>>Garis tunggal</option><option value="none"<?= $m['border'] === 'none' ? ' selected' : '' ?>>Tanpa garis</option>
        </select></div>
        <?php foreach (['font_size' => ['Ukuran huruf kop (pt, 9-20)', 9, 20], 'line_gap' => ['Jarak antarbaris kop (px, 0-20)', 0, 20], 'margin' => ['Margin halaman (mm, 5-40)', 5, 40]] as $key => [$text, $min, $max]): ?>
          <div class="col-md-4"><label class="form-label" for="minutes-<?= e($key) ?>"><?= e($text) ?></label><input class="form-control" type="number" id="minutes-<?= e($key) ?>" name="<?= e($key) ?>" min="<?= $min ?>" max="<?= $max ?>" value="<?= e((string) $m[$key]) ?>"></div>
        <?php endforeach; ?>
      </div>
    </section>

    <section class="glass p-4 mb-3">
      <h3 class="h5">2. Isi Berita Acara</h3>
      <?php $input('doc_title', 'Judul dokumen'); ?>
      <?php $input('number', 'Nomor surat (opsional)', 'mis. 001/BA/PANITIA/2026'); ?>
      <label class="form-label" for="minutes-desc">Paragraf pembuka</label>
      <textarea class="form-control mb-1" id="minutes-desc" name="desc" rows="5" maxlength="1500"><?= e((string) $m['desc']) ?></textarea>
      <div class="form-text mb-3">Kata kunci otomatis: <code>{judul} {hari} {tanggal} {tempat} {jumlah_pemilih} {jumlah_suara} {partisipasi}</code>. Tulis persis seperti ini, sistem mengisinya dari data asli.</div>
      <fieldset class="mb-3">
        <legend class="form-label">Komponen yang disertakan (data dari sistem, tidak bisa diketik)</legend>
        <?php foreach ([
          'include_participation' => 'Jumlah pemilih dan partisipasi',
          'include_categories' => 'Jumlah suara per kategori',
          'include_candidates' => 'Suara per kandidat / paslon dan pemenang',
          'include_percentages' => 'Persentase suara',
          'include_status' => 'Status pemilihan dan pemeriksaan data',
          'include_note' => 'Catatan tambahan',
        ] as $key => $text): ?>
          <div class="form-check"><input class="form-check-input" type="checkbox" id="<?= e($key) ?>" name="<?= e($key) ?>" value="1"<?= $checked($key) ?>><label class="form-check-label" for="<?= e($key) ?>"><?= e($text) ?></label></div>
        <?php endforeach; ?>
      </fieldset>
      <label class="form-label" for="minutes-note">Catatan tambahan (tampil bila komponen "Catatan" dicentang)</label>
      <textarea class="form-control mb-3" id="minutes-note" name="note" rows="3" maxlength="1000"><?= e((string) $m['note']) ?></textarea>
      <?php $input('closing', 'Kalimat penutup'); ?>
    </section>

    <section class="glass p-4 mb-3">
      <h3 class="h5">3. Tempat, tanggal, dan penandatangan</h3>
      <div class="row g-3 minutes-location-row">
        <div class="col-md-7 minutes-location-place"><?= $label('minutes-place', 'Tempat') ?><input class="form-control" id="minutes-place" name="place" value="<?= e((string) $m['place']) ?>" placeholder="mis. Aula SMP Negeri 1 Contoh"></div>
        <div class="col-md-5 minutes-location-date"><?= $label('minutes-document_date', 'Tanggal dokumen') ?><input class="form-control" type="date" id="minutes-document_date" name="document_date" value="<?= e((string) $m['document_date']) ?>"></div>
      </div>
      <p class="small text-secondary mt-3 mb-2">Maksimal 6 penandatangan. Urutan mengikuti urutan di bawah; gunakan ▲ ▼ untuk mengubahnya.</p>
      <div id="minutes-signers">
        <?php foreach ($signers as $i => $signer): ?>
          <fieldset class="minutes-signer" data-signer>
            <legend>Penandatangan <?= $i + 1 ?></legend>
            <div class="minutes-signer-actions">
              <button type="button" class="btn btn-sm btn-outline-light" data-move="up" aria-label="Pindah ke atas">▲</button>
              <button type="button" class="btn btn-sm btn-outline-light" data-move="down" aria-label="Pindah ke bawah">▼</button>
              <button type="button" class="btn btn-sm btn-outline-danger" data-remove>Hapus</button>
            </div>
            <?php $sigUrl = $signer['signature'] !== '' ? url('/minutes-signature/' . $signer['signature']) : ''; ?>
            <input type="hidden" name="signer_signature[<?= $i ?>]" value="<?= e($signer['signature']) ?>">
            <?php if ($sigUrl): ?><div class="minutes-signature-current"><img src="<?= e($sigUrl) ?>" alt="Tanda tangan tersimpan"><label><input type="checkbox" name="remove_signature_<?= $i ?>" value="1"> Hapus gambar tanda tangan</label></div><?php endif; ?>
            <div class="row g-3">
              <div class="col-md-6"><label class="form-label">Nama</label><input class="form-control" name="signer_name[<?= $i ?>]" value="<?= e($signer['name']) ?>" placeholder="Nama jelas" maxlength="100"></div>
              <div class="col-md-6"><label class="form-label">Jabatan</label><input class="form-control" name="signer_role[<?= $i ?>]" value="<?= e($signer['role']) ?>" placeholder="Jabatan" maxlength="60"></div>
              <div class="col-md-6"><label class="form-label">Organisasi / instansi (opsional)</label><input class="form-control" name="signer_org[<?= $i ?>]" value="<?= e($signer['org']) ?>" maxlength="120"></div>
              <div class="col-md-6"><label class="form-label">Posisi kolom</label><select class="form-select" name="signer_position[<?= $i ?>]">
                <option value="left"<?= $signer['position'] === 'left' ? ' selected' : '' ?>>Kiri</option><option value="center"<?= $signer['position'] === 'center' ? ' selected' : '' ?>>Tengah</option><option value="right"<?= $signer['position'] === 'right' ? ' selected' : '' ?>>Kanan</option>
              </select></div>
              <div class="col-md-6"><label class="form-label">Jenis nomor (opsional)</label><div class="input-group">
                <select class="form-select" name="signer_idt[<?= $i ?>]"><option value="NIP"<?= $signer['idt'] === 'NIP' ? ' selected' : '' ?>>NIP</option><option value="NTA"<?= $signer['idt'] === 'NTA' ? ' selected' : '' ?>>NTA</option></select>
                <input class="form-control" name="signer_idn[<?= $i ?>]" value="<?= e($signer['idn']) ?>" placeholder="Nomor NIP / NTA (kosongkan bila tidak ada)" maxlength="40">
              </div></div>
              <div class="col-md-6"><label class="form-label">Gambar tanda tangan (opsional, JPG/PNG/WEBP maks 2 MB)</label><input class="form-control" type="file" name="signature[<?= $i ?>]" accept="image/jpeg,image/png,image/webp"></div>
            </div>
          </fieldset>
        <?php endforeach; ?>
      </div>
      <button type="button" class="btn btn-outline-light mt-2" id="minutes-add-signer">+ Tambah penandatangan</button>
      <div class="d-flex flex-wrap gap-2 mt-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan pengaturan</button>
        <button type="button" class="btn btn-outline-light" id="minutes-update-preview">Perbarui pratinjau</button>
        <button type="button" class="btn btn-outline-light" id="minutes-open-print"<?= $elections ? '' : ' disabled' ?>>Buka halaman cetak</button>
      </div>
      <div class="row g-2 align-items-end mt-2">
        <div class="col-md-8">
          <label class="form-label" for="minutes-print-election">Data pemilihan untuk PDF</label>
          <select class="form-select" id="minutes-print-election"<?= $elections ? '' : ' disabled' ?>>
            <option value="">Pilih pemilihan yang sudah ditutup</option>
            <?php foreach ($elections as $election): ?>
              <option value="<?= (int) $election['id'] ?>"><?= e(\App\Models\Election::displayName($election)) ?> (<?= e((string) $election['election_code']) ?>)</option>
            <?php endforeach; ?>
          </select>
          <div class="form-text">PDF memakai data asli pemilihan, bukan simulasi pada pratinjau. Simpan perubahan pengaturan sebelum membuka PDF.</div>
        </div>
        <?php if (!$elections): ?><div class="col-md-4 small text-secondary">Belum ada pemilihan yang hasilnya dibuka.</div><?php endif; ?>
      </div>
    </section>
  </form>
    </div>
    <div class="col-xl-6">
      <?php require __DIR__ . '/panel-pratinjau.php'; ?>
    </div>
  </div>

  <section class="glass p-4 mb-3">
    <h3 class="h5">4. Templat kop &amp; penandatangan</h3>
    <p class="small text-secondary">Templat menyimpan logo, kop, isi, dan penandatangan agar bisa dipakai di pemilihan lain. Simpan pengaturan di atas dulu, baru simpan templat. Saat templat diterapkan, judul kegiatan dan tanggal pemilihan ini tidak berubah.</p>
    <div class="row g-2 align-items-end">
      <form class="col-lg-6" method="post" action="<?= e(url('/minutes-setting/template')) ?>">
        <?= csrf_field() ?><label class="form-label" for="template-name">Nama templat</label>
        <div class="input-group"><input class="form-control" id="template-name" name="template_name" maxlength="60" required><button class="btn btn-nesta" type="submit">Simpan sebagai templat</button></div>
      </form>
      <form class="col-lg-6" method="post" action="<?= e(url('/minutes-setting/template/apply')) ?>" onsubmit="return confirm('Terapkan templat ini? Pengaturan kop, isi, dan penandatangan yang tersimpan akan diganti.')">
        <?= csrf_field() ?><label class="form-label" for="template-choice">Terapkan templat tersimpan</label>
        <div class="input-group"><select class="form-select" id="template-choice" name="template_choice" required><option value="">Pilih templat</option><?php foreach ($templates as $name): ?><option value="<?= e($name) ?>"><?= e($name) ?></option><?php endforeach; ?></select><button class="btn btn-outline-light" type="submit"<?= $templates ? '' : ' disabled' ?>>Terapkan</button></div>
      </form>
      <form method="post" action="<?= e(url('/minutes-setting/reset')) ?>" onsubmit="return confirm('Kembalikan pengaturan berita acara ke bawaan?')">
        <?= csrf_field() ?><button type="submit" class="btn btn-outline-danger">Kembalikan ke bawaan</button>
      </form>
    </div>
  </section>

</div>
  </div>
</div>
<script src="<?= e(url('/assets/js/minutes-settings.js')) ?>?v=3" defer></script>
