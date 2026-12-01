<?php // NESTA-FASE04C
$id  = (int) $e['id'];
$v   = $design;
$ver = rawurlencode((string) $v['updated_at']);
$chk = static fn(string $k): string => (int) $v[$k] === 1 ? ' checked' : '';
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/card.css')) ?>?v=39">
<link rel="stylesheet" href="<?= e(url('/assets/css/card-editor.css')) ?>?v=33">
<link rel="stylesheet" href="<?= e(url('/elections/' . $id . '/card.css')) ?>?v=<?= e($ver) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id)) ?>">&larr; Kembali ke <?= e(\App\Models\Election::displayName($e)) ?></a></div>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Desain Kartu Login</h2>
    <p class="text-secondary mb-0">Kartu ini dicetak untuk pemilih. Pemilih scan QR Code di kartu untuk masuk. Desain berlaku untuk pemilihan ini saja.</p>
  </div>
  <a class="btn btn-outline-light" target="_blank" rel="noopener" href="<?= e(url('/elections/' . $id . '/card/print')) ?>">Cetak Contoh (A4)</a>
</div>

<div class="row g-4">
  <div class="col-lg-6 order-lg-2">
    <div class="glass p-3 card-sticky">
      <div class="small text-secondary mb-2">Pratinjau langsung (berubah saat Anda mengedit)</div>
      <div class="vcard-preview">
        <?php
        $design  = $v;
        $card    = $sample;
        $card['qr_html'] = \App\Models\CardDesign::placeholderQr();
        $eid     = $id;
        $preview = true;
        require base_path('app/Views/cards/_card.php');
        ?>
      </div>
      <p class="small text-secondary mt-3 mb-0">
        Nama, kelas, NISN/NIP, dan QR di atas hanya contoh. Kartu asli dibuat otomatis untuk tiap pemilih di Fase 05.
        Ukuran cetak kartu: 85.6 x 54 mm (seperti kartu ATM/KTP).
      </p>
    </div>
  </div>

  <div class="col-lg-6 order-lg-1">
    <div class="glass p-4 mb-3" id="ce-panel"
     data-defaults="<?= e((string) json_encode(\App\Services\CardLayoutService::defaults())) ?>"
     data-layout="<?= e((string) json_encode(\App\Services\CardLayoutService::stored($id))) ?>"
     data-fonts="<?= e((string) json_encode(\App\Services\CardLayoutService::fontFamilies())) ?>">
      <h3 class="h5 mb-1">Geser bebas: atur posisi, ukuran, dan huruf</h3>
      <p class="small text-secondary mb-3">
        Nyalakan saklar, lalu <strong>geser</strong> komponen langsung di pratinjau kartu (kanan).
        <strong>Klik</strong> komponen (atau tombol namanya di bawah) untuk mengubah huruf, ukuran, tebal, dan warna.
        Tarik <strong>kotak biru</strong> di sudut komponen untuk memperbesar / memperkecil.
        Panah keyboard menggeser halus. Susunan disimpan terpisah untuk kartu mendatar dan tegak.
        Jangan lupa klik <strong>Simpan Desain</strong> di bagian bawah.
      </p>
      <div class="form-check form-switch mb-3">
        <input class="form-check-input" type="checkbox" role="switch" id="ce-free">
        <label class="form-check-label" for="ce-free">Aktifkan geser bebas untuk arah kartu yang dipilih</label>
      </div>
      <div id="ce-body" hidden>
        <div class="ce-chips">
          <?php foreach (['logo' => 'Logo', 'photo2' => 'Foto 2', 'title' => 'Judul', 'subtitle' => 'Sub judul', 'name' => 'Nama pemilih', 'meta' => 'Kelas / NISN/NIP', 'election' => 'Nama pemilihan', 'qr' => 'QR Code', 'footer' => 'Catatan bawah'] as $rk => $rl): ?>
            <button type="button" class="ce-chip" data-role="<?= e($rk) ?>"><?= e($rl) ?></button>
          <?php endforeach; ?>
        </div>
        <div class="ce-tools" id="ce-tools" hidden>
          <div class="mb-2">Komponen terpilih: <span class="ce-sel-name" id="ce-sel-name">-</span></div>
          <div class="row g-3">
            <div class="col-12" data-text-only>
              <label class="form-label small" for="ce-font">Jenis huruf</label>
              <select class="form-select form-select-sm" id="ce-font">
                <?php foreach (\App\Services\CardLayoutService::FONTS as $fk => $fv): ?>
                  <option value="<?= e($fk) ?>"><?= e($fv[0]) ?></option>
                <?php endforeach; ?>
              </select>
            </div>
            <div class="col-md-6" data-text-only>
              <label class="form-label small" for="ce-size">Ukuran huruf: <span class="ce-out" id="ce-size-out">1</span></label>
              <input type="range" class="form-range" id="ce-size" min="0.3" max="4" step="0.05" value="1">
            </div>
            <div class="col-md-6">
              <label class="form-label small" for="ce-w">Lebar / ukuran: <span class="ce-out" id="ce-w-out">20%</span></label>
              <input type="range" class="form-range" id="ce-w" min="4" max="100" step="0.5" value="20">
            </div>
            <div class="col-12" data-text-only>
              <div class="ce-btns">
                <button type="button" class="btn btn-sm btn-outline-light fw-bold" id="ce-bold" title="Tebal">B</button>
                <button type="button" class="btn btn-sm btn-outline-light fst-italic" id="ce-italic" title="Miring">I</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="left">Kiri</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="center">Tengah</button>
                <button type="button" class="btn btn-sm btn-outline-light" data-al="right">Kanan</button>
              </div>
            </div>
            <div class="col-12" data-text-only>
              <label class="form-label small" for="ce-color">Warna tulisan</label>
              <div class="d-flex align-items-center gap-2">
                <input type="color" class="form-control form-control-color ce-color" id="ce-color" value="#ffffff">
                <button type="button" class="btn btn-sm btn-outline-light" id="ce-color-auto">Warna otomatis</button>
              </div>
            </div>
            <div class="col-12">
              <button type="button" class="btn btn-sm btn-outline-light" id="ce-center">Tengahkan kiri-kanan</button>
            </div>
          </div>
        </div>
        <div class="mt-3">
          <button type="button" class="btn btn-sm btn-outline-danger" id="ce-reset">Kembalikan susunan standar (arah ini)</button>
        </div>
      </div>
    </div>

    <form id="card-form" method="post" action="<?= e(url('/elections/' . $id . '/card')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Tata letak</h3>
        <input type="hidden" name="layout_json" id="layout_json" value="">
        <div class="row g-3">
          <div class="col-sm-6">
            <label for="orientation" class="form-label">Arah kartu</label>
            <select class="form-select" id="orientation" name="orientation">
              <option value="landscape"<?= $v['orientation'] === 'landscape' ? ' selected' : '' ?>>Mendatar</option>
              <option value="portrait"<?= $v['orientation'] === 'portrait' ? ' selected' : '' ?>>Tegak</option>
            </select>
          </div>
          <div class="col-sm-6">
            <label for="qr_side" class="form-label">Posisi QR Code</label>
            <select class="form-select" id="qr_side" name="qr_side">
              <option value="right"<?= $v['qr_side'] === 'right' ? ' selected' : '' ?>>Kanan / bawah</option>
              <option value="left"<?= $v['qr_side'] === 'left' ? ' selected' : '' ?>>Kiri / atas</option>
            </select>
          </div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Warna</h3>
        <div class="row g-3">
          <div class="col-4">
            <label for="bg_color" class="form-label">Latar</label>
            <input type="color" class="form-control form-control-color w-100" id="bg_color" name="bg_color" value="<?= e($v['bg_color']) ?>">
          </div>
          <div class="col-4">
            <label for="text_color" class="form-label">Teks</label>
            <input type="color" class="form-control form-control-color w-100" id="text_color" name="text_color" value="<?= e($v['text_color']) ?>">
          </div>
          <div class="col-4">
            <label for="accent_color" class="form-label">Aksen</label>
            <input type="color" class="form-control form-control-color w-100" id="accent_color" name="accent_color" value="<?= e($v['accent_color']) ?>">
          </div>
        </div>
        <div class="mt-3">
          <label for="overlay_pct" class="form-label">Lapisan di atas gambar latar: <span data-out="overlay_pct"><?= (int) $v['overlay_pct'] ?></span>%</label>
          <input type="range" class="form-range" id="overlay_pct" name="overlay_pct" min="0" max="80" step="5" value="<?= (int) $v['overlay_pct'] ?>">
          <div class="form-text">Makin besar, gambar latar makin gelap sehingga tulisan lebih mudah dibaca.</div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Gambar</h3>
        <div class="mb-3">
          <label for="background" class="form-label">Gambar latar</label>
          <?php if ($v['background_path']): ?>
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="remove_background" name="remove_background" value="1">
              <label class="form-check-label" for="remove_background">Hapus gambar latar yang sekarang</label>
            </div>
          <?php endif; ?>
          <input type="file" class="form-control" id="background" name="background" accept="image/jpeg,image/png,image/webp">
          <div class="form-text">JPG, PNG, atau WEBP, maksimal 3 MB. Ukuran ideal: perbandingan 85.6 : 54, misalnya 1012 x 638 piksel (kartu tegak: 638 x 1012).</div>
        </div>
        <div>
          <label for="logo" class="form-label">Logo</label>
          <?php if ($v['logo_path']): ?>
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="remove_logo" name="remove_logo" value="1">
              <label class="form-check-label" for="remove_logo">Hapus logo yang sekarang</label>
            </div>
          <?php endif; ?>
          <input type="file" class="form-control" id="logo" name="logo" accept="image/jpeg,image/png,image/webp">
          <div class="form-text">Disarankan PNG berlatar transparan. Maksimal 3 MB.</div>
        </div>
        <div class="mt-3">
          <label for="photo2" class="form-label">Foto 2</label>
          <?php if ($v['photo2_path']): ?>
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="remove_photo2" name="remove_photo2" value="1">
              <label class="form-check-label" for="remove_photo2">Hapus Foto 2 yang sekarang</label>
            </div>
          <?php endif; ?>
          <input type="file" class="form-control" id="photo2" name="photo2" accept="image/jpeg,image/png,image/webp">
          <div class="form-text">JPG, PNG, atau WEBP, maksimal 3 MB. Foto akan tampil sebagai gambar tambahan pada kartu.</div>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Teks</h3>
        <div class="mb-3">
          <label for="title" class="form-label">Judul</label>
          <input type="text" class="form-control" id="title" name="title" maxlength="60" value="<?= e($v['title']) ?>">
        </div>
        <div class="mb-3">
          <label for="subtitle" class="form-label">Sub judul <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="subtitle" name="subtitle" maxlength="80" value="<?= e((string) $v['subtitle']) ?>">
          <div class="form-text">Contoh: nama sekolah atau nama pemilihan.</div>
        </div>
        <div>
          <label for="footer_text" class="form-label">Catatan bawah <span class="text-secondary">(boleh kosong)</span></label>
          <input type="text" class="form-control" id="footer_text" name="footer_text" maxlength="120" value="<?= e((string) $v['footer_text']) ?>">
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-3">Data pemilih yang tampil</h3>
        <?php foreach (['show_name' => 'Nama pemilih', 'show_class' => 'Kelas', 'show_nis' => 'NISN/NIP', 'show_election' => 'Nama pemilihan'] as $k => $label): ?>
          <div class="form-check form-switch mb-2">
            <input class="form-check-input" type="checkbox" role="switch" id="<?= e($k) ?>" name="<?= e($k) ?>" value="1"<?= $chk($k) ?>>
            <label class="form-check-label" for="<?= e($k) ?>"><?= e($label) ?></label>
          </div>
        <?php endforeach; ?>
        <div class="form-text">Mencetak nama pada kartu membuat kartu bersifat pribadi. Matikan jika kartu dibagikan acak.</div>
      </div>

      <button type="submit" class="btn btn-nesta w-100 mb-4" data-loading-text="Menyimpan...">Simpan Desain</button>
    </form>

    <div class="glass p-4">
      <h3 class="h5 mb-3">Opsi lain</h3>

      <?php if ($sources): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/card/copy')) ?>" class="mb-3"
              data-confirm="Salin desain dari pemilihan itu? Desain yang sekarang akan diganti.">
          <?= csrf_field() ?>
          <label for="source_id" class="form-label">Salin desain dari pemilihan lain</label>
          <div class="input-group">
            <select class="form-select" id="source_id" name="source_id">
              <?php foreach ($sources as $s): ?>
                <option value="<?= (int) $s['id'] ?>"><?= e(\App\Models\Election::displayName($s)) ?></option>
              <?php endforeach; ?>
            </select>
            <button type="submit" class="btn btn-outline-light">Salin</button>
          </div>
        </form>
      <?php endif; ?>

      <?php if ($v['exists']): ?>
        <form method="post" action="<?= e(url('/elections/' . $id . '/card/reset')) ?>"
              data-confirm="Kembalikan desain ke tampilan awal? Gambar latar dan logo akan dihapus.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-danger">Kembalikan ke desain awal</button>
        </form>
      <?php else: ?>
        <p class="small text-secondary mb-0">Belum ada desain tersimpan. Yang tampil sekarang adalah desain awal.</p>
      <?php endif; ?>
    </div>
  </div>
</div>

<script src="<?= e(url('/assets/js/card.js')) ?>?v=3"></script>
<script src="<?= e(url('/assets/js/card-editor.js')) ?>?v=33"></script>