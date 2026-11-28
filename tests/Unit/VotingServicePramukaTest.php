<?php
declare(strict_types=1);

require_once __DIR__ . '/../../app/Services/VotingService.php';

use App\Services\VotingService;

$cases = [
    ['Pratama Putra', true],
    ['Pemilihan Pratama Putri', true],
    ['Ketua OSIS', false],
    ['Pramuka', false],
];
foreach ($cases as [$name, $expected]) {
    if (VotingService::isPramukaCategory($name) !== $expected) {
        fwrite(STDERR, "FAIL: category detection for {$name}\n");
        exit(1);
    }
}
echo "PASS: Pramuka category detection\n";
