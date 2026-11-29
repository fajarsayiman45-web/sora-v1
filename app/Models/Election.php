<?php
// NESTA-FASE04
declare(strict_types=1);

namespace App\Models;

final class Election
{
    public const PRAMUKA_DEMO_ELECTION_CODE = 'PEM-EA9BE6';

    public const STATUS_LABELS = [
        'draft'     => 'Draf',
        'scheduled' => 'Terjadwal',
        'active'    => 'Berlangsung',
        'closed'    => 'Ditutup',
        'published' => 'Hasil dibuka',
    ];

    public const TYPE_LABELS = [
        'individual' => 'Perorangan',
        'pair'       => 'Pasangan (Ketua dan Wakil)',
    ];

    public const SETTING_DEFAULTS = [
        'result_public'     => 1,
        'countdown_seconds' => 10,
        'enable_scan_sound' => 1,
        'enable_music'      => 1,
        'enable_effects'    => 1,
        'show_winner_anim'  => 1,
        'fullscreen_mode'   => 1,
    ];

    public static function statusLabel(string $s): string
    {
        return self::STATUS_LABELS[$s] ?? $s;
    }

    public static function typeLabel(string $t): string
    {
        return self::TYPE_LABELS[$t] ?? $t;
    }

    public static function displayName(array $e): string
    {
        $name = (string) ($e['election_name'] ?? '');
        return (int) ($e['is_demo'] ?? 0) === 1 ? 'DEMO - ' . $name : $name;
    }

    public static function statusBadge(string $s): string
    {
        return [
            'draft'     => 'text-bg-secondary',
            'scheduled' => 'text-bg-info',
            'active'    => 'text-bg-success',
            'closed'    => 'text-bg-warning',
            'published' => 'text-bg-primary',
        ][$s] ?? 'text-bg-secondary';
    }

    public static function all(bool $pramukaDemoLast = false): array
    {
        $demoOrder = $pramukaDemoLast
            ? "CASE WHEN e.election_code = '" . self::PRAMUKA_DEMO_ELECTION_CODE . "' THEN 1 ELSE 0 END, "
            : '';
        $sql = 'SELECT e.*,
                  (SELECT COUNT(*) FROM ballot_options b WHERE b.election_id = e.id AND b.is_active = 1) AS option_count,
                  (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count
                FROM elections e ORDER BY ' . $demoOrder . 'e.created_at DESC, e.id DESC';
        return db()->query($sql)->fetchAll();
    }

    public static function isPramukaDemo(array $election): bool
    {
        return (string) ($election['election_code'] ?? '') === self::PRAMUKA_DEMO_ELECTION_CODE;
    }

    public static function firstActiveId(): ?int
    {
        $st = db()->query("SELECT id FROM elections WHERE status = 'active' ORDER BY created_at DESC, id DESC LIMIT 1");
        $id = $st->fetchColumn();
        return $id === false ? null : (int) $id;
    }

    public static function find(int $id): ?array
    {
        $st = db()->prepare(
            'SELECT e.*,
               (SELECT COUNT(*) FROM ballot_options b WHERE b.election_id = e.id) AS option_count,
               (SELECT COUNT(*) FROM election_voters ev WHERE ev.election_id = e.id) AS voter_count
             FROM elections e WHERE e.id = :id LIMIT 1'
        );
        $st->execute(['id' => $id]);
        $row = $st->fetch();
        return $row ?: null;
    }

    public static function settings(int $id): array
    {
        $st = db()->prepare('SELECT * FROM election_settings WHERE election_id = :id LIMIT 1');
        $st->execute(['id' => $id]);
        $row = $st->fetch() ?: [];
        $out = [];
        foreach (self::SETTING_DEFAULTS as $k => $d) {
            $out[$k] = isset($row[$k]) ? (int) $row[$k] : $d;
        }
        return $out;
    }

    /** Membaca teks dari kolom tanggal-waktu form (2026-11-30T07:00). Null jika tidak valid. */
    public static function parseInput(string $s): ?\DateTimeImmutable
    {
        $dt = \DateTimeImmutable::createFromFormat('Y-m-d\TH:i', $s, new \DateTimeZone('Asia/Jakarta'));
        if ($dt === false || $dt->format('Y-m-d\TH:i') !== $s) {
            return null;
        }
        return $dt;
    }

    /** true = bagian itu dikunci pada status sekarang. */
    public static function locks(array $row): array
    {
        $s        = (string) $row['status'];
        $early    = in_array($s, ['draft', 'scheduled'], true);
        $notEnded = in_array($s, ['draft', 'scheduled', 'active'], true);
        return [
            'name'        => !$early,
            'description' => !$notEnded,
            'type'        => !($s === 'draft' && (int) $row['option_count'] === 0),
            'start'       => !$early,
            'end'         => !$notEnded,
            'settings'    => $s === 'published',
        ];
    }

    /**
     * @param array{name:string,type:string,description:?string,start:string,end:string} $d
     */
    public static function create(array $d, array $settings, int $userId): int
    {
        $pdo  = db();
        $code = '';
        for ($i = 0; $i < 5; $i++) {
            $code = 'PEM-' . strtoupper(bin2hex(random_bytes(3)));
            $st = $pdo->prepare('SELECT 1 FROM elections WHERE election_code = :c LIMIT 1');
            $st->execute(['c' => $code]);
            if (!$st->fetchColumn()) {
                break;
            }
        }

        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                "INSERT INTO elections (election_code, election_name, election_type, description, start_at, end_at, status, created_by)
                 VALUES (:c, :n, :t, :d, :s, :e, 'draft', :u)"
            );
            $st->execute([
                'c' => $code, 'n' => $d['name'], 't' => $d['type'], 'd' => $d['description'],
                's' => $d['start'], 'e' => $d['end'], 'u' => $userId,
            ]);
            $id = (int) $pdo->lastInsertId();
            self::saveSettings($id, $settings);
            $pdo->commit();
            return $id;
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function update(int $id, array $d, array $settings): void
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                "UPDATE elections SET election_name = :n, election_type = :t, description = :d, start_at = :s, end_at = :e
                 WHERE id = :id AND status <> 'published'"
            );
            $st->execute(['n' => $d['name'], 't' => $d['type'], 'd' => $d['description'], 's' => $d['start'], 'e' => $d['end'], 'id' => $id]);
            self::saveSettings($id, $settings);
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function saveSettings(int $id, array $s): void
    {
        $pdo = db();
        $pdo->prepare('INSERT IGNORE INTO election_settings (election_id) VALUES (:id)')->execute(['id' => $id]);
        $st = $pdo->prepare(
            'UPDATE election_settings SET result_public = :rp, countdown_seconds = :cd, enable_scan_sound = :ss,
                    enable_music = :mu, enable_effects = :ef, show_winner_anim = :wa, fullscreen_mode = :fs
             WHERE election_id = :id'
        );
        $st->execute([
            'rp' => (int) $s['result_public'], 'cd' => (int) $s['countdown_seconds'], 'ss' => (int) $s['enable_scan_sound'],
            'mu' => (int) $s['enable_music'], 'ef' => (int) $s['enable_effects'], 'wa' => (int) $s['show_winner_anim'],
            'fs' => (int) $s['fullscreen_mode'], 'id' => $id,
        ]);
    }

