<?php // NESTA-FASE03
$manageable = ['admin', 'kepala_sekolah'];
?>
<div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3">
  <div>
    <h2 class="h3 mb-1">Akun Pengguna</h2>
    <p class="text-secondary mb-0">Akun yang bisa login ke panel. Pemilih tidak termasuk, mereka masuk lewat QR Code.</p>
  </div>
  <a class="btn btn-nesta" href="<?= e(url('/users/create')) ?>">+ Tambah Akun</a>
</div>

<div class="glass p-2 p-md-3">
  <div class="table-responsive">
    <table class="table table-nesta align-middle mb-0">
      <thead>
        <tr>
          <th>Nama</th><th>Username</th><th>Peran</th><th>Status</th><th>PIN</th><th>Login terakhir</th><th></th>
        </tr>
      </thead>
      <tbody>
      <?php foreach ($users as $u): ?>
        <?php $isMe = (int) $u['id'] === (int) $me['id']; ?>
        <tr>
          <td><?= e($u['full_name']) ?><?= $isMe ? ' <span class="text-secondary small">(Anda)</span>' : '' ?></td>
          <td><code><?= e($u['username']) ?></code></td>
          <td><?= e(\App\Services\AuthService::roleLabel($u['role_code'])) ?></td>
          <td>
            <?php if ((int) $u['is_active'] === 1): ?>
              <span class="badge text-bg-success">Aktif</span>
            <?php else: ?>
              <span class="badge text-bg-secondary">Nonaktif</span>
            <?php endif; ?>
          </td>
          <td>
            <?php if ($u['role_code'] === 'kepala_sekolah'): ?>
              <?= (int) $u['has_pin'] === 1 ? 'Sudah' : '<span class="text-warning">Belum</span>' ?>
            <?php else: ?>
              <span class="text-secondary">-</span>
            <?php endif; ?>
          </td>
          <td class="text-nowrap small text-secondary"><?= e($u['last_login_at'] ?? 'Belum pernah') ?></td>
          <td class="text-end">
            <?php if (!$isMe && in_array($u['role_code'], $manageable, true)): ?>
              <a class="btn btn-sm btn-outline-light" href="<?= e(url('/users/' . (int) $u['id'] . '/edit')) ?>">Kelola</a>
            <?php endif; ?>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </div>
</div>