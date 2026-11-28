<?php // NESTA-FASE33
$id = (int) $e['id'];
$st = date('Y-m-d\TH:i', strtotime((string) $e['start_at']));
$en = date('Y-m-d\TH:i', strtotime((string) $e['end_at']));
?>
<div class="row justify-content-center">
  <div class="col-lg-7">
    <div class="mb-3"><a class="small" href="<?= e(url('/kelola-pemilihan')) ?>">&larr; Kembali ke Kelola Pemilihan</a></div>
    <div class="glass p-4">
      <h2 class="h4 mb-1">Ubah Pemilihan</h2>
      <p class="text-secondary">
        <code><?= e($e['election_code']) ?></code> &middot;
        <span class="badge <?= e(\App\Models\Election::statusBadge($e['status'])) ?>"><?= e(\App\Models\Election::statusLabel($e['status'])) ?></span>.
        Status, suara, dan calon tidak berubah dari halaman ini.
      </p>
      <form method="post" action="<?= e(url('/kelola-pemilihan/' . $id . '/update')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label class="form-label" for="election_name">Nama pemilihan</label>
          <input type="text" class="form-control" id="election_name" name="election_name" maxlength="150" value="<?= e($e['election_name']) ?>" required>
        </div>
        <div class="mb-3">
          <label class="form-label" for="description">Deskripsi <span class="text-secondary">(boleh kosong)</span></label>
          <textarea class="form-control" id="description" name="description" rows="3" maxlength="1000"><?= e((string) ($e['description'] ?? '')) ?></textarea>
        </div>
        <div class="row g-3 mb-4">
          <div class="col-md-6">
            <label class="form-label" for="start_at">Waktu mulai</label>
            <input type="datetime-local" class="form-control" id="start_at" name="start_at" value="<?= e($st) ?>" required>
          </div>
          <div class="col-md-6">
            <label class="form-label" for="end_at">Waktu selesai</label>
            <input type="datetime-local" class="form-control" id="end_at" name="end_at" value="<?= e($en) ?>" required>
          </div>
        </div>
        <div class="d-flex gap-2">
          <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Perubahan</button>
          <a class="btn btn-outline-light" href="<?= e(url('/kelola-pemilihan')) ?>">Batal</a>
        </div>
      </form>
    </div>
  </div>
</div>