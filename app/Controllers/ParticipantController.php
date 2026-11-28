<?php
// NESTA-FASE15
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Models\Election;
use App\Services\ParticipantService;

/** Daftar pemilih dari halaman Monitoring (Super Admin dan Admin/Panitia; diatur di routes/web.php). */
final class ParticipantController
{
    public function show(string $id): void
    {
        $e = ctype_digit($id) ? Election::find((int) $id) : null;
        if (!$e) {
            abort(404, 'Pemilihan tidak ditemukan.');
        }
        $eid = (int) $e['id'];

        $f = self::get('f', 10);
        if ($f === 'pending') {
            redirect('/elections/' . $eid . '/pending');
        }
        if (!in_array($f, ['active', 'voted'], true)) {
            $f = 'active';
        }
        $q     = self::get('q', 100);
        $class = self::get('class', 30);
        $names = ParticipantService::classNames($eid);
        if ($class !== '' && !in_array($class, $names, true)) {
            $class = '';
        }

        View::render('monitor/list', [
            'title'   => 'Daftar Pemilih',
            'e'       => $e,
            'f'       => $f,
            'q'       => $q,
            'class'   => $class,
            'names'   => $names,
            'counts'  => ParticipantService::counts($eid),
            'rows'    => ParticipantService::rows($eid, $f, $q, $class, 2000),
        ], 'main');
    }

    private static function get(string $key, int $max): string
    {
        $v = $_GET[$key] ?? null;
        return is_string($v) ? mb_substr(trim($v), 0, $max) : '';
    }
}