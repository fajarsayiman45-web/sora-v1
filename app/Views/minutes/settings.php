<?php // NESTA-FASE37
$S       = \App\Services\MinutesSettings::class;
$logos   = ['logo_left' => 'Logo kiri', 'logo_right' => 'Logo kanan'];
$contoh  = \App\Services\MinutesService::tanggalKata(date('Y-m-d'));
?>
<div class="row justify-content-center">
  <div class="col-lg-10">
    <div class="mb-3"><a class="small" href="<?= e(url('/reports')) ?>">&larr; Kembali ke Laporan</a></div>
    <h2 class="h3 mb-1">Atur Berita Acara</h2>
    <p class="text-secondary">
      Judul, kalimat pembuka, logo kiri dan kanan, serta penandatangan. Berlaku untuk PDF Berita Acara semua pemilihan.
      Setelah menyimpan, unduh Berita Acara di menu <a href="<?= e(url('/reports')) ?>">Laporan</a> untuk melihat hasilnya.
    </p>

    <div class="glass p-3 mb-3">
      <form method="get" action="<?= e(url('/minutes-setting/preview')) ?>" target="_blank" class="row g-2 align-items-end">
        <div class="col-md">
          <label class="form-label" for="pv_e">Lihat contoh Berita Acara dengan data pemilihan:</label>
          <select class="form-select" id="pv_e" name="e">
            <?php foreach ($elections as $pe): ?>
              <option value="<?= (int) $pe['id'] ?>"><?= e($pe['election_name']) ?> (<?= e(\App\Models\Election::statusLabel((string) $pe['status'])) ?>)</option>
            <?php endforeach; ?>
          </select>
        </div>
        <div class="col-md-auto"><button type="submit" class="btn btn-nesta"<?= $elections ? '' : ' disabled' ?>>Lihat (Pratinjau PDF)</button></div>
      </form>
      <div class="form-text">Pratinjau memakai pengaturan yang SUDAH DISIMPAN. Setelah mengubah sesuatu, klik Simpan Pengaturan dulu, lalu klik Lihat.</div>
    </div>

    <form method="post" action="<?= e(url('/minutes-setting')) ?>" enctype="multipart/form-data" novalidate>
      <?= csrf_field() ?>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Judul pemilihan (tulisan tebal di tengah, di antara logo)</h3>
        <p class="small text-secondary mb-2">
          Satu baris di kotak ini = satu baris di kertas. Otomatis dicetak HURUF BESAR.
          Kata <code>{pemilihan}</code> diganti nama pemilihan, <code>{sekolah}</code> diganti nama sekolah (menu Tampilan).
          Kosongkan untuk memakai judul bawaan.
        </p>
        <textarea class="form-control mb-2" id="title" name="title" rows="5" maxlength="600" placeholder="<?= e($S::DEFAULT_TITLE) ?>"><?= e($m['title']) ?></textarea>
        <div class="form-text mb-3">
          Contoh: BERITA ACARA PEMILIHAN PRADANA PUTRA DAN PUTRI / DEWAN AMBALAN ... / GUGUS DEPAN ... / PANGKALAN ... / MASA BAKTI ...
          (tiap bagian ditulis di baris baru).
        </div>
        <label class="form-label" for="number">Nomor surat <span class="text-secondary">(boleh kosong)</span></label>
        <input type="text" class="form-control w-input-md" id="number" name="number" maxlength="60" value="<?= e($m['number']) ?>" placeholder="422/...../2026">
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Kalimat pembuka (deskripsi)</h3>
        <p class="small text-secondary mb-2">
          Kata kunci yang otomatis diganti: <code>{tanggal}</code> = "<?= e($contoh) ?>",
          <code>{tanggal_angka}</code> = "<?= e(\App\Services\MinutesService::tanggal(date('Y-m-d'))) ?>",
          <code>{pemilihan}</code>, <code>{sekolah}</code>. Kosongkan untuk memakai kalimat bawaan.
        </p>
        <textarea class="form-control" id="desc" name="desc" rows="4" maxlength="1500" placeholder="<?= e($S::DEFAULT_DESC) ?>"><?= e($m['desc']) ?></textarea>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Logo kiri dan kanan</h3>
        <p class="small text-secondary">JPG, PNG, atau WEBP maksimal 3 MB. Disarankan PNG berlatar transparan. Bila dikosongkan, logo dari menu Tampilan dipakai.</p>
        <div class="row g-3">
          <?php foreach ($logos as $k => $label): ?>
            <?php $u = $S::logoUrl((string) $m[$k]); ?>
            <div class="col-md-6">
              <label class="form-label" for="<?= e($k) ?>"><?= e($label) ?></label>
              <?php if ($u !== null): ?>
                <div><div class="logo-preview"><img src="<?= e($u) ?>" alt="<?= e($label) ?>"></div></div>
                <div class="form-check mb-2">
                  <input class="form-check-input" type="checkbox" id="remove_<?= e($k) ?>" name="remove_<?= e($k) ?>" value="1">
                  <label class="form-check-label" for="remove_<?= e($k) ?>">Hapus logo ini</label>
                </div>
              <?php endif; ?>
              <input type="file" class="form-control" id="<?= e($k) ?>" name="<?= e($k) ?>" accept="image/jpeg,image/png,image/webp">
            </div>
          <?php endforeach; ?>
        </div>
      </div>

      <div class="glass p-4 mb-3">
        <h3 class="h5 mb-1">Penandatangan (maksimal 4)</h3>
        <p class="small text-secondary">
          Centang <strong>Aktifkan</strong> untuk penandatangan yang ikut dicetak, jadi Anda bisa memilih 1, 2, 3, atau 4.
          Dicetak dua per baris; bila jumlahnya ganjil, yang terakhir di tengah (cocok untuk "Mengetahui, Kepala Sekolah").
          Nama kosong dicetak sebagai titik-titik untuk diisi tangan. NIP/NTA boleh kosong.
        </p>
        <?php foreach ($signers as $i => $s): ?>
          <div class="sg-row">
            <div class="form-check mb-2">
              <input class="form-check-input" type="checkbox" id="sg_on_<?= $i ?>" name="sg_on[<?= $i ?>]" value="1"<?= (int) $s['on'] === 1 ? ' checked' : '' ?>>
              <label class="form-check-label fw-semibold" for="sg_on_<?= $i ?>">Aktifkan penandatangan <?= $i + 1 ?></label>
            </div>
            <div class="row g-2">
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_pre_<?= $i ?>">Teks di atas (opsional)</label>
                <input type="text" class="form-control form-control-sm" id="sg_pre_<?= $i ?>" name="sg_pre[<?= $i ?>]" maxlength="40" value="<?= e($s['pre']) ?>" placeholder="mis. Mengetahui,">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_role_<?= $i ?>">Sebagai (jabatan)</label>
                <input type="text" class="form-control form-control-sm" id="sg_role_<?= $i ?>" name="sg_role[<?= $i ?>]" maxlength="60" value="<?= e($s['role']) ?>" placeholder="mis. Ketua Panitia / Pembina">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_name_<?= $i ?>">Nama</label>
                <input type="text" class="form-control form-control-sm" id="sg_name_<?= $i ?>" name="sg_name[<?= $i ?>]" maxlength="100" value="<?= e($s['name']) ?>" placeholder="Nama lengkap dan gelar">
              </div>
              <div class="col-md-3">
                <label class="form-label small mb-1" for="sg_idn_<?= $i ?>">NIP / NTA (opsional)</label>
                <div class="input-group input-group-sm">
                  <select class="form-select" name="sg_idt[<?= $i ?>]" aria-label="Jenis nomor">
                    <option value="NIP"<?= $s['idt'] === 'NIP' ? ' selected' : '' ?>>NIP</option>
                    <option value="NTA"<?= $s['idt'] === 'NTA' ? ' selected' : '' ?>>NTA</option>
                  </select>
                  <input type="text" class="form-control" id="sg_idn_<?= $i ?>" name="sg_idn[<?= $i ?>]" maxlength="40" value="<?= e($s['idn']) ?>" placeholder="Nomor">
                </div>
              </div>
            </div>
          </div>
        <?php endforeach; ?>
      </div>

      <div class="d-flex gap-2 mb-4">
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Pengaturan</button>
        <a class="btn btn-outline-light" href="<?= e(url('/reports')) ?>">Batal</a>
      </div>
    </form>
  </div>
</div>