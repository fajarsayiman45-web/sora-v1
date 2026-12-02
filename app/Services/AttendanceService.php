<?php
// NESTA-FASE41
declare(strict_types=1);

namespace App\Services;

/**
 * Daftar Hadir pemilih (bentuk formulir KPU) dan Rekap hasil.
 * Daftar hadir TIDAK memuat status sudah/belum memilih: kolom tanda tangan dikosongkan untuk diisi tangan.
 * Rekap hasil hanya memuat perolehan suara setelah pemilihan berstatus "published".
 */
final class AttendanceService
{
    /** Jumlah baris pada halaman pertama (kop besar) dan halaman berikutnya (kop kecil). */
    public const FIRST_ROWS = 12;
    public const NEXT_ROWS  = 17;

    public const BULAN = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

    public static function dateId(?string $dt): string
    {
        $t = $dt ? strtotime($dt) : false;
        if ($t === false) {
            return '-';
        }
        return (int) date('j', $t) . ' ' . self::BULAN[(int) date('n', $t) - 1] . ' ' . date('Y', $t);
    }

    /** Nama sekolah, kota, penandatangan dari menu Tampilan. */
    public static function school(): array
    {
        $b = BrandService::all();
        return [
            'name'      => trim((string) $b['school_name']),
            'city'      => trim((string) $b['school_city']),
            'principal' => trim((string) $b['principal_name']),
            'chair'     => trim((string) $b['committee_chair']),
        ];
    }

    /** @return string[] nama kelas / status yang ada (pemilih aktif) */
    public static function classes(int $electionId): array
    {
        $st = db()->prepare(
            "SELECT DISTINCT COALESCE(NULLIF(v.class_name, ''), :none) AS cname
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ev.election_id = :e AND v.is_active = 1 ORDER BY cname"
        );
        $st->execute(['e' => $electionId, 'none' => PendingService::NO_CLASS]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** Pemilih aktif, urut kelas lalu nama. $class kosong = semua. */
    public static function voters(int $electionId, string $class = ''): array
    {
        $w = ['ev.election_id = :e', 'v.is_active = 1'];
        $p = ['e' => $electionId];
        if ($class !== '') {
            if ($class === PendingService::NO_CLASS) {
                $w[] = "(v.class_name IS NULL OR v.class_name = '')";
            } else {
                $w[] = 'v.class_name = :cls';
                $p['cls'] = $class;
            }
        }
        $st = db()->prepare(
            'SELECT v.student_number, v.full_name, v.class_name
             FROM election_voters ev JOIN voters v ON v.id = ev.voter_id
             WHERE ' . implode(' AND ', $w) . ' ORDER BY v.class_name, v.full_name, v.id'
        );
        $st->execute($p);
        return $st->fetchAll();
    }

    /**
     * Membagi baris ke halaman.
     * 'extra' = true bila halaman terakhir terlalu penuh untuk memuat baris jumlah + tanda tangan,
     * sehingga penutup dicetak di halaman tambahan.
     * @return array{pages:array<int,array{from:int,rows:array}>,extra:bool}
     */
    public static function paginate(array $rows): array
    {
        $pages = [];
        $i = 0;
        $n = count($rows);
        do {
            $size    = $pages === [] ? self::FIRST_ROWS : self::NEXT_ROWS;
            $pages[] = ['from' => $i + 1, 'rows' => array_slice($rows, $i, $size)];
            $i += $size;
        } while ($i < $n);
        $cap   = count($pages) === 1 ? self::FIRST_ROWS : self::NEXT_ROWS - 3;
        $extra = count($pages[count($pages) - 1]['rows']) > $cap;
        return ['pages' => $pages, 'extra' => $extra];
    }

    /** Data untuk halaman rekap (kehadiran + hasil bila sudah dibuka). */
    public static function recap(array $e): array
    {
        $eid = (int) $e['id'];
        $ov  = MonitorService::overview($eid);
        $out = [
            'overview'  => $ov,
            'published' => (string) $e['status'] === 'published',
            'tally'     => null,
            'opened_at' => null,
        ];
        if ($out['published']) {
            $out['tally']     = ResultService::tally($eid);
            $out['opened_at'] = ResultService::openedAt($eid);
        }
        return $out;
    }
}
