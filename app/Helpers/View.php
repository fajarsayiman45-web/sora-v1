<?php
// NESTA-FASE02
declare(strict_types=1);

namespace App\Helpers;

final class View
{
    public static function render(string $view, array $data = [], string $layout = 'main', int $status = 200): void
    {
        http_response_code($status);
        extract($data, EXTR_SKIP);

        ob_start();
        require base_path('app/Views/' . $view . '.php');
        $content = ob_get_clean();

        require base_path('app/Views/layouts/' . $layout . '.php');
        unset($_SESSION['_old']);
    }

    public static function error(int $code, string $message = ''): void
    {
        $titles = [
            403 => 'Akses ditolak',
            404 => 'Halaman tidak ditemukan',
            405 => 'Metode tidak diizinkan',
            419 => 'Sesi formulir berakhir',
            500 => 'Terjadi kesalahan',
        ];
        self::render('errors/error', [
            'title'   => $titles[$code] ?? 'Kesalahan',
            'code'    => $code,
            'message' => $message,
        ], 'auth', $code);
    }
}