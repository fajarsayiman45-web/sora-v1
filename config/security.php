<?php
return [
    'session_name'        => 'NESTA_SESSION',
    'session_lifetime'    => 120,          // menit
    'session_secure'      => filter_var(env('SESSION_SECURE', 'false'), FILTER_VALIDATE_BOOLEAN),
    'token_bytes'         => 32,           // panjang token QR (byte acak)
    'token_pepper'        => env('TOKEN_PEPPER', ''),
    'qr_default_ttl_hours'=> 24,
    'password_min_length' => 10,
    'pin_max_attempts'    => 5,            // batas salah PIN Kepala Sekolah
    'lockout_minutes'     => 15,
];