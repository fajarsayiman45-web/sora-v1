<?php
// NESTA-FASE05 + NESTA-FASE39
declare(strict_types=1);

namespace App\Services;

use Endroid\QrCode\Builder\Builder;
use Endroid\QrCode\Encoding\Encoding;
use Endroid\QrCode\ErrorCorrectionLevel;
use Endroid\QrCode\RoundBlockSizeMode;
use Endroid\QrCode\Writer\SvgWriter;

/**
 * QR Code pemilih.
 *  - Token acak (random_bytes) hanya ada di memori saat QR dibuat dan dicetak.
 *  - Di database hanya disimpan HMAC-SHA256 dari token (dikunci dengan TOKEN_PEPPER di .env).
 *  - QR berisi alamat: {alamat website}/v/{token}
 */
final class QRService
{
    // NESTA-FASE39: pinggiran putih di dalam gambar QR (satuan kotak kecil).
    // Ditambah padding putih .vcard-qr (.35em = 1,12 mm) totalnya sekitar 4 kotak, sesuai anjuran.
    private const QUIET = 2;

    public static function newToken(): string
    {
        return bin2hex(random_bytes(max(16, (int) config('security.token_bytes', 16))));
    }

    public static function isWellFormed(string $token): bool
    {
        return (bool) preg_match('/^[a-f0-9]{32,128}$/', $token);
    }

    public static function hash(string $token): string
    {
        $pepper = (string) config('security.token_pepper', '');
        if ($pepper === '') {
            throw new \RuntimeException('TOKEN_PEPPER di file .env masih kosong.');
        }
        return hash_hmac('sha256', $token, $pepper);
    }

    /** Alamat dasar yang disarankan, diambil dari alamat yang sedang dipakai admin. */
    public static function defaultBaseUrl(): string
    {
        $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (string) ($_SERVER['SERVER_PORT'] ?? '') === '443';
        $host  = (string) ($_SERVER['HTTP_HOST'] ?? 'localhost');
        return ($https ? 'https' : 'http') . '://' . $host . base_url();
    }

    /** Memeriksa alamat dasar isian admin. Mengembalikan alamat bersih atau null jika tidak valid. */
    public static function sanitizeBase(string $value): ?string
    {
        $value = rtrim(trim($value), '/');
        if ($value === '' || strlen($value) > 200) {
            return null;
        }
        if (!preg_match('#^https?://[A-Za-z0-9.\-]+(:\d{1,5})?(/[A-Za-z0-9._~\-/]*)?$#', $value)) {
            return null;
        }
        return $value;
    }

    public static function urlFor(string $base, string $token): string
    {
        return rtrim($base, '/') . '/v/' . $token;
    }

    // ------------------------------------------------------------------
    //  Gambar QR
    // ------------------------------------------------------------------

    /** QR sebagai SVG ringkas (siap ditempel langsung di HTML). */
    public static function svg(string $data): string
    {
        $result = self::build($data);
        try {
            $matrix = $result->getMatrix();
            $n = (int) $matrix->getBlockCount();
            $path = '';
            for ($y = 0; $y < $n; $y++) {
                $x = 0;
                while ($x < $n) {
                    if ((int) $matrix->getBlockValue($y, $x) === 1) {
                        $start = $x;
                        while ($x < $n && (int) $matrix->getBlockValue($y, $x) === 1) {
                            $x++;
                        }
                        $len = $x - $start;
                        $path .= 'M' . $start . ' ' . $y . 'h' . $len . 'v1h-' . $len . 'z';
                    } else {
                        $x++;
                    }
                }
            }
            $m  = self::QUIET;
            $vb = $n + 2 * $m;
            return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' . $vb . ' ' . $vb . '" shape-rendering="crispEdges" role="img" aria-label="QR Code pemilih">'
                . '<rect width="' . $vb . '" height="' . $vb . '" fill="#fff"/>'
                . '<path transform="translate(' . $m . ' ' . $m . ')" d="' . $path . '" fill="#000"/></svg>';
        } catch (\Throwable $e) {
            return self::cleanSvg($result->getString());
        }
    }

    private static function build(string $data)
    {
        if (!class_exists(Builder::class)) {
            throw new \RuntimeException('Library QR Code belum terpasang. Jalankan: composer install');
        }
        $ctor = (new \ReflectionClass(Builder::class))->getConstructor();
        if ($ctor !== null && $ctor->isPublic() && $ctor->getNumberOfParameters() > 0) {
            // endroid/qr-code 5.1 ke atas
            $builder = new Builder(
                writer: new SvgWriter(),
                data: $data,
                encoding: new Encoding('UTF-8'),
                errorCorrectionLevel: ErrorCorrectionLevel::Medium,
                size: 300,
                margin: 0,
                roundBlockSizeMode: RoundBlockSizeMode::None,
            );
            return $builder->build();
        }
        // endroid/qr-code 5.0
        return Builder::create()
            ->writer(new SvgWriter())
            ->data($data)
            ->encoding(new Encoding('UTF-8'))
            ->errorCorrectionLevel(ErrorCorrectionLevel::Medium)
            ->size(300)
            ->margin(0)
            ->roundBlockSizeMode(RoundBlockSizeMode::None)
            ->build();
    }

