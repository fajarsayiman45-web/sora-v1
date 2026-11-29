<?php
declare(strict_types=1);

require_once __DIR__ . '/../../bootstrap/app.php';
require_once __DIR__ . '/../../bootstrap/database.php';

use App\Models\Election;
use App\Services\DemoElectionService;
use App\Services\ElectionService;
use App\Services\ElectionAdminService;
use App\Services\MonitorService;
use App\Services\ResetService;
use App\Services\ResultService;
use App\Services\VotingService;

function assertDemo(bool $condition, string $message): void
{
    if (!$condition) {
        throw new RuntimeException($message);
    }
}

$pdo = db();
$electionId = 0;
$voterIds = [];
$electionVoterIds = [];

try {
    assertDemo(
        Election::isPramukaDemo(['election_code' => Election::PRAMUKA_DEMO_ELECTION_CODE, 'is_demo' => 1])
            && Election::isPramukaDemo(['election_code' => Election::PRAMUKA_DEMO_ELECTION_CODE, 'is_demo' => 0]),
        'The dedicated Pramuka election must be recognized regardless of its current mode.'
    );
    assertDemo(
        !Election::isPramukaDemo(['election_code' => 'OTHER-DEMO', 'is_demo' => 1]),
        'The special reset must not match other elections.'
    );
    $protectedElection = [
        'id' => 14,
        'election_code' => Election::PRAMUKA_DEMO_ELECTION_CODE,
        'is_demo' => 1,
        'status' => 'active',
    ];
    assertDemo(!ResetService::canReset($protectedElection), 'The protected Pramuka demo must not be reset from the generic reset menu.');
    assertDemo(!ResetService::reset($protectedElection)['ok'], 'Direct generic reset attempts must reject the protected election.');
    assertDemo(ElectionAdminService::delete($protectedElection) !== null, 'The protected Pramuka demo must reject permanent deletion.');

    $specialExists = $pdo->prepare('SELECT 1 FROM elections WHERE election_code = :code LIMIT 1');
    $specialExists->execute(['code' => Election::PRAMUKA_DEMO_ELECTION_CODE]);
    if ($specialExists->fetchColumn()) {
        $manageCodes = array_column(ElectionAdminService::all(), 'election_code');
        $resetCodes = array_column(ResetService::overview(), 'election_code');
        assertDemo(!in_array(Election::PRAMUKA_DEMO_ELECTION_CODE, $manageCodes, true), 'The protected election must be hidden from manage.');
        assertDemo(!in_array(Election::PRAMUKA_DEMO_ELECTION_CODE, $resetCodes, true), 'The protected election must be hidden from reset.');
    }

    $creatorId = (int) $pdo->query('SELECT id FROM users ORDER BY id LIMIT 1')->fetchColumn();
    assertDemo($creatorId > 0, 'A user is required for the demo-election fixture.');

    $code = 'TST-' . strtoupper(bin2hex(random_bytes(5)));
    $st = $pdo->prepare(
        "INSERT INTO elections (election_code, election_name, election_type, start_at, end_at, status, is_demo, created_by)
         VALUES (:code, 'Demo flow test', 'individual', NOW(), DATE_ADD(NOW(), INTERVAL 1 HOUR), 'draft', 0, :creator)"
    );
    $st->execute(['code' => $code, 'creator' => $creatorId]);
    $electionId = (int) $pdo->lastInsertId();

    $st = $pdo->prepare(
        "INSERT INTO election_categories (election_id, category_name, category_type, sort_order)
         VALUES (:election, 'Test category', 'individual', 1)"
    );
    $st->execute(['election' => $electionId]);
    $categoryId = (int) $pdo->lastInsertId();

    $optionIds = [];
    $st = $pdo->prepare(
        'INSERT INTO ballot_options (election_id, category_id, ballot_number, option_name, is_active)
         VALUES (:election, :category, :number, :name, 1)'
    );
    foreach (['Test option A', 'Test option B'] as $index => $name) {
        $st->execute([
            'election' => $electionId,
            'category' => $categoryId,
            'number' => $index + 1,
            'name' => $name,
        ]);
        $optionIds[] = (int) $pdo->lastInsertId();
    }
    $st = $pdo->prepare(
        "INSERT INTO candidate_members (ballot_option_id, full_name, position)
         VALUES (:option, :name, 'calon_tunggal')"
    );
    foreach ($optionIds as $index => $optionId) {
        $st->execute(['option' => $optionId, 'name' => 'Demo candidate ' . $index]);
    }

    $createVoter = $pdo->prepare(
        'INSERT INTO voters (student_number, full_name, class_name, is_active)
         VALUES (NULL, :name, NULL, 1)'
    );
    $createRegistration = $pdo->prepare('INSERT INTO election_voters (election_id, voter_id) VALUES (:election, :voter)');
    for ($i = 1; $i <= 10; $i++) {
        $createVoter->execute(['name' => 'Demo flow voter ' . $code . ' ' . $i]);
        $voterId = (int) $pdo->lastInsertId();
        $voterIds[] = $voterId;
        $createRegistration->execute(['election' => $electionId, 'voter' => $voterId]);
        $electionVoterIds[] = (int) $pdo->lastInsertId();
    }

    $tokenHash = hash('sha256', random_bytes(32));
    $st = $pdo->prepare(
        'INSERT INTO qr_tokens (election_voter_id, token_hash, expires_at)
         VALUES (:election_voter, :hash, DATE_ADD(NOW(), INTERVAL 1 HOUR))'
    );
    foreach ($electionVoterIds as $index => $electionVoterId) {
        $st->execute([
            'election_voter' => $electionVoterId,
            'hash' => $index === 0 ? $tokenHash : hash('sha256', random_bytes(32)),
        ]);
    }

    $error = ElectionService::transition(Election::find($electionId) ?? [], 'scheduled', 'demo');
    assertDemo($error === null, 'A complete draft must schedule as a demo election.');
    $election = Election::find($electionId) ?? [];
    assertDemo((int) $election['is_demo'] === 1 && $election['status'] === 'scheduled', 'Scheduling must persist the demo choice.');
    $error = ElectionService::transition($election, 'active');
    assertDemo($error === null, 'A scheduled demo election must start through the normal status flow.');

    assertDemo(
        VotingService::cast($electionVoterIds[0], $tokenHash, [$categoryId => $optionIds[0]]) === 'demo',
        'Demo elections must reject real QR votes.'
    );
    $error = ElectionService::transition(Election::find($electionId) ?? [], 'closed');
    assertDemo($error !== null, 'An unrandomized demo election must not be closed for result opening.');

    $firstRun = DemoElectionService::randomize($electionId);
    assertDemo(
        $firstRun === ['voters' => 10, 'voted' => 9, 'unvoted' => 1, 'categories' => 1],
        'The first run must leave 10% of active voters without demo participation.'
    );
    assertDemo(Election::displayName(Election::find($electionId) ?? []) === 'DEMO - Demo flow test', 'Demo election names must be labeled.');

    $tally = ResultService::tally($electionId);
    assertDemo($tally['categories'][0]['total'] === 9, 'Tally must include one synthetic vote per participating voter.');
    assertDemo($tally['active'] === 10 && $tally['voted'] === 9 && $tally['pct'] === 90.0, 'Synthetic participation must leave 10% of voters unvoted.');
    assertDemo(MonitorService::overview($electionId)['consistent'], 'Synthetic results must pass the regular consistency check.');

    DemoElectionService::randomize($electionId);
    $st = $pdo->prepare("SELECT COUNT(*) FROM votes WHERE election_id = :e AND vote_source = 'demo'");
    $st->execute(['e' => $electionId]);
    assertDemo((int) $st->fetchColumn() === 9, 'Re-randomizing must replace, not add to, the prior simulation.');
    $st = $pdo->prepare("SELECT COUNT(*) FROM voter_participation p JOIN election_voters ev ON ev.id = p.election_voter_id WHERE ev.election_id = :e AND p.status = 'demo'");
    $st->execute(['e' => $electionId]);
    assertDemo((int) $st->fetchColumn() === 9, 'Re-randomizing must leave one active voter unparticipated.');
    $st = $pdo->prepare("SELECT COUNT(*) FROM votes WHERE election_id = :e AND vote_source = 'real'");
    $st->execute(['e' => $electionId]);
    assertDemo((int) $st->fetchColumn() === 0, 'Synthetic votes must stay separate from real votes.');
    assertDemo(ElectionService::transition(Election::find($electionId) ?? [], 'closed') === null, 'A completed demo must close normally.');

    echo "PASS: demo election voting, tally, monitoring, and rerandomization\n";
} finally {
    if ($electionId > 0) {
        $pdo->prepare('DELETE FROM votes WHERE election_id = :e')->execute(['e' => $electionId]);
        $pdo->prepare(
            'DELETE FROM voter_participation WHERE election_voter_id IN
             (SELECT id FROM election_voters WHERE election_id = :e)'
        )->execute(['e' => $electionId]);
        $pdo->prepare(
            'DELETE FROM qr_tokens WHERE election_voter_id IN
             (SELECT id FROM election_voters WHERE election_id = :e)'
        )->execute(['e' => $electionId]);
        $pdo->prepare('DELETE FROM election_voters WHERE election_id = :e')->execute(['e' => $electionId]);
        $pdo->prepare('DELETE FROM result_openings WHERE election_id = :e')->execute(['e' => $electionId]);
        $pdo->prepare("DELETE FROM audit_logs WHERE entity_type = 'election' AND entity_id = :e")->execute(['e' => (string) $electionId]);
        $pdo->prepare('DELETE FROM elections WHERE id = :e')->execute(['e' => $electionId]);
    }
    if ($voterIds) {
        $deleteVoter = $pdo->prepare('DELETE FROM voters WHERE id = :id');
        foreach ($voterIds as $voterId) {
            $deleteVoter->execute(['id' => $voterId]);
        }
    }
}
