<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Candidate;
use App\Models\Category;
use App\Services\AuditService;
use App\Services\VotingService;

/** Halaman memilih untuk pemilih (tanpa login admin). Sesi pemilih dibuat oleh QrController setelah QR valid. */
final class VotingController
{
    /** kode => [nada, ikon, judul, teks] */
    private const MSG = [
        'nosession'  => ['bad',  '&#10007;', 'Sesi memilih tidak ditemukan', 'Scan ulang QR Code pada kartu Anda untuk masuk.'],
        'voted'      => ['ok',   '&#10003;', 'Suara sudah tercatat',        'Hak pilih pada kartu ini sudah digunakan. Terima kasih sudah berpartisipasi.'],
        'done'       => ['ok',   '&#10003;', 'Suara Anda tercatat',         'Terima kasih sudah memilih. Suara Anda bersifat rahasia dan tidak dapat diubah. Anda boleh menutup halaman ini.'],
        'notstarted' => ['wait', '!',        'Pemilihan belum dibuka',      'Pemilihan belum dimulai. Coba scan lagi saat pemilihan dibuka.'],
        'closed'     => ['wait', '!',        'Pemilihan sudah ditutup',     'Pemilihan sudah ditutup. Suara tidak dapat diberikan lagi.'],
        'demo'       => ['wait', '!',        'Pemilihan DEMO',              'Pemilihan DEMO menggunakan suara acak. QR Code tidak menerima suara nyata.'],
        'revoked'    => ['bad',  '&#10007;', 'QR Code tidak berlaku',       'QR Code ini sudah diganti dengan yang baru. Gunakan kartu terbaru atau hubungi panitia.'],
        'expired'    => ['bad',  '&#10007;', 'QR Code kedaluwarsa',         'Masa berlaku QR Code ini sudah habis. Hubungi panitia.'],
        'inactive'   => ['bad',  '&#10007;', 'Akun pemilih nonaktif',       'Anda tidak terdaftar sebagai pemilih aktif. Hubungi panitia.'],
        'incomplete' => ['bad',  '!',        'Pilihan belum lengkap',       'Pilih satu calon di setiap kategori, lalu kirim lagi.'],
        'error'      => ['bad',  '!',        'Terjadi kesalahan',           'Suara belum tercatat. Coba lagi, atau hubungi panitia bila terus gagal.'],
    ];

    public function ballot(): void
    {
        $c = VotingService::current();
        if ($c === null) {
            $this->message('nosession', 401);
            return;
        }
        if ($c['state'] !== 'ok') {
            $this->message($c['state']);
            return;
        }

        $row  = $c['row'];
        $eid  = (int) $row['election_id'];
        $opts = array_values(array_filter(
            Candidate::options($eid),
            static fn($o) => (int) $o['is_active'] === 1
        ));
        $cats = [];
        foreach (Category::forElection($eid) as $cat) {
            $cat['options'] = array_values(array_filter(
                $opts,
                static fn($o) => (int) $o['category_id'] === (int) $cat['id']
            ));
            if ($cat['options']) {
                $cats[] = $cat;
            }
        }
        if (!$cats) {
            $this->message('notstarted');
            return;
        }

        View::render('voting/ballot', [
            'title'      => 'Surat Suara',
            'row'        => $row,
            'categories' => $cats,
        ], 'vote');
    }

    public function store(): void
    {
        $c = VotingService::current();
        if ($c === null) {
            $this->message('nosession', 401);
            return;
        }
        if ($c['state'] !== 'ok') {
            $this->message($c['state']);
            return;
        }

        $choices = [];
        $raw = $_POST['choice'] ?? null;
        if (is_array($raw)) {
            foreach ($raw as $k => $v) {
                if (ctype_digit((string) $k) && is_string($v) && ctype_digit($v) && strlen($v) <= 10) {
                    $choices[(int) $k] = (int) $v;
                }
            }
        }

        $err = VotingService::cast((int) $c['row']['ev_id'], $c['th'], $choices);
        if ($err !== null) {
            if ($err === 'incomplete') {
                flash('error', 'Pilih satu calon di setiap kategori sebelum mengirim.');
                redirect('/vote');
            }
            $this->message($err);
            return;
        }

        // Catatan audit hanya menyebut pemilihan, TIDAK menyebut siapa pemilihnya.
        AuditService::log('vote_cast', 'election', (string) $c['row']['election_id'], 'Satu suara tercatat di ' . $c['row']['election_code']);

        unset($_SESSION['voter']);
        session_regenerate_id(true);
        redirect('/vote/done');
    }

    public function done(): void
    {
        $this->message('done');
    }

    private function message(string $key, int $code = 200): void
    {
        $m = self::MSG[$key] ?? self::MSG['error'];
        View::render('voting/message', [
            'title'   => 'Pemungutan Suara',
            'tone'    => $m[0],
            'icon'    => $m[1],
            'heading' => $m[2],
            'text'    => $m[3],
        ], 'auth', $code);
    }
}