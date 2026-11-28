<?php
// NESTA-FASE06
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\QRService;

/**
 * Halaman publik yang dibuka saat QR Code di-scan: /v/{token}.
 * Fase 06: jika QR valid, pemilih dibuatkan sesi memilih lalu diarahkan ke /vote
 * (alamat berisi token langsung ditinggalkan agar token tidak tertinggal di riwayat browser).
 */
final class QrController
{
    public function landing(string $token): void
    {
        header('X-Robots-Tag: noindex, nofollow');
        $ip = client_ip();

        if (QRService::isThrottled($ip)) {
            $this->show('throttled', null, 429);
            return;
        }

        $token = strtolower($token);
        if (!QRService::isWellFormed($token)) {
            QRService::recordFailure($ip);
            $this->show('invalid', null, 404);
            return;
        }

        $row = QRService::lookup($token);
        if ($row === null) {
            QRService::recordFailure($ip);
            $this->show('invalid', null, 404);
            return;
        }

        $state = QRService::state($row);
        if ($state === 'ok') {
            session_regenerate_id(true);
            $_SESSION['voter'] = [
                'ev_id' => (int) $row['ev_id'],
                'th'    => QRService::hash($token),
                'at'    => time(),
            ];
            redirect('/vote');
        }

        $this->show($state, $row, 200);
    }

    private function show(string $state, ?array $row, int $code): void
    {
        View::render('qr/status', [
            'title' => 'Pemeriksaan QR Code',
            'state' => $state,
            'row'   => $row,
        ], 'auth', $code);
    }
}