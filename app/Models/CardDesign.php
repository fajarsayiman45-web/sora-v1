<?php
// NESTA-FASE04C
declare(strict_types=1);

namespace App\Models;

/** Desain kartu login (kartu QR pemilih) per pemilihan. */
final class CardDesign
{
    public const DEFAULTS = [
        'orientation'     => 'landscape',
        'bg_color'        => '#0b1020',
        'text_color'      => '#ffffff',
        'accent_color'    => '#38bdf8',
        'overlay_pct'     => 35,
        'background_path' => null,
        'logo_path'       => null,
        'photo2_path'     => null,
        'title'           => 'KARTU PEMILIH',
        'subtitle'        => null,
        'footer_text'     => 'Scan QR Code ini untuk masuk dan memilih. Jangan bagikan kepada siapa pun.',
        'qr_side'         => 'right',
        'show_name'       => 1,
        'show_class'      => 1,
        'show_nis'        => 1,
        'show_election'   => 1,
    ];

    private const COLS = [
        'orientation', 'bg_color', 'text_color', 'accent_color', 'overlay_pct', 'background_path', 'logo_path', 'photo2_path',
        'title', 'subtitle', 'footer_text', 'qr_side', 'show_name', 'show_class', 'show_nis', 'show_election',
    ];

    public static function isHex(string $c): bool
    {
        return (bool) preg_match('/^#[0-9a-f]{6}$/', $c);
    }

    /** Desain tersimpan, atau nilai awal jika belum pernah disimpan. Kunci 'exists' menandai sudah tersimpan. */
    public static function forElection(int $electionId): array
    {
        $st = db()->prepare('SELECT * FROM card_designs WHERE election_id = :e LIMIT 1');
        $st->execute(['e' => $electionId]);
        $row = $st->fetch();

        $out = self::DEFAULTS;
        $out['exists']     = (bool) $row;
        $out['updated_at'] = $row ? (string) $row['updated_at'] : '0';
        if ($row) {
            foreach (self::COLS as $c) {
                $out[$c] = $row[$c];
            }
        }
        foreach (['bg_color', 'text_color', 'accent_color'] as $c) {
            $out[$c] = strtolower((string) $out[$c]);
            if (!self::isHex($out[$c])) {
                $out[$c] = self::DEFAULTS[$c];
            }
        }
        return $out;
    }

    public static function save(int $electionId, array $d): void
    {
        $exists = self::forElection($electionId)['exists'];
        $params = [];
        foreach (self::COLS as $c) {
            $params[$c] = array_key_exists($c, $d) ? $d[$c] : self::DEFAULTS[$c];
        }
        $params['election_id'] = $electionId;

        if ($exists) {
            $set = implode(', ', array_map(static fn($c) => $c . ' = :' . $c, self::COLS));
            db()->prepare('UPDATE card_designs SET ' . $set . ' WHERE election_id = :election_id')->execute($params);
        } else {
            $all  = array_merge(['election_id'], self::COLS);
            $cols = implode(', ', $all);
            $ph   = implode(', ', array_map(static fn($c) => ':' . $c, $all));
            db()->prepare('INSERT INTO card_designs (' . $cols . ') VALUES (' . $ph . ')')->execute($params);
        }
    }

    /** @return string[] berkas gambar milik desain ini */
    public static function files(int $electionId): array
    {
        $d = self::forElection($electionId);
        return array_values(array_filter([$d['background_path'], $d['logo_path'], $d['photo2_path']], static fn($f) => $f !== null && $f !== ''));
    }

    /** Menghapus desain; mengembalikan nama berkas yang harus dihapus dari disk. */
    public static function delete(int $electionId): array
    {
        $files = self::files($electionId);
        $st = db()->prepare('DELETE FROM card_designs WHERE election_id = :e');
        $st->execute(['e' => $electionId]);
        return $files;
    }

    /** Pemilihan lain yang sudah punya desain (untuk fitur salin). */
    public static function otherWithDesign(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT e.id, e.election_name, e.is_demo FROM card_designs c JOIN elections e ON e.id = c.election_id
             WHERE e.id <> :e ORDER BY e.created_at DESC, e.id DESC'
        );
        $st->execute(['e' => $electionId]);
        return $st->fetchAll();
    }

    /** Gambar QR palsu (hanya contoh tampilan). QR asli dibuat di Fase 05. */
    public static function placeholderQr(): string
    {
        // NESTA-FASE39: pakai QR asli dengan panjang isi yang sama seperti kartu sungguhan,
        // agar ukuran dan kerapatan QR di pratinjau = hasil cetak di "Pemilih dan QR".
        try {
            $len = 2 * max(16, (int) config('security.token_bytes', 16));
            return \App\Services\QRService::svg(\App\Services\QRService::defaultBaseUrl() . '/v/' . str_repeat('0', $len));
        } catch (\Throwable $e) {
            // library QR belum terpasang: pakai gambar contoh lama di bawah
        }
        $n = 25;
        $path = '';
        for ($y = 0; $y < $n; $y++) {
            for ($x = 0; $x < $n; $x++) {
                $inFinder = ($x < 8 && $y < 8) || ($x >= $n - 8 && $y < 8) || ($x < 8 && $y >= $n - 8);
                if ($inFinder) {
                    continue;
                }
                if ((crc32($x . ':' . $y . ':nesta') & 3) < 2) {
                    $path .= 'M' . $x . ' ' . $y . 'h1v1h-1z';
                }
            }
        }
        $finders = '';
        foreach ([[0, 0], [$n - 7, 0], [0, $n - 7]] as $f) {
            [$fx, $fy] = $f;
            $finders .= '<rect x="' . $fx . '" y="' . $fy . '" width="7" height="7" fill="#000"/>'
                . '<rect x="' . ($fx + 1) . '" y="' . ($fy + 1) . '" width="5" height="5" fill="#fff"/>'
                . '<rect x="' . ($fx + 2) . '" y="' . ($fy + 2) . '" width="3" height="3" fill="#000"/>';
        }
        return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 25 25" shape-rendering="crispEdges" role="img" aria-label="Contoh QR Code">'
            . '<rect width="25" height="25" fill="#fff"/><path d="' . $path . '" fill="#000"/>' . $finders . '</svg>';
    }
}