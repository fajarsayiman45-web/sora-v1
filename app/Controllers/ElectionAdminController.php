<?php
// NESTA-FASE33
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\ElectionAdminService;

/** Kelola Pemilihan: ubah, lanjutkan, hapus. Hanya Super Admin (diatur di routes/web.php). */
final class ElectionAdminController
{
    public function index(): void
    {
        View::render('kelola/index', ['title' => 'Kelola Pemilihan', 'rows' => ElectionAdminService::all()], 'main');
    }

    public function edit(string $id): void
    {
        View::render('kelola/edit', ['title' => 'Ubah Pemilihan', 'e' => $this->election($id)], 'main');
    }

    public function update(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/kelola-pemilihan/' . $eid . '/edit';
        $name = (string) preg_replace('/\s+/u', ' ', Input::str('election_name'));
        $desc = Input::str('description');
        $s    = Election::parseInput(Input::str('start_at'));
        $en   = Election::parseInput(Input::str('end_at'));

        $errors = [];
        $len = mb_strlen($name);
        if ($len < 3 || $len > 150) {
            $errors[] = 'Nama pemilihan 3-150 karakter.';
        }
        if (mb_strlen($desc) > 1000) {
            $errors[] = 'Deskripsi maksimal 1000 karakter.';
        }
        if ($s === null || $en === null) {
            $errors[] = 'Waktu mulai dan selesai wajib diisi dengan benar.';
        } elseif ($en <= $s) {
            $errors[] = 'Waktu selesai harus setelah waktu mulai.';
        } elseif ((string) $e['status'] === 'active' && $en->getTimestamp() <= time()) {
            $errors[] = 'Untuk pemilihan yang sedang berlangsung, waktu selesai harus di masa depan.';
        }
        if ($errors) {
            flash('error', implode("\n", $errors));
            redirect($back);
        }
        if (!ElectionAdminService::updateInfo($e, $name, $desc !== '' ? $desc : null, $s->format('Y-m-d H:i:s'), $en->format('Y-m-d H:i:s'))) {
            flash('error', 'Perubahan gagal disimpan. Coba lagi.');
            redirect($back);
        }
        AuditService::log('election_edited_admin', 'election', (string) $eid, 'Super Admin mengubah data pemilihan ' . $e['election_code']);
        flash('success', 'Data pemilihan disimpan.');
        redirect('/kelola-pemilihan');
    }

    public function resume(string $id): void
    {
        $e  = $this->election($id);
        $en = Election::parseInput(Input::str('end_at'));
        if ($en === null || $en->getTimestamp() <= time()) {
            flash('error', 'Waktu selesai yang baru harus di masa depan.');
            redirect('/kelola-pemilihan');
        }
        $err = ElectionAdminService::resume($e, $en->format('Y-m-d H:i:s'));
        if ($err !== null) {
            flash('error', $err);
            redirect('/kelola-pemilihan');
        }
        AuditService::log('election_resumed', 'election', (string) $e['id'], 'Pemilihan DILANJUTKAN ' . $e['election_code'] . ' sampai ' . $en->format('d/m/Y H:i'));
        flash('success', Election::displayName($e) . ' berlangsung lagi sampai ' . $en->format('d/m/Y H:i') . '. Pemilih yang belum memilih bisa memilih.');
        redirect('/kelola-pemilihan');
    }

    public function destroy(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        if (Election::isPramukaDemo($e)) {
            flash('error', 'Pemilihan DEMO Pratama dilindungi dan tidak dapat dihapus.');
            redirect('/kelola-pemilihan');
        }
        $row = User::findById((int) auth_user()['id']);
        if (!$row || !password_verify((string) ($_POST['password'] ?? ''), (string) $row['password_hash'])) {
            AuditService::log('election_delete_denied', 'election', (string) $eid, 'Hapus ditolak: password salah (' . $e['election_code'] . ')');
            flash('error', 'Password salah. Pemilihan tidak dihapus.');
            redirect('/kelola-pemilihan');
        }
        if (strtoupper(Input::str('confirm')) !== 'HAPUS') {
            flash('error', 'Ketik kata HAPUS (huruf besar) pada kolom konfirmasi.');
            redirect('/kelola-pemilihan');
        }
        $err = ElectionAdminService::delete($e);
        if ($err !== null) {
            AuditService::log('election_delete_failed', 'election', (string) $eid, 'Hapus gagal: ' . $err);
            flash('error', $err);
            redirect('/kelola-pemilihan');
        }
        AuditService::log('election_deleted_admin', 'election', (string) $eid, 'PEMILIHAN DIHAPUS PERMANEN: ' . $e['election_code'] . ' (' . Election::displayName($e) . ', status ' . $e['status'] . ')');
        flash('success', 'Pemilihan "' . Election::displayName($e) . '" dihapus beserta suara, calon, dan daftar pemilihnya.');
        redirect('/kelola-pemilihan');
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }
}