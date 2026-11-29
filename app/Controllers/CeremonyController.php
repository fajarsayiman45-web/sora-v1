<?php
// NESTA-FASE22
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\AuditService;
use App\Services\CeremonyService;
use App\Services\MonitorService;

/** Pembukaan hasil. Semua rute di sini hanya untuk peran kepala_sekolah (diatur di routes/web.php). */
final class CeremonyController
{
    public function index(): void
    {
        $row = User::findById((int) auth_user()['id']);
        View::render('ceremony/index', [
            'title'     => 'Pembukaan Hasil',
            'elections' => CeremonyService::listForCeremony(),
            'hasPin'    => $row && $row['pin_hash'] !== null,
        ], 'main');
    }

    public function stage(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        if ($e['status'] === 'published') {
            redirect('/results/' . $eid);
        }
        if ($e['status'] !== 'closed') {
            flash('error', 'Hasil baru dapat dibuka setelah pemilihan ditutup oleh panitia.');
            redirect('/ceremony');
        }
        $row = User::findById((int) auth_user()['id']);
        if (!$row || $row['pin_hash'] === null) {
            flash('error', 'Buat PIN rahasia Anda terlebih dahulu.');
            redirect('/pin');
        }
        View::render('ceremony/stage', [
            'title'    => 'Pembukaan Hasil',
            'e'        => $e,
            'settings' => Election::settings($eid),
        ], 'stage');
    }

    /** Fase 22: putar ulang pembukaan hasil. Tidak mengubah data suara maupun status pemilihan. */
    public function replay(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        if ($e['status'] !== 'published') {
            flash('error', 'Pemutaran ulang hanya untuk pemilihan yang hasilnya sudah dibuka.');
            redirect('/ceremony');
        }
        $row = User::findById((int) auth_user()['id']);
        if (!$row || $row['pin_hash'] === null) {
            flash('error', 'Buat PIN rahasia Anda terlebih dahulu.');
            redirect('/pin');
        }
        View::render('ceremony/stage', [
            'title'    => 'Pemutaran Ulang Hasil',
            'e'        => $e,
            'settings' => Election::settings($eid),
            'replay'   => true,
        ], 'stage');
    }

    /** Langkah 1: periksa PIN. Mengembalikan JSON. Juga dipakai untuk pemutaran ulang. */
    public function authorize(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];
        $replay = $e['status'] === 'published';

        if ($e['status'] !== 'closed' && !$replay) {
            $this->json(['ok' => false, 'message' => 'Pemilihan belum ditutup.'], 409);
        }
        $row = User::findById($uid);
        if (!$row || $row['pin_hash'] === null) {
            $this->json(['ok' => false, 'message' => 'PIN rahasia belum dibuat.'], 409);
        }
        if (CeremonyService::isLocked($uid)) {
            AuditService::log('result_locked', 'election', (string) $eid, 'Percobaan PIN ditolak: terkunci sementara');
            $this->json(['ok' => false, 'message' => 'Terlalu banyak PIN salah. Coba lagi dalam ' . CeremonyService::lockMinutes() . ' menit.'], 429);
        }

        $pin = (string) ($_POST['pin'] ?? '');
        if (!preg_match('/^\d{6}$/', $pin)) {
            $this->json(['ok' => false, 'message' => 'PIN harus 6 angka.'], 422);
        }
        if (!password_verify($pin, (string) $row['pin_hash'])) {
            CeremonyService::recordFailure($uid);
            CeremonyService::logOpening($eid, $uid, 'failed', $replay ? 'PIN salah (pemutaran ulang)' : 'PIN salah');
            AuditService::log('result_pin_failed', 'election', (string) $eid, 'PIN pembukaan hasil salah di ' . $e['election_code']);
            $left = CeremonyService::attemptsLeft($uid);
            $msg = $left > 0
                ? 'PIN salah. Sisa percobaan: ' . $left . '.'
                : 'PIN salah. Terkunci ' . CeremonyService::lockMinutes() . ' menit.';
            $this->json(['ok' => false, 'message' => $msg], 401);
        }

        if (!$replay) {
            $ov = MonitorService::overview($eid);
            if (!$ov['consistent']) {
                CeremonyService::logOpening($eid, $uid, 'failed', 'Jumlah suara tidak cocok dengan jumlah pemilih');
                AuditService::log('result_blocked', 'election', (string) $eid, 'Pembukaan hasil diblokir: jumlah suara tidak konsisten');
                $this->json(['ok' => false, 'message' => 'Jumlah suara tidak cocok dengan jumlah pemilih. Hasil tidak dapat dibuka. Hubungi panitia.'], 409);
            }
        }

        CeremonyService::clearFailures($uid);
        CeremonyService::arm($eid, $uid);
        AuditService::log(
            $replay ? 'result_replay_authorized' : 'result_authorized',
            'election',
            (string) $eid,
            ($replay ? 'PIN benar, pemutaran ulang hasil ' : 'PIN benar, otorisasi pembukaan hasil ') . $e['election_code']
        );
        $this->json(['ok' => true, 'countdown' => (int) Election::settings($eid)['countdown_seconds']]);
    }

    /** Langkah 2: setelah countdown, buka hasil (atau, pada pemutaran ulang, langsung ke layar perhitungan). */
    public function open(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $uid = (int) auth_user()['id'];

        if (!CeremonyService::isArmed($eid, $uid)) {
            $this->json(['ok' => false, 'message' => 'Otorisasi sudah berakhir. Ulangi dari awal.'], 403);
        }

        if ($e['status'] === 'published') {
            CeremonyService::disarm();
            AuditService::log('result_replayed', 'election', (string) $eid, 'Hasil diputar ulang: ' . $e['election_code']);
            $this->json(['ok' => true, 'url' => url('/results/' . $eid) . '?c=1']);
        }

        $err = CeremonyService::publish($eid, $uid);
        if ($err !== null) {
            AuditService::log('result_open_failed', 'election', (string) $eid, 'Pembukaan hasil gagal: ' . $err);
            $this->json(['ok' => false, 'message' => $err], 409);
        }
        AuditService::log(
            'result_opened',
            'election',
            (string) $eid,
            ((int) ($e['is_demo'] ?? 0) === 1 ? 'Hasil DEMO dibuka: ' : 'Hasil resmi dibuka: ') . $e['election_code']
        );
        $this->json(['ok' => true, 'url' => url('/results/' . $eid) . '?c=1']);
    }

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private function json(array $data, int $code = 200): never
    {
        session_write_close();
        http_response_code($code);
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        echo json_encode($data, JSON_UNESCAPED_UNICODE);
        exit;
    }
}