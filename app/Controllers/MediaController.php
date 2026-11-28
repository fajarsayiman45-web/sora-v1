<?php
// NESTA-FASE07
declare(strict_types=1);

namespace App\Controllers;

use App\Services\ResultService;
use App\Services\UploadService;

/**
 * Menampilkan foto calon dari storage (tidak bisa dibuka langsung).
 * Boleh dibuka oleh: admin yang login, pemilih yang sedang punya sesi memilih,
 * atau siapa saja jika pemilihannya sudah dibuka hasilnya dan diatur publik (Fase 07).
 */
final class MediaController
{
    public function show(string $name): void
    {
        $isAdmin = auth_user() !== null;
        $isVoter = is_array($_SESSION['voter'] ?? null) && !empty($_SESSION['voter']['ev_id']);
        if (!UploadService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        if (!$isAdmin && !$isVoter && !ResultService::photoIsPublic($name)) {
            abort(403, 'Akses ditolak.');
        }
        $file = UploadService::path($name);
        if (!is_file($file)) {
            abort(404, 'Berkas tidak ditemukan.');
        }

        session_write_close();   // supaya banyak foto bisa dimuat bersamaan
        header('Content-Type: image/jpeg');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, max-age=86400');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }
}