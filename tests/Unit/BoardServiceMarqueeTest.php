<?php
declare(strict_types=1);

require_once __DIR__ . '/../../app/Services/BoardService.php';

use App\Services\BoardService;

function check(bool $ok, string $message): void
{
    if (!$ok) {
        fwrite(STDERR, "FAIL: {$message}\n");
        exit(1);
    }
}

$election = ['election_name' => 'Pemilihan Pratama', 'start_at' => '2026-11-26 08:00:00'];
$categories = [[
    'category_name' => 'Pratama Putra',
    'options' => [[
        'ballot_number' => 3,
        'option_name' => 'Pasangan A',
        'members' => [
            'ketua' => ['full_name' => 'Calon Satu', 'photo' => 'calon-satu.jpg'],
            'wakil' => ['full_name' => 'Calon Dua', 'photo' => 'calon-dua.jpg'],
        ],
    ]],
]];
$slides = BoardService::marqueeSlides($election, $categories, 'SMP Contoh');
check(count($slides) === 2, 'one election slide and one real candidate slide');
check($slides[0]['kind'] === 'election' && $slides[0]['school'] === 'SMP Contoh', 'election slide uses school identity');
check($slides[1]['kind'] === 'candidate' && $slides[1]['category'] === 'Pratama Putra', 'candidate slide keeps its category');
check($slides[1]['names'] === ['Calon Satu', 'Calon Dua'], 'candidate names come from current data');
check($slides[1]['photos'] === ['calon-satu.jpg', 'calon-dua.jpg'], 'candidate photos come from current data');
$empty = BoardService::marqueeSlides($election, [], 'SMP Contoh');
check(count($empty) === 2 && $empty[1]['kind'] === 'placeholder', 'empty candidate data produces a neutral placeholder');
check(stripos(implode(' ', $empty[1]['names']), 'fiktif') === false, 'placeholder does not invent a candidate identity');

echo "PASS: board marquee slide data\n";
