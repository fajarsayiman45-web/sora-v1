<?php
// NESTA-FASE08
// Cadangan otomatis lewat terminal. Contoh: php bin/backup.php 14   (simpan 14 cadangan otomatis terbaru)
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit('Not Found');
}

require dirname(__DIR__) . '/bootstrap/app.php';
require dirname(__DIR__) . '/bootstrap/database.php';
require dirname(__DIR__) . '/bootstrap/web.php';

$keep = (isset($argv[1]) && ctype_digit($argv[1])) ? (int) $argv[1] : 14;
$r = App\Services\BackupService::create(null);

if (!$r['ok']) {
    fwrite(STDERR, '[GAGAL] ' . $r['error'] . PHP_EOL);
    exit(1);
}

$removed = App\Services\BackupService::prune($keep);
echo '[OK] ' . $r['file'] . ' (' . App\Services\BackupService::humanSize($r['size']) . ')';
echo $removed > 0 ? ', ' . $removed . ' cadangan lama dihapus' : '';
echo PHP_EOL;