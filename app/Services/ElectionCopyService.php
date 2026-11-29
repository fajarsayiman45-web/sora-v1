<?php
declare(strict_types=1);

namespace App\Services;

use App\Models\Election;

final class ElectionCopyService
{
    private const COPYABLE_STATUSES = ['draft', 'active', 'closed', 'published'];

    public static function copy(int $electionId, int $userId): int
    {
        $pdo = db();
        $newPhotos = [];
        $pdo->beginTransaction();

        try {
            $st = $pdo->prepare('SELECT * FROM elections WHERE id = :id LIMIT 1 FOR UPDATE');
            $st->execute(['id' => $electionId]);
            $source = $st->fetch();
            if (!$source) {
                throw new \RuntimeException('Pemilihan sumber tidak ditemukan.');
            }
            if (!in_array((string) $source['status'], self::COPYABLE_STATUSES, true)) {
                throw new \RuntimeException('Salin hanya tersedia untuk pemilihan Draf, Berlangsung, atau Selesai.');
            }

            $code = self::uniqueCode($pdo);
            $name = mb_substr((string) $source['election_name'], 0, 140) . ' (Salinan)';
            $st = $pdo->prepare(
                "INSERT INTO elections (election_code, election_name, election_type, description, start_at, end_at, status, is_demo, created_by)
                 VALUES (:code, :name, :type, :description, :start, :end, 'draft', 0, :user)"
            );
            $st->execute([
                'code' => $code,
                'name' => $name,
                'type' => $source['election_type'],
                'description' => $source['description'],
                'start' => $source['start_at'],
                'end' => $source['end_at'],
                'user' => $userId,
            ]);
            $newId = (int) $pdo->lastInsertId();

            Election::saveSettings($newId, Election::settings($electionId));

            $st = $pdo->prepare(
                'SELECT id, category_name, category_type, sort_order
                 FROM election_categories WHERE election_id = :e ORDER BY sort_order, id'
            );
            $st->execute(['e' => $electionId]);
            $categoryIds = [];
            $insertCategory = $pdo->prepare(
                'INSERT INTO election_categories (election_id, category_name, category_type, sort_order)
                 VALUES (:e, :name, :type, :sort)'
            );
            foreach ($st->fetchAll() as $category) {
                $insertCategory->execute([
                    'e' => $newId,
                    'name' => $category['category_name'],
                    'type' => $category['category_type'],
                    'sort' => $category['sort_order'],
                ]);
                $categoryIds[(int) $category['id']] = (int) $pdo->lastInsertId();
            }

            $st = $pdo->prepare(
                'SELECT id, category_id, ballot_number, option_name, vision, mission, is_active
                 FROM ballot_options WHERE election_id = :e ORDER BY category_id, ballot_number, id'
            );
            $st->execute(['e' => $electionId]);
            $optionIds = [];
            $insertOption = $pdo->prepare(
                'INSERT INTO ballot_options (election_id, category_id, ballot_number, option_name, vision, mission, is_active)
                 VALUES (:e, :category, :number, :name, :vision, :mission, :active)'
            );
            foreach ($st->fetchAll() as $option) {
                $sourceCategoryId = (int) $option['category_id'];
                if (!isset($categoryIds[$sourceCategoryId])) {
                    throw new \RuntimeException('Kategori calon tidak ditemukan saat menyalin pemilihan.');
                }
                $insertOption->execute([
                    'e' => $newId,
                    'category' => $categoryIds[$sourceCategoryId],
                    'number' => $option['ballot_number'],
                    'name' => $option['option_name'],
                    'vision' => $option['vision'],
                    'mission' => $option['mission'],
                    'active' => $option['is_active'],
                ]);
                $optionIds[(int) $option['id']] = (int) $pdo->lastInsertId();
            }

            $st = $pdo->prepare(
                'SELECT m.ballot_option_id, m.full_name, m.position, m.photo, m.class_name, m.biography
                 FROM candidate_members m
                 JOIN ballot_options b ON b.id = m.ballot_option_id
                 WHERE b.election_id = :e ORDER BY m.id'
            );
            $st->execute(['e' => $electionId]);
            $insertMember = $pdo->prepare(
                'INSERT INTO candidate_members (ballot_option_id, full_name, position, photo, class_name, biography)
                 VALUES (:option, :name, :position, :photo, :class, :biography)'
            );
            foreach ($st->fetchAll() as $member) {
                $sourceOptionId = (int) $member['ballot_option_id'];
                if (!isset($optionIds[$sourceOptionId])) {
                    throw new \RuntimeException('Data calon tidak lengkap saat menyalin pemilihan.');
                }
                $photo = UploadService::duplicatePhoto($member['photo'] !== null ? (string) $member['photo'] : null);
                if ($photo !== null) {
                    $newPhotos[] = $photo;
                }
                $insertMember->execute([
                    'option' => $optionIds[$sourceOptionId],
                    'name' => $member['full_name'],
                    'position' => $member['position'],
                    'photo' => $photo,
                    'class' => $member['class_name'],
                    'biography' => $member['biography'],
                ]);
            }

            $st = $pdo->prepare(
                'INSERT INTO election_voters (election_id, voter_id)
                 SELECT :new_election, voter_id FROM election_voters WHERE election_id = :source_election'
            );
            $st->execute(['new_election' => $newId, 'source_election' => $electionId]);

            $pdo->commit();
            return $newId;
        } catch (\Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            foreach ($newPhotos as $photo) {
                UploadService::delete($photo);
            }
            throw $ex;
        }
    }

    private static function uniqueCode(\PDO $pdo): string
    {
        $st = $pdo->prepare('SELECT 1 FROM elections WHERE election_code = :code LIMIT 1');
        for ($attempt = 0; $attempt < 5; $attempt++) {
            $code = 'PEM-' . strtoupper(bin2hex(random_bytes(3)));
            $st->execute(['code' => $code]);
            if (!$st->fetchColumn()) {
                return $code;
            }
        }
        throw new \RuntimeException('Kode pemilihan baru gagal dibuat.');
    }
}
