<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Models;

/**
 * Pilihan di surat suara (ballot_options) beserta anggotanya (candidate_members).
 * Sejak Fase 04B setiap pilihan milik satu kategori (election_categories).
 */
final class Candidate
{
    public static function positionsFor(string $categoryType): array
    {
        return $categoryType === 'pair' ? ['ketua', 'wakil'] : ['calon_tunggal'];
    }

    public static function positionLabel(string $p): string
    {
        return ['ketua' => 'Ketua', 'wakil' => 'Wakil', 'calon_tunggal' => 'Calon'][$p] ?? $p;
    }

    /** Semua pilihan satu pemilihan (semua kategori), lengkap dengan anggota (members, kunci = posisi). */
    public static function options(int $electionId): array
    {
        $st = db()->prepare('SELECT * FROM ballot_options WHERE election_id = :e ORDER BY ballot_number, id');
        $st->execute(['e' => $electionId]);
        $opts = $st->fetchAll();

        $st = db()->prepare(
            'SELECT m.* FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e ORDER BY m.id'
        );
        $st->execute(['e' => $electionId]);
        $byOption = [];
        foreach ($st->fetchAll() as $m) {
            $byOption[(int) $m['ballot_option_id']][(string) $m['position']] = $m;
        }
        foreach ($opts as &$o) {
            $o['members'] = $byOption[(int) $o['id']] ?? [];
        }
        unset($o);
        return $opts;
    }

    public static function findOption(int $electionId, int $optionId): ?array
    {
        foreach (self::options($electionId) as $o) {
            if ((int) $o['id'] === $optionId) {
                return $o;
            }
        }
        return null;
    }

    /** Nomor urut berikutnya DI DALAM satu kategori. */
    public static function nextNumber(int $categoryId): int
    {
        $st = db()->prepare('SELECT COALESCE(MAX(ballot_number), 0) + 1 FROM ballot_options WHERE category_id = :c');
        $st->execute(['c' => $categoryId]);
        return (int) $st->fetchColumn();
    }

    public static function numberTaken(int $categoryId, int $number, ?int $exceptOptionId): bool
    {
        $st = db()->prepare('SELECT id FROM ballot_options WHERE category_id = :c AND ballot_number = :n LIMIT 1');
        $st->execute(['c' => $categoryId, 'n' => $number]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptOptionId;
    }

    /** Nama pilihan dibuat otomatis dari nama anggotanya. */
    public static function optionName(array $members): string
    {
        $names = [];
        foreach (['ketua', 'wakil', 'calon_tunggal'] as $pos) {
            if (!empty($members[$pos]['full_name'])) {
                $names[] = (string) $members[$pos]['full_name'];
            }
        }
        return mb_substr(implode(' & ', $names), 0, 150);
    }

    /** @param array<string,array{full_name:string,class_name:?string,biography:?string,photo:?string}> $members */
    public static function createOption(int $electionId, int $categoryId, int $number, ?string $vision, ?string $mission, array $members): int
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'INSERT INTO ballot_options (election_id, category_id, ballot_number, option_name, vision, mission, is_active)
                 VALUES (:e, :c, :n, :name, :v, :m, 1)'
            );
            $st->execute([
                'e' => $electionId, 'c' => $categoryId, 'n' => $number,
                'name' => self::optionName($members), 'v' => $vision, 'm' => $mission,
            ]);
            $optionId = (int) $pdo->lastInsertId();
            foreach ($members as $pos => $m) {
                self::insertMember($optionId, (string) $pos, $m);
            }
            $pdo->commit();
            return $optionId;
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    public static function updateOption(int $optionId, int $number, ?string $vision, ?string $mission, array $members): void
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare(
                'UPDATE ballot_options SET ballot_number = :n, option_name = :name, vision = :v, mission = :m WHERE id = :id'
            );
            $st->execute(['n' => $number, 'name' => self::optionName($members), 'v' => $vision, 'm' => $mission, 'id' => $optionId]);

            foreach ($members as $pos => $m) {
                $q = $pdo->prepare('SELECT id FROM candidate_members WHERE ballot_option_id = :o AND position = :p LIMIT 1');
                $q->execute(['o' => $optionId, 'p' => $pos]);
                $mid = $q->fetchColumn();
                if ($mid === false) {
                    self::insertMember($optionId, (string) $pos, $m);
                } else {
                    $u = $pdo->prepare(
                        'UPDATE candidate_members SET full_name = :n, class_name = :c, biography = :b, photo = :ph WHERE id = :id'
                    );
                    $u->execute(['n' => $m['full_name'], 'c' => $m['class_name'], 'b' => $m['biography'], 'ph' => $m['photo'], 'id' => (int) $mid]);
                }
            }
            $pdo->commit();
        } catch (\Throwable $e) {
            $pdo->rollBack();
            throw $e;
        }
    }

    /** @return string[] nama berkas foto yang harus dihapus dari disk */
    public static function deleteOption(int $electionId, int $optionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.id = :o AND b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['o' => $optionId, 'e' => $electionId]);
        $photos = array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));

        $del = db()->prepare('DELETE FROM ballot_options WHERE id = :o AND election_id = :e');
        $del->execute(['o' => $optionId, 'e' => $electionId]);
        return $del->rowCount() === 1 ? $photos : [];
    }

    /** @return string[] semua foto calon dalam satu pemilihan */
    public static function photosOfElection(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.election_id = :e AND m.photo IS NOT NULL'
        );
        $st->execute(['e' => $electionId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    /** @return string[] semua foto calon dalam satu kategori */
    public static function photosOfCategory(int $categoryId): array
    {
        $st = db()->prepare(
            'SELECT m.photo FROM candidate_members m JOIN ballot_options b ON b.id = m.ballot_option_id
             WHERE b.category_id = :c AND m.photo IS NOT NULL'
        );
        $st->execute(['c' => $categoryId]);
        return array_map('strval', $st->fetchAll(\PDO::FETCH_COLUMN));
    }

    private static function insertMember(int $optionId, string $pos, array $m): void
    {
        $st = db()->prepare(
            'INSERT INTO candidate_members (ballot_option_id, full_name, position, photo, class_name, biography)
             VALUES (:o, :n, :p, :ph, :c, :b)'
        );
        $st->execute(['o' => $optionId, 'n' => $m['full_name'], 'p' => $pos, 'ph' => $m['photo'], 'c' => $m['class_name'], 'b' => $m['biography']]);
    }
}