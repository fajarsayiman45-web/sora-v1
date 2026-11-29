<?php // NESTA-FASE05 ?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3"><a class="small" href="<?= e(url('/voters')) ?>">&larr; Kembali ke data pemilih</a></div>
    <div class="glass p-4 mb-3">
      <h2 class="h4 mb-2">Impor Pemilih dari CSV</h2>
      <p class="text-secondary">Cara termudah memasukkan ratusan siswa sekaligus.</p>
      <ol class="mb-3">
        <li>Unduh <a href="<?= e(url('/voters/template.csv')) ?>">template CSV</a> lalu buka di Excel.</li>
        <li>Isi 3 kolom: <code>NISN/NIP</code>, <code>nama</code>, <code>kelas</code>. Satu siswa per baris. Baris judul boleh dibiarkan.</li>
        <li>Simpan dengan <strong>Save As</strong>, jenis <strong>CSV (Comma delimited)</strong> atau <strong>CSV UTF-8</strong>.</li>
        <li>Unggah berkas di bawah ini.</li>
      </ol>
      <ul class="small text-secondary">
        <li>Maksimal 2000 baris dan 1 MB per berkas.</li>
        <li>NISN/NIP wajib diisi saat impor dan harus unik. NISN/NIP yang sudah ada tidak dobel: nama dan kelasnya diperbarui. Pemilih tanpa NISN/NIP dapat ditambahkan lewat formulir manual.</li>
        <li>Baris yang salah dilewati dan ditampilkan alasannya; baris yang benar tetap masuk.</li>
        <li>Pemisah kolom koma (,) atau titik koma (;) dikenali otomatis.</li>
      </ul>

      <form method="post" action="<?= e(url('/voters/import')) ?>" enctype="multipart/form-data" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="csv" class="form-label">Berkas CSV</label>
          <input type="file" class="form-control" id="csv" name="csv" accept=".csv,text/csv,text/plain" required>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Mengimpor...">Impor Sekarang</button>
          <a class="btn btn-outline-light" href="<?= e(url('/voters')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>