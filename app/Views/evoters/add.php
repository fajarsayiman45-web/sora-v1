<?php // NESTA-FASE05
$id = (int) $e['id'];
?>
<link rel="stylesheet" href="<?= e(url('/assets/css/voters.css')) ?>">

<div class="mb-3"><a class="small" href="<?= e(url('/elections/' . $id . '/voters')) ?>">&larr; Kembali ke daftar pemilih</a></div>
<h2 class="h3 mb-1">Tambah Pemilih ke Pemilihan</h2>
<p class="text-secondary"><?= e(\App\Models\Election::displayName($e)) ?>. Hanya pemilih aktif yang belum terdaftar yang tampil di sini (<?= (int) $allAvailable ?> orang).</p>

<div class="glass p-3 mb-3">
  <form method="get" action="<?= e(url('/elections/' . $id . '/voters/add')) ?>" class="row g-2 align-items-center">
    <div class="col-md">
      <input type="search" class="form-control" name="q" value="<?= e($q) ?>" maxlength="100" placeholder="Cari nama atau NISN/NIP (hanya untuk daftar centang di bawah)">
    </div>
    <div class="col-md-3">
      <select class="form-select" name="class">
        <option value="">Semua kelas</option>
        <?php foreach ($classes as $c): ?>
          <option value="<?= e($c) ?>"<?= $class === $c ? ' selected' : '' ?>><?= e($c) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div class="col-md-auto d-flex gap-2">
      <button type="submit" class="btn btn-nesta">Saring</button>
      <?php if ($q !== '' || $class !== ''): ?><a class="btn btn-outline-light" href="<?= e(url('/elections/' . $id . '/voters/add')) ?>">Reset</a><?php endif; ?>
    </div>
  </form>
</div>

<form method="post" action="<?= e(url('/elections/' . $id . '/voters/add')) ?>" novalidate>
  <?= csrf_field() ?>

  <div class="glass p-4 mb-3">
    <h3 class="h5 mb-3">Cara menambahkan</h3>
    <div class="form-check mb-2">
      <input class="form-check-input" type="radio" name="mode" id="mode_all" value="all">
      <label class="form-check-label" for="mode_all">Semua pemilih aktif yang belum terdaftar (<?= (int) $allAvailable ?> orang)</label>
    </div>
    <div class="form-check mb-2">
      <input class="form-check-input" type="radio" name="mode" id="mode_class" value="class">
      <label class="form-check-label" for="mode_class">Satu kelas penuh:</label>
      <select class="form-select form-select-sm d-inline-block w-auto ms-2" name="class_name" aria-label="Pilih kelas">
        <option value="">Pilih kelas...</option>
        <?php foreach ($classes as $c): ?><option value="<?= e($c) ?>"><?= e($c) ?></option><?php endforeach; ?>
      </select>
    </div>
    <div class="form-check mb-3">
      <input class="form-check-input" type="radio" name="mode" id="mode_selected" value="selected" checked>
      <label class="form-check-label" for="mode_selected">Hanya yang saya centang di daftar bawah (<span data-selected-count>0</span> dipilih)</label>
    </div>
    <button type="submit" class="btn btn-nesta" data-loading-text="Menambahkan...">Tambahkan ke Pemilihan</button>
  </div>
  <div class="glass p-2 p-md-3 mb-4">
    <div class="small text-secondary mb-2 px-1">
      Menampilkan <?= count($available) ?> dari <?= (int) $availableTotal ?> pemilih<?= (int) $availableTotal > count($available) ? ' (gunakan penyaring untuk mempersempit)' : '' ?>.
    </div>
    <div class="table-responsive">
      <table class="table table-nesta table-sm align-middle mb-0">
        <thead>
          <tr>
            <th class="col-check"><input class="form-check-input" type="checkbox" data-check-all="ids[]" aria-label="Pilih semua"></th>
            <th>NISN/NIP</th><th>Nama</th><th>Kelas</th>
          </tr>
        </thead>
        <tbody>
        <?php if (!$available): ?>
          <tr><td colspan="4" class="text-center text-secondary py-4">Tidak ada pemilih yang bisa ditambahkan. Tambahkan data pemilih di menu "Pemilih" terlebih dahulu.</td></tr>
        <?php endif; ?>
        <?php foreach ($available as $v): ?>
          <tr>
            <td class="col-check"><input class="form-check-input" type="checkbox" name="ids[]" value="<?= (int) $v['id'] ?>" aria-label="Pilih <?= e($v['full_name']) ?>"></td>
            <td><code><?= e($v['student_number'] ?? '-') ?></code></td>
            <td><?= e($v['full_name']) ?></td>
            <td><?= e($v['class_name'] ?? '-') ?></td>
          </tr>
        <?php endforeach; ?>
        </tbody>
      </table>
    </div>
  </div>
</form>

<script src="<?= e(url('/assets/js/voters.js')) ?>"></script>