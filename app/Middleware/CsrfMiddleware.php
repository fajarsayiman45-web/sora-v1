<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Middleware;

final class CsrfMiddleware
{
    public static function verify(): void
    {
        $sent = (string) ($_POST['_token'] ?? '');
        $real = (string) ($_SESSION['_csrf'] ?? '');
        if ($real === '' || !hash_equals($real, $sent)) {
            abort(419, 'Sesi formulir telah berakhir. Muat ulang halaman lalu coba lagi.');
        }
    }
}