    private static function cleanSvg(string $svg): string
    {
        $svg = (string) preg_replace('/^\s*<\?xml[^>]*\?>\s*/', '', $svg);
        if (preg_match('/<svg\b[^>]*>/', $svg, $m) && !str_contains($m[0], 'viewBox')
            && preg_match('/width="(\d+)/', $m[0], $w) && preg_match('/height="(\d+)/', $m[0], $h)) {
            $svg = str_replace($m[0], substr($m[0], 0, -1) . ' viewBox="0 0 ' . $w[1] . ' ' . $h[1] . '">', $svg);
        }
        return $svg;
    }

    // ------------------------------------------------------------------
    //  Penerbitan token
    // ------------------------------------------------------------------

    /**
     * Menerbitkan token baru untuk tiap target (token lama yang masih aktif dicabut) dan langsung
     * membuat gambar QR-nya. Semuanya dalam satu transaksi: jika ada yang gagal, semuanya dibatalkan.
     * Token asli TIDAK dikembalikan dan TIDAK disimpan; hanya hash-nya yang masuk database.
     *
     * @param array<int,array{ev_id:int,name:string,class_name:?string,nis:string}> $targets
     * @return array<int,array<string,mixed>> target + kunci 'qr_html'
     */
    public static function issue(array $targets, string $expiresAt, string $base): array
    {
        $pdo = db();
        $out = [];
        $pdo->beginTransaction();
        try {
            $rev = $pdo->prepare('UPDATE qr_tokens SET revoked_at = NOW() WHERE election_voter_id = :ev AND revoked_at IS NULL');
            $ins = $pdo->prepare('INSERT INTO qr_tokens (election_voter_id, token_hash, expires_at) VALUES (:ev, :h, :x)');
            foreach ($targets as $t) {
                $token = self::newToken();
                $rev->execute(['ev' => (int) $t['ev_id']]);
                $ins->execute(['ev' => (int) $t['ev_id'], 'h' => self::hash($token), 'x' => $expiresAt]);
                $t['qr_html'] = self::svg(self::urlFor($base, $token));
                $out[] = $t;
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
        return $out;
    }

    // ------------------------------------------------------------------
    //  Pemeriksaan token (dipakai halaman /v/{token})
    // ------------------------------------------------------------------

    public static function lookup(string $token): ?array
    {
        $st = db()->prepare(
            'SELECT t.expires_at, t.revoked_at, ev.id AS ev_id,
                    v.full_name, v.class_name, v.is_active AS voter_active,
                    e.id AS election_id, e.election_name, e.is_demo AS is_demo,
                    e.status AS election_status, e.start_at, e.end_at,
                    EXISTS (SELECT 1 FROM voter_participation p WHERE p.election_voter_id = ev.id) AS has_voted
             FROM qr_tokens t
             JOIN election_voters ev ON ev.id = t.election_voter_id
             JOIN voters v ON v.id = ev.voter_id
             JOIN elections e ON e.id = ev.election_id
             WHERE t.token_hash = :h LIMIT 1'
        );
        $st->execute(['h' => self::hash($token)]);
        $row = $st->fetch();
        return $row ?: null;
    }

    /** @return string ok | revoked | expired | inactive | voted | closed | notstarted */
    public static function state(array $r): string
    {
        if ($r['revoked_at'] !== null) {
            return 'revoked';
        }
        if (strtotime((string) $r['expires_at']) < time()) {
            return 'expired';
        }
        if ((int) $r['voter_active'] !== 1) {
            return 'inactive';
        }
        $s = (string) $r['election_status'];
        if (in_array($s, ['closed', 'published'], true)) {
            return 'closed';
        }
        if ($s !== 'active') {
            return 'notstarted';
        }
        if (time() > strtotime((string) $r['end_at'])) {
            return 'closed';
        }
        if ((int) ($r['is_demo'] ?? 0) === 1) {
            return 'demo';
        }
        if ((int) $r['has_voted'] === 1) {
            return 'voted';
        }
        return 'ok';
    }

    // ------------------------------------------------------------------
    //  Pembatas percobaan gagal (per IP)
    // ------------------------------------------------------------------

    public static function isThrottled(string $ip): bool
    {
        $max = max(5, (int) config('security.qr_max_failures_ip', 60));
        $st = db()->prepare(
            "SELECT COUNT(*) FROM login_attempts
             WHERE attempt_type = 'qr' AND success = 0 AND ip_address = :ip AND created_at > (NOW() - INTERVAL 10 MINUTE)"
        );
        $st->execute(['ip' => $ip]);
        return (int) $st->fetchColumn() >= $max;
    }

    public static function recordFailure(string $ip): void
    {
        $st = db()->prepare("INSERT INTO login_attempts (identifier, attempt_type, ip_address, success) VALUES ('qr', 'qr', :ip, 0)");
        $st->execute(['ip' => $ip]);
    }
}