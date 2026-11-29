<?php
// NESTA-FASE19
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\ResetService;

/** Reset pemilihan untuk uji coba. Hanya Super Admin (diatur di routes/web.php). */
final class ResetController
{
    public function index(): void
    {
        View::render('reset/index', [
            'title'   => 'Reset Pemilihan',
            'rows'    => ResetService::overview(),
            'allowed' => ResetService::allowed(),
        ], 'main');
    }

    public function run(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        $eid = (int) $e['id'];

        if (Election::isPramukaDemo($e)) {
            flash('error', 'Pemilihan DEMO Pratama tidak dapat direset dari menu ini.');
            redirect('/reset');
        }

        if (!ResetService::allowed()) {
            flash('error', 'Fitur reset dimatikan (ALLOW_RESET=false di file .env).');
            redirect('/reset');
        }

        $uid = (int) auth_user()['id'];
        $row = User::findById($uid);
        $pw  = (string) ($_POST['password'] ?? '');
        if (!$row || !password_verify($pw, (string) $row['password_hash'])) {
            AuditService::log('reset_failed', 'election', (string) $eid, 'Reset ditolak: password salah (' . $e['election_code'] . ')');
            flash('error', 'Password Anda salah. Reset dibatalkan.');
            redirect('/reset');
        }
        if (strtoupper(Input::str('confirm')) !== 'RESET') {
            flash('error', 'Ketik kata RESET (huruf besar) pada kolom konfirmasi.');
            redirect('/reset');
        }

        $r = ResetService::reset($e);
        if (!$r['ok']) {
            AuditService::log('reset_failed', 'election', (string) $eid, 'Reset gagal: ' . $r['message']);
            flash('error', $r['message']);
            redirect('/reset');
        }

        AuditService::log('election_reset', 'election', (string) $eid, 'RESET UJI COBA ' . $e['election_code'] . ': ' . $r['message']);
        flash('success', Election::displayName($e) . ': ' . $r['message']);
        redirect('/reset');
    }
}