    /** Hanya pemilihan berstatus draft yang boleh dihapus. */
    public static function deleteDraft(int $id): bool
    {
        $st = db()->prepare(
            "DELETE FROM elections
             WHERE id = :id AND status = 'draft' AND election_code <> :protected_code"
        );
        $st->execute(['id' => $id, 'protected_code' => self::PRAMUKA_DEMO_ELECTION_CODE]);
        return $st->rowCount() === 1;
    }

    /**
     * Daftar periksa sebelum pemilihan boleh dijadwalkan / dimulai.
     * @param array $options hasil Candidate::options() (tiap elemen punya 'members')
     * @return array{items: array<int,array{0:string,1:bool,2:string}>, ok: bool}
     */
    public static function readiness(array $e, array $options): array
    {
        $cats  = Category::forElection((int) $e['id']);
        $items = [['Minimal 1 kategori pemilihan', count($cats) >= 1, count($cats) . ' kategori']];

        foreach ($cats as $c) {
            $active = array_values(array_filter(
                $options,
                static fn($o) => (int) $o['category_id'] === (int) $c['id'] && (int) $o['is_active'] === 1
            ));
            $needed   = Candidate::positionsFor((string) $c['category_type']);
            $complete = count($active) > 0;
            foreach ($active as $o) {
                foreach ($needed as $pos) {
                    if (empty($o['members'][$pos]['full_name'])) {
                        $complete = false;
                    }
                }
            }
            $items[] = ['Kategori "' . $c['category_name'] . '": minimal 2 pilihan', count($active) >= 2, count($active) . ' pilihan'];
            $items[] = ['Kategori "' . $c['category_name'] . '": data calon lengkap', $complete, $complete ? 'lengkap' : 'ada yang kurang'];
        }

        $vcount  = \App\Models\Voter::countActiveInElection((int) $e['id']);
        $noQr    = \App\Models\Voter::countWithoutQr((int) $e['id']);
        $items[] = ['Minimal 1 pemilih aktif terdaftar', $vcount >= 1, $vcount . ' pemilih'];
        $items[] = ['Semua pemilih aktif sudah punya QR Code', $vcount >= 1 && $noQr === 0, $noQr . ' belum punya QR'];

        $start   = strtotime((string) $e['start_at']);
        $end     = strtotime((string) $e['end_at']);
        $items[] = ['Waktu selesai setelah waktu mulai', $start !== false && $end !== false && $end > $start, ''];

        $ok = true;
        foreach ($items as $it) {
            $ok = $ok && $it[1];
        }
        return ['items' => $items, 'ok' => $ok];
    }
}