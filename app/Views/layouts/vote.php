<?php // NESTA-FASE06
$flashError = flash('error');
?>
<!DOCTYPE html>
<html lang="id" data-bs-theme="dark">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex,nofollow">
<title><?= e($title ?? 'Memilih') ?> - <?= e(\App\Services\BrandService::APP_NAME) ?></title>
<link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
<link href="<?= e(url('/assets/css/app.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/elections.css')) ?>" rel="stylesheet">
<link href="<?= e(url('/assets/css/vote.css')) ?>" rel="stylesheet">
<?= \App\Services\BrandService::head() ?>
<link rel="stylesheet" href="<?= e(url('/assets/css/ballot-nx.css')) ?>?v=37">
<link rel="stylesheet" href="<?= e(url('/assets/css/mobile-fix.css')) ?>?v=1">
</head>
<body class="vote-body">
<header class="vote-top"><?= \App\Services\BrandService::navMarks() ?> <?= e(\App\Services\BrandService::APP_NAME) ?><?= \App\Services\BrandService::voteTag() ?></header>
<main class="vote-wrap">
  <?php if ($flashError): ?>
    <div class="alert alert-danger alert-shake" role="alert"><?= e($flashError) ?></div>
  <?php endif; ?>
  <?= $content ?>
</main>
<?= \App\Services\BrandService::footer('page') ?>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
<script src="<?= e(url('/assets/js/vote.js')) ?>?v=21"></script>
<script src="<?= e(url('/assets/js/ballot-nx.js')) ?>?v=38"></script>
</body>
</html>