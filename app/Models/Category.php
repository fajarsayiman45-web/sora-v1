<?php
// NESTA-FASE04B
declare(strict_types=1);

namespace App\Models;

/** Kategori dalam satu pemilihan (contoh: Pratama, Pratami). Tiap kategori punya jenis calon sendiri. */
final class Category
{
    public const TYPE_LABELS = [
        'individual' => 'Perorangan',
        'pair'       => 'Pasangan (Ketua dan Wakil)',
    ];

    public static function typeLabel(string $t): string
    {
        return self::TYPE_LABELS[$t] ?? $t;
    }

    public static function forElection(int $electionId): array
    {
        $st = db()->prepare(
            'SELECT c.*, (SELECT COUNT(*) FROM ballot_options b WHERE b.category_id = c.id) AS option_count
             FROM election_categories c WHERE c.election_id = :e ORDER BY c.sort_order, c.id'
        );
        $st->execute(['e' => $electionId]);
        return $st->fetchAll();
    }

    public static function find(int $electionId, int $id): ?array
    {
        foreach (self::forElection($electionId) as $c) {
            if ((int) $c['id'] === $id) {
                return $c;
            }
        }
        return null;
    }

    public static function nameTaken(int $electionId, string $name, ?int $exceptId): bool
    {
        $st = db()->prepare('SELECT id FROM election_categories WHERE election_id = :e AND category_name = :n LIMIT 1');
        $st->execute(['e' => $electionId, 'n' => $name]);
        $id = $st->fetchColumn();
        return $id !== false && (int) $id !== (int) $exceptId;
    }

    public static function create(int $electionId, string $name, string $type): int
    {
        $st = db()->prepare('SELECT COALESCE(MAX(sort_order), 0) + 1 FROM election_categories WHERE election_id = :e');
        $st->execute(['e' => $electionId]);
        $order = (int) $st->fetchColumn();

        $st = db()->prepare(
            'INSERT INTO election_categories (election_id, category_name, category_type, sort_order) VALUES (:e, :n, :t, :o)'
        );
        $st->execute(['e' => $electionId, 'n' => $name, 't' => $type, 'o' => $order]);
        return (int) db()->lastInsertId();
    }

    public static function update(int $id, string $name, string $type): void
    {
        $st = db()->prepare('UPDATE election_categories SET category_name = :n, category_type = :t WHERE id = :id');
        $st->execute(['n' => $name, 't' => $type, 'id' => $id]);
    }

    /** @return string[] nama berkas foto yang harus dihapus dari disk */
    public static function delete(int $electionId, int $id): array
    {
        $photos = Candidate::photosOfCategory($id);
        $st = db()->prepare('DELETE FROM election_categories WHERE id = :id AND election_id = :e');
        $st->execute(['id' => $id, 'e' => $electionId]);
        return $st->rowCount() === 1 ? $photos : [];
    }
}