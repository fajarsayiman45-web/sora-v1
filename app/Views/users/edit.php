<?php // NESTA-FASE03
$hasOld = !empty($_SESSION['_old']);
$nameVal  = $hasOld ? old('full_name') : (string) $row['full_name'];
$emailVal = $hasOld ? old('email')     : (string) ($row['email'] ?? '');
$id = (int) $row['id'];
$active = (int) $row['is_active'] === 1;
?>
<div class="row justify-content-center">
  <div class="col-lg-8">
    <div class="mb-3">
      <a class="small" href="<?= e(url('/users')) ?>">&larr; Kembali ke daftar akun</a>
    </div>

    <div class="glass p-4 mb-3">
      <h2 class="h4 mb-1">Kelola Akun</h2>
      <p class="text-secondary">
        <code><?= e($row['username']) ?></code> &middot;
        <?= e(\App\Services\AuthService::roleLabel($row['role_code'])) ?> &middot;
        <?= $active ? 'Aktif' : 'Nonaktif' ?>
      </p>

      <form method="post" action="<?= e(url('/users/' . $id . '/update')) ?>" novalidate>
        <?= csrf_field() ?>
        <div class="mb-3">
          <label for="full_name" class="form-label">Nama lengkap</label>
          <input type="text" class="form-control" id="full_name" name="full_name" maxlength="120"
                 value="<?= e($nameVal) ?>" required>
        </div>
        <div class="mb-4">
          <label for="email" class="form-label">Email <span class="text-secondary">(boleh kosong)</span></label>
          <input type="email" class="form-control" id="email" name="email" maxlength="120"
                 value="<?= e($emailVal) ?>" autocomplete="off">
        </div>
        <button type="submit" class="btn btn-nesta" data-loading-text="Menyimpan...">Simpan Perubahan</button>
      </form>
    </div>

    <div class="glass p-4">
      <h3 class="h5 mb-3">Tindakan akun</h3>

      <div class="action-row">
        <div>
          <div class="fw-semibold"><?= $active ? 'Nonaktifkan akun' : 'Aktifkan akun' ?></div>
          <div class="small text-secondary">
            <?= $active ? 'Pengguna langsung tidak bisa login dan sesi yang sedang berjalan terputus.' : 'Pengguna bisa login kembali.' ?>
          </div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/toggle')) ?>"
              data-confirm="<?= $active ? 'Nonaktifkan akun ini?' : 'Aktifkan akun ini?' ?>">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm <?= $active ? 'btn-outline-danger' : 'btn-outline-success' ?>">
            <?= $active ? 'Nonaktifkan' : 'Aktifkan' ?>
          </button>
        </form>
      </div>

      <div class="action-row">
        <div>
          <div class="fw-semibold">Reset password</div>
          <div class="small text-secondary">Membuat password sementara baru. Pengguna wajib menggantinya saat login.</div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/reset-password')) ?>"
              data-confirm="Reset password akun ini? Password lama tidak berlaku lagi.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-warning">Reset Password</button>
        </form>
      </div>

      <?php if ($row['role_code'] === 'kepala_sekolah'): ?>
      <div class="action-row">
        <div>
          <div class="fw-semibold">Reset PIN</div>
          <div class="small text-secondary">
            PIN saat ini: <?= (int) $row['has_pin'] === 1 ? 'sudah diatur' : 'belum diatur' ?>.
            Menghapus PIN agar Kepala Sekolah membuat yang baru (misalnya jika lupa).
          </div>
        </div>
        <form method="post" action="<?= e(url('/users/' . $id . '/clear-pin')) ?>"
              data-confirm="Hapus PIN akun ini? Kepala Sekolah harus membuat PIN baru.">
          <?= csrf_field() ?>
          <button type="submit" class="btn btn-sm btn-outline-warning">Reset PIN</button>
        </form>
      </div>
      <?php endif; ?>
    </div>
  </div>
</div>