<?php // NESTA-FASE13 ?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Dashboard Pemilihan') ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/board.css')) ?>?v=40" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
<link href="<?= e(url('/assets/css/plaque.css')) ?>?v=34" rel="stylesheet">
<link href="<?= e(url('/assets/css/vm-list.css')) ?>?v=37" rel="stylesheet">
<link href="<?= e(url('/assets/css/board-marquee.css')) ?>?v=38" rel="stylesheet">
</head>
<body class="board-body">
<?= $content ?>
<script src="<?= e(url('/assets/js/board.js')) ?>?v=38"></script>
<script src="<?= e(url('/assets/js/board-marquee.js')) ?>?v=37"></script>
</body>
</html>