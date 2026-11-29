<?php
// NESTA-FASE32
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\Election;
use App\Models\User;
use App\Services\ArenaService;
use App\Services\AuditService;

final class ArenaController
{
    // ---------------- Pengaturan (Super Admin) ----------------
    public function index(): void
    {
        $rows = array_values(array_filter(Election::all(), static fn($r) => (string) $r['status'] !== 'draft'));
        $live = [];
        foreach ($rows as $r) {
            $live[(int) $r['id']] = ArenaService::liveEnabled((int) $r['id']);
        }
        View::render('arena/index', ['title' => 'Arena Perhitungan', 'rows' => $rows, 'live' => $live, 's' => ArenaService::settings()], 'main');
    }

    public function save(): void
    {
        $speed = Input::str('speed');
        $cd    = Input::str('countdown');
        if ($cd === '' || !ctype_digit($cd) || (int) $cd < 3 || (int) $cd > 60) {
            flash('error', 'Durasi countdown harus 3-60 detik.');
            redirect('/arena-pengaturan');
        }
        ArenaService::saveSettings($speed, Input::flag('music'), (int) $cd, Input::flag('reveal'));
        AuditService::log('arena_settings_saved', 'setting', null, 'Mengubah pengaturan Arena Perhitungan');
        flash('success', 'Pengaturan Arena disimpan.');
        redirect('/arena-pengaturan');
    }

    public function liveToggle(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $on  = Input::str('live') === '1';
        if ($on) {
            if ((string) $e['status'] !== 'active') {
                flash('error', 'Live counting hanya untuk pemilihan yang sedang Berlangsung.');
                redirect('/arena-pengaturan');
            }
            $row = User::findById((int) auth_user()['id']);
            if (!$row || !password_verify((string) ($_POST['password'] ?? ''), (string) $row['password_hash'])) {
                AuditService::log('arena_live_denied', 'election', (string) $eid, 'Mengaktifkan live ditolak: password salah');
                flash('error', 'Password salah. Live counting tidak diaktifkan.');
                redirect('/arena-pengaturan');
            }
        }
        ArenaService::setLive($eid, $on);
        AuditService::log($on ? 'arena_live_enabled' : 'arena_live_disabled', 'election', (string) $eid, ($on ? 'Live counting DIAKTIFKAN: ' : 'Live counting dimatikan: ') . $e['election_code']);
        flash('success', $on ? 'Live counting diaktifkan untuk ' . Election::displayName($e) . '. Hanya Super Admin dan Kepala Sekolah yang dapat membukanya.' : 'Live counting dimatikan.');
        redirect('/arena-pengaturan');
    }

    // ---------------- Arena hasil resmi ----------------
    public function show(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        $user = auth_user();
        if ((string) $e['status'] !== 'published') {
            abort(404, 'Hasil belum dibuka.');
        }
        if ($user === null && (int) Election::settings($eid)['result_public'] !== 1) {
            abort(403, 'Hasil pemilihan ini tidak dipublikasikan untuk umum.');
        }
        $this->page(ArenaService::payload($e, 'count'), '', url('/results/' . $eid), $this->back($user, $eid));
    }

    // ---------------- Arena live (opsional, mati bawaan) ----------------
    public function live(string $id): void
    {
        $e = $this->election($id);
        $eid = (int) $e['id'];
        if (!ArenaService::liveEnabled($eid)) {
            abort(403, 'Live counting belum diaktifkan oleh Super Admin.');
        }
        if ((string) $e['status'] !== 'active') {
            abort(403, 'Live counting hanya tersedia selama pemilihan berlangsung.');
        }
        AuditService::log('arena_live_opened', 'election', (string) $eid, 'Membuka Arena Live ' . $e['election_code']);
        $this->page(ArenaService::payload($e, 'live'), url('/arena/' . $eid . '/live.json'), '', $this->back(auth_user(), $eid));
    }

    public function liveData(string $id): void
    {
        $e = $this->election($id);
        if (!ArenaService::liveEnabled((int) $e['id']) || (string) $e['status'] !== 'active') {
            $this->json(['ok' => false, 'status' => (string) $e['status']], 403);
        }
        $this->json(['ok' => true] + ArenaService::liveData($e));
    }

    // ---------------- Simulasi (Super Admin) ----------------
    public function demo(): void
    {
        $n = isset($_GET['n']) && is_string($_GET['n']) && ctype_digit($_GET['n']) ? (int) $_GET['n'] : 8;
        $c = isset($_GET['c']) && is_string($_GET['c']) && ctype_digit($_GET['c']) ? (int) $_GET['c'] : 1;
        $this->page(ArenaService::demo($c, $n), '', '', url('/arena-pengaturan'));
    }

    // ------------------------------------------------------------------
    private function page(array $payload, string $liveUrl, string $finalUrl, string $backUrl): void
    {
        View::render('arena/show', [
            'title' => 'Arena Perhitungan', 'payload' => $payload, 'liveUrl' => $liveUrl, 'finalUrl' => $finalUrl, 'backUrl' => $backUrl,
        ], 'stage');
    }

    private function back(?array $user, int $eid): string
    {
        $role = (string) ($user['role'] ?? '');
        if ($role === 'kepala_sekolah') {
            return url('/ceremony');
        }
        if ($role === 'super_admin') {
            return url('/arena-pengaturan');
        }
        if ($role === 'admin') {
            return url('/dashboard');
        }
        return url('/login');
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