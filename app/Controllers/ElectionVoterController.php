<?php
// NESTA-FASE05
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\Input;
use App\Helpers\View;
use App\Models\CardDesign;
use App\Models\Election;
use App\Models\Voter;
use App\Services\AuditService;
use App\Services\QRService;

/** Pemilih di dalam satu pemilihan: daftar, tambah, hapus, dan penerbitan QR Code. */
final class ElectionVoterController
{
    private const PER_PAGE = 50;

    public function index(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $q      = self::get('q', 100);
        $filter = self::get('filter', 10);
        if (!in_array($filter, ['noqr', 'hasqr', 'voted', 'notvoted'], true)) {
            $filter = '';
        }

        $total = Voter::countInElection($eid, $q, $filter);
        $pages = max(1, (int) ceil($total / self::PER_PAGE));
        $page  = min($pages, max(1, (int) ($_GET['page'] ?? 1)));

        // Kunci sekali pakai: mencegah QR diterbitkan dua kali karena halaman di-refresh.
        $batch = bin2hex(random_bytes(16));
        $_SESSION['_qr_batch'] = $batch;

        View::render('evoters/index', [
            'title'   => 'Pemilih dan QR',
            'e'       => $e,
            'open'    => self::isOpen($e),
            'stats'   => Voter::electionStats($eid),
            'rows'    => Voter::inElection($eid, $q, $filter, self::PER_PAGE, ($page - 1) * self::PER_PAGE),
            'q'       => $q,
            'filter'  => $filter,
            'total'   => $total,
            'page'    => $page,
            'pages'   => $pages,
            'batch'   => $batch,
            'baseUrl' => QRService::defaultBaseUrl(),
            'design'  => CardDesign::forElection($eid),
        ], 'main');
    }

    public function addForm(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        $q     = self::get('q', 100);
        $class = self::get('class', 30);

        View::render('evoters/add', [
            'title'          => 'Tambah Pemilih ke Pemilihan',
            'e'              => $e,
            'q'              => $q,
            'class'          => $class,
            'classes'        => Voter::classes(),
            'available'      => Voter::available($eid, $q, $class, 300),
            'availableTotal' => Voter::countAvailable($eid, $q, $class),
            'allAvailable'   => Voter::countAvailable($eid, '', ''),
        ], 'main');
    }

    public function add(string $id): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        $back = '/elections/' . $eid . '/voters/add';
        $mode = Input::str('mode');

        if ($mode === 'all') {
            $n = Voter::addAll($eid);
        } elseif ($mode === 'class') {
            $class = Input::str('class_name');
            if ($class === '' || !in_array($class, Voter::classes(), true)) {
                flash('error', 'Pilih kelas yang tersedia.');
                redirect($back);
            }
            $n = Voter::addByClass($eid, $class);
        } elseif ($mode === 'selected') {
            $ids = self::ids('ids');
            if (!$ids) {
                flash('error', 'Centang minimal satu pemilih.');
                redirect($back);
            }
            $n = Voter::addSelected($eid, $ids);
        } else {
            flash('error', 'Pilih cara menambahkan pemilih.');
            redirect($back);
        }

