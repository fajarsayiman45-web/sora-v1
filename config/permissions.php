<?php
// Hak akses per peran. Admin TIDAK otomatis boleh membuka hasil.
return [
    'super_admin' => ['system.manage', 'admin.manage', 'backup.manage', 'election.*', 'audit.view'],
    'admin' => ['election.manage', 'candidate.manage', 'voter.manage', 'qr.manage', 'design.manage', 'monitoring.view', 'report.export'],
    'kepala_sekolah' => ['result.authorize', 'result.view'],
    'pemilih' => ['vote.cast'],
];