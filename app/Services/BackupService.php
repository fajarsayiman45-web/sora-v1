<?php
// NESTA-FASE08
declare(strict_types=1);

namespace App\Services;

/**
 * Cadangan database dengan PHP murni (tanpa mysqldump), sehingga jalan juga di hosting bersama.
 * Berkas disimpan di storage/backups (folder yang tidak bisa dibuka langsung dari web).
 * Berkas cadangan berisi SELURUH data (termasuk hash password dan suara): perlakukan sebagai rahasia.
 */
final class BackupService
{
    public static function dir(): string
    {
        return base_path('storage/backups');
    }

    public static function isValidName(string $name): bool
    {
        return (bool) preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,120}\.sql(\.gz)?$/', $name);
    }

    public static function path(string $name): string
    {
        return self::dir() . DIRECTORY_SEPARATOR . $name;
    }

    public static function humanSize(int $b): string
    {
        if ($b < 1024) {
            return $b . ' B';
        }
        if ($b < 1048576) {
            return round($b / 1024, 1) . ' KB';
        }
        return round($b / 1048576, 1) . ' MB';
    }

    /** @return array{ok:bool,file:string,size:int,error:string} */
    public static function create(?int $userId): array
    {
        @set_time_limit(300);
        $dir = self::dir();
        if (!is_dir($dir) && !@mkdir($dir, 0775, true)) {
            return ['ok' => false, 'file' => '', 'size' => 0, 'error' => 'Folder storage/backups tidak dapat dibuat.'];
        }
        if (!is_writable($dir)) {
            return ['ok' => false, 'file' => '', 'size' => 0, 'error' => 'Folder storage/backups tidak dapat ditulisi.'];
        }

        $gz    = function_exists('gzopen');
        $name  = 'nesta-backup-' . date('Ymd-His') . '-' . bin2hex(random_bytes(3)) . ($gz ? '.sql.gz' : '.sql');
        $final = self::path($name);
        $part  = $final . '.part';

        try {
            $h = $gz ? @gzopen($part, 'wb6') : @fopen($part, 'wb');
            if (!$h) {
                throw new \RuntimeException('Berkas cadangan tidak dapat dibuat.');
            }
            $write = static function (string $s) use ($h, $gz): void {
                if ($gz) {
                    gzwrite($h, $s);
                } else {
                    fwrite($h, $s);
                }
            };

            $pdo = db();
            $write("-- " . BrandService::APP_NAME . " backup\n-- Dibuat   : " . date('c') . "\n-- Database : " . (string) config('database.name') . "\n\n");
            $write("SET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS=0;\nSET UNIQUE_CHECKS=0;\nSET SQL_MODE='NO_AUTO_VALUE_ON_ZERO';\n\n");

            $tables = $pdo->query("SHOW FULL TABLES WHERE Table_type = 'BASE TABLE'")->fetchAll(\PDO::FETCH_COLUMN, 0);
            foreach ($tables as $t) {
                $q      = '`' . str_replace('`', '``', (string) $t) . '`';
                $create = $pdo->query('SHOW CREATE TABLE ' . $q)->fetch(\PDO::FETCH_NUM);
                $write('DROP TABLE IF EXISTS ' . $q . ";\n" . $create[1] . ";\n\n");

                $rows  = $pdo->query('SELECT * FROM ' . $q);
                $batch = [];
                while ($r = $rows->fetch(\PDO::FETCH_NUM)) {
                    $vals = [];
                    foreach ($r as $v) {
                        $vals[] = $v === null ? 'NULL' : $pdo->quote((string) $v);
                    }
                    $batch[] = '(' . implode(',', $vals) . ')';
                    if (count($batch) >= 100) {
                        $write('INSERT INTO ' . $q . " VALUES\n" . implode(",\n", $batch) . ";\n");
                        $batch = [];
                    }
                }
                if ($batch) {
                    $write('INSERT INTO ' . $q . " VALUES\n" . implode(",\n", $batch) . ";\n");
                }
                $rows->closeCursor();
                $write("\n");
            }
            $write("SET FOREIGN_KEY_CHECKS=1;\n-- SELESAI\n");

            if ($gz) {
                gzclose($h);
            } else {
                fclose($h);
            }
            if (!is_file($part) || (int) filesize($part) < 100 || !@rename($part, $final)) {
                throw new \RuntimeException('Berkas cadangan tidak lengkap.');
            }
        } catch (\Throwable $e) {
            @unlink($part);
            error_log('[backup] ' . $e->getMessage());
            self::log($name, 0, 'failed', $userId);
            return ['ok' => false, 'file' => $name, 'size' => 0, 'error' => $e->getMessage()];
        }

        $size = (int) filesize($final);
        self::log($name, $size, 'success', $userId);
        return ['ok' => true, 'file' => $name, 'size' => $size, 'error' => ''];
    }

    private static function log(string $name, int $size, string $status, ?int $userId): void
    {
        try {
            $st = db()->prepare('INSERT INTO backup_logs (file_name, file_size, status, created_by) VALUES (:f, :s, :st, :u)');
            $st->execute(['f' => substr($name, 0, 200), 's' => $size, 'st' => $status, 'u' => $userId]);
        } catch (\Throwable $e) {
            error_log('[backup-log] ' . $e->getMessage());
        }
    }

    /** @return array<int,array{name:string,size:int,time:int}> terbaru di atas */
    public static function listFiles(): array
    {
        $out = [];
        foreach (glob(self::dir() . DIRECTORY_SEPARATOR . '*.sql*') ?: [] as $f) {
            $n = basename($f);
            if (!self::isValidName($n) || !is_file($f)) {
                continue;
            }
            $out[] = ['name' => $n, 'size' => (int) filesize($f), 'time' => (int) filemtime($f)];
        }
        usort($out, static fn($a, $b) => $b['time'] <=> $a['time']);
        return $out;
    }

    public static function delete(string $name): bool
    {
        if (!self::isValidName($name)) {
            return false;
        }
        $p = self::path($name);
        return is_file($p) && @unlink($p);
    }

    /** Menghapus cadangan otomatis (nesta-backup-*) yang lebih lama dari $keep terbaru. */
    public static function prune(int $keep): int
    {
        $files = array_values(array_filter(self::listFiles(), static fn($f) => str_starts_with($f['name'], 'nesta-backup-')));
        $n = 0;
        foreach (array_slice($files, max(1, $keep)) as $f) {
            if (@unlink(self::path($f['name']))) {
                $n++;
            }
        }
        return $n;
    }

    public static function recentLogs(int $limit = 10): array
    {
        $limit = max(1, $limit);
        return db()->query(
            "SELECT b.file_name, b.file_size, b.status, b.created_at, u.username
             FROM backup_logs b LEFT JOIN users u ON u.id = b.created_by
             ORDER BY b.id DESC LIMIT {$limit}"
        )->fetchAll();
    }
}