        AuditService::log('election_voters_added', 'election', (string) $eid, $n . ' pemilih ditambahkan (' . $mode . ') ke ' . $e['election_code']);
        flash('success', $n . ' pemilih ditambahkan ke pemilihan ini.' . ($n > 0 ? ' Jangan lupa membuat QR Code untuk mereka.' : ''));
        redirect('/elections/' . $eid . '/voters');
    }

    public function remove(string $id, string $evid): void
    {
        $e   = $this->election($id);
        $eid = (int) $e['id'];
        $this->mustBeOpen($e);
        if (!ctype_digit($evid) || !Voter::removeFromElection((int) $evid, $eid)) {
            flash('error', 'Pemilih tidak dapat dihapus dari pemilihan (sudah memberikan suara atau tidak ditemukan).');
            redirect('/elections/' . $eid . '/voters');
        }
        AuditService::log('election_voter_removed', 'election', (string) $eid, 'Mengeluarkan satu pemilih dari ' . $e['election_code']);
        flash('success', 'Pemilih dikeluarkan dari pemilihan ini.');
        redirect('/elections/' . $eid . '/voters');
    }

    /** Menerbitkan QR lalu LANGSUNG menampilkan halaman cetak (token asli tidak pernah disimpan). */
    public function generate(string $id): void
    {
        $e    = $this->election($id);
        $eid  = (int) $e['id'];
        $back = '/elections/' . $eid . '/voters';
        $this->mustBeOpen($e);

        $real = (string) ($_SESSION['_qr_batch'] ?? '');
        unset($_SESSION['_qr_batch']);
        if ($real === '' || !hash_equals($real, Input::str('batch'))) {
            flash('error', 'Permintaan ini sudah diproses atau kedaluwarsa (mungkin halaman di-refresh). Periksa daftar di bawah lalu coba lagi.');
            redirect($back);
        }

        $scope = Input::str('scope');
        if (!in_array($scope, ['missing', 'one', 'all'], true)) {
            flash('error', 'Pilihan penerbitan QR tidak valid.');
            redirect($back);
        }
        $evId = null;
        if ($scope === 'one') {
            $x = Input::str('ev_id');
            if (!ctype_digit($x)) {
                flash('error', 'Pemilih tidak valid.');
                redirect($back);
            }
            $evId = (int) $x;
        }
        $base = QRService::sanitizeBase(Input::str('base_url'));
        if ($base === null) {
            flash('error', 'Alamat website untuk QR tidak valid. Contoh: https://evoting.sekolah.sch.id');
            redirect($back);
        }

        $targets = Voter::qrTargets($eid, $scope, $evId);
        if (!$targets) {
            flash('error', 'Tidak ada pemilih yang perlu dibuatkan QR Code.');
            redirect($back);
        }

        @set_time_limit(180);
        $expires = date('Y-m-d H:i:s', strtotime((string) $e['end_at'] . ' +1 day'));
        try {
            $cards = QRService::issue($targets, $expires, $base);
        } catch (\Throwable $ex) {
            error_log('[qr] ' . $ex->getMessage());
            flash('error', 'QR Code gagal dibuat dan dibatalkan seluruhnya. Pesan: ' . $ex->getMessage());
            redirect($back);
        }

        AuditService::log('qr_issued', 'election', (string) $eid, count($cards) . ' QR Code diterbitkan (' . $scope . ') untuk ' . $e['election_code']);

        $design = CardDesign::forElection($eid);
        $sheet  = [];
        foreach ($cards as $c) {
            $sheet[] = [
                'name'     => (string) $c['name'],
                'class'    => (string) ($c['class_name'] ?? ''),
                'nis'      => (string) $c['nis'],
                'election' => (string) $e['election_name'],
                'qr_html'  => (string) $c['qr_html'],
            ];
        }

        View::render('qr/print', [
            'title'     => 'Cetak Kartu Login',
            'e'         => $e,
            'design'    => $design,
            'cards'     => $sheet,
            'back'      => url($back),
            'designCss' => url('/elections/' . $eid . '/card.css') . '?v=' . rawurlencode((string) $design['updated_at']),
        ], 'print');
    }

    // ------------------------------------------------------------------

    private function election(string $id): array
    {
        $row = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$row) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        return $row;
    }

    private static function isOpen(array $e): bool
    {
        return in_array((string) $e['status'], ['draft', 'scheduled', 'active'], true);
    }

    private function mustBeOpen(array $e): void
    {
        if (!self::isOpen($e)) {
            flash('error', 'Pemilihan sudah ditutup. Daftar pemilih dan QR Code tidak dapat diubah lagi.');
            redirect('/elections/' . (int) $e['id'] . '/voters');
        }
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }

    /** @return int[] */
    private static function ids(string $key): array
    {
        $a = $_POST[$key] ?? null;
        if (!is_array($a)) {
            return [];
        }
        $out = [];
        foreach ($a as $v) {
            if (is_string($v) && ctype_digit($v) && strlen($v) <= 10) {
                $out[(int) $v] = true;
            }
            if (count($out) >= 2000) {
                break;
            }
        }
        return array_keys($out);
    }
}