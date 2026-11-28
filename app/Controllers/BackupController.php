<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Controllers;

use App\Helpers\View;
use App\Services\AuditService;
use App\Services\BackupService;

/** Cadangan database (hanya Super Admin; diatur di routes/web.php). */
final class BackupController
{
    public function index(): void
    {
        View::render('backup/index', [
            'title' => 'Backup',
            'files' => BackupService::listFiles(),
            'logs'  => BackupService::recentLogs(10),
        ], 'main');
    }

    public function create(): void
    {
        $r = BackupService::create((int) auth_user()['id']);
        if (!$r['ok']) {
            AuditService::log('backup_failed', 'backup', null, 'Pembuatan cadangan gagal');
            flash('error', 'Cadangan gagal dibuat. ' . $r['error']);
            redirect('/backup');
        }
        AuditService::log('backup_created', 'backup', null, 'Cadangan dibuat: ' . $r['file']);
        flash('success', 'Cadangan dibuat: ' . $r['file'] . ' (' . BackupService::humanSize($r['size']) . '). Unduh dan simpan salinannya di tempat aman.');
        redirect('/backup');
    }

    public function download(string $name): void
    {
        $file = $this->file($name);
        AuditService::log('backup_downloaded', 'backup', null, 'Mengunduh cadangan ' . $name);

        session_write_close();
        header('Content-Type: application/octet-stream');
        header('Content-Disposition: attachment; filename="' . $name . '"');
        header('Content-Length: ' . (string) filesize($file));
        header('Cache-Control: private, no-store');
        header('X-Content-Type-Options: nosniff');
        readfile($file);
        exit;
    }

    public function delete(string $name): void
    {
        $this->file($name);
        if (!BackupService::delete($name)) {
            flash('error', 'Berkas cadangan gagal dihapus.');
            redirect('/backup');
        }
        AuditService::log('backup_deleted', 'backup', null, 'Menghapus cadangan ' . $name);
        flash('success', 'Cadangan dihapus.');
        redirect('/backup');
    }

    private function file(string $name): string
    {
        if (!BackupService::isValidName($name)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        $p = BackupService::path($name);
        if (!is_file($p)) {
            abort(404, 'Berkas tidak ditemukan.');
        }
        return $p;
    }
}