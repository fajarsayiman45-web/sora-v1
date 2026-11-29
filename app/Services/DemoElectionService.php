<?php
declare(strict_types=1);

namespace App\Services;

/** Menghasilkan suara DEMO di pemilihan terpisah dari pemungutan suara sebenarnya. */
final class DemoElectionService
{
    public static function hasGenerated(int $electionId): bool
    {
        $st = db()->prepare("SELECT 1 FROM votes WHERE election_id = :e AND vote_source = 'demo' LIMIT 1");
        $st->execute(['e' => $electionId]);
        return (bool) $st->fetchColumn();
    }

    /** @return array{voters:int,voted:int,unvoted:int,categories:int} */
    public static function randomize(int $electionId): array
    {
        $pdo = db();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare('SELECT status, is_demo FROM elections WHERE id = :e FOR UPDATE');
            $st->execute(['e' => $electionId]);
            $election = $st->fetch();
            if (!$election || (string) $election['status'] !== 'active' || (int) $election['is_demo'] !== 1) {
                throw new DemoElectionException('Pemilihan bukan DEMO aktif.');
            }

            $st = $pdo->prepare("SELECT COUNT(*) FROM votes WHERE election_id = :e AND vote_source = 'real'");
            $st->execute(['e' => $electionId]);
            if ((int) $st->fetchColumn() !== 0) {
                throw new DemoElectionException('Pemilihan DEMO tidak boleh berisi suara nyata.');
            }

            $st = $pdo->prepare(
                "SELECT COUNT(*) FROM voter_participation p
                 JOIN election_voters ev ON ev.id = p.election_voter_id
                 WHERE ev.election_id = :e AND p.status <> 'demo'"
            );
            $st->execute(['e' => $electionId]);
            if ((int) $st->fetchColumn() !== 0) {
                throw new DemoElectionException('Data partisipasi pemilih tidak sesuai untuk pemilihan DEMO.');
            }

            $st = $pdo->prepare(
                'SELECT ev.id FROM election_voters ev
                 JOIN voters v ON v.id = ev.voter_id
                 WHERE ev.election_id = :e AND v.is_active = 1
                 ORDER BY ev.id FOR UPDATE'
            );
            $st->execute(['e' => $electionId]);
            $voterIds = array_map('intval', $st->fetchAll(\PDO::FETCH_COLUMN));
            if (!$voterIds) {
                throw new DemoElectionException('Pemilihan DEMO tidak memiliki pemilih aktif.');
            }

            $st = $pdo->prepare(
                'SELECT c.id AS category_id, b.id AS option_id
                 FROM election_categories c
                 JOIN ballot_options b ON b.category_id = c.id AND b.is_active = 1
                 WHERE c.election_id = :e
                 ORDER BY c.sort_order, c.id, b.ballot_number, b.id'
            );
            $st->execute(['e' => $electionId]);
            $optionsByCategory = [];
            foreach ($st->fetchAll() as $row) {
                $optionsByCategory[(int) $row['category_id']][] = (int) $row['option_id'];
            }
            if (!$optionsByCategory) {
                throw new DemoElectionException('Pemilihan DEMO belum memiliki calon aktif.');
            }

            $st = $pdo->prepare('SELECT COUNT(*) FROM election_categories WHERE election_id = :e');
            $st->execute(['e' => $electionId]);
            if (count($optionsByCategory) !== (int) $st->fetchColumn()) {
                throw new DemoElectionException('Setiap kategori harus memiliki calon aktif sebelum suara diacak.');
            }

            $totalVoters = count($voterIds);
            $unvotedCount = intdiv($totalVoters, 10) + ($totalVoters % 10 > 0 ? 1 : 0);
            $unvotedCount = min($unvotedCount, $totalVoters - 1);
            for ($i = $totalVoters - 1; $i > 0; $i--) {
                $j = random_int(0, $i);
                [$voterIds[$i], $voterIds[$j]] = [$voterIds[$j], $voterIds[$i]];
            }
            $votedVoterIds = array_slice($voterIds, 0, $totalVoters - $unvotedCount);

            $pdo->prepare(
                "DELETE FROM votes WHERE election_id = :e AND vote_source = 'demo'"
            )->execute(['e' => $electionId]);
            $pdo->prepare(
                "DELETE p FROM voter_participation p
                 JOIN election_voters ev ON ev.id = p.election_voter_id
                 WHERE ev.election_id = :e AND p.status = 'demo'"
            )->execute(['e' => $electionId]);

            $participation = $pdo->prepare(
                "INSERT INTO voter_participation (election_voter_id, used_at, status)
                 VALUES (:ev, NOW(), 'demo')"
            );
            foreach ($votedVoterIds as $voterId) {
                $participation->execute(['ev' => $voterId]);
            }

            $insert = $pdo->prepare(
                "INSERT INTO votes (id, election_id, ballot_option_id, cast_hour, vote_source)
                 VALUES (:id, :e, :o, :h, 'demo')"
            );
            $hour = date('Y-m-d H:00:00');
            foreach ($optionsByCategory as $optionIds) {
                foreach ($votedVoterIds as $_) {
                    $insert->execute([
                        'id' => bin2hex(random_bytes(16)),
                        'e' => $electionId,
                        'o' => $optionIds[random_int(0, count($optionIds) - 1)],
                        'h' => $hour,
                    ]);
                }
            }

            $pdo->commit();
            return [
                'voters' => $totalVoters,
                'voted' => count($votedVoterIds),
                'unvoted' => $unvotedCount,
                'categories' => count($optionsByCategory),
            ];
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
    }

}

final class DemoElectionException extends \RuntimeException
{
}
