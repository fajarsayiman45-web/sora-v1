<?php
return [
    'session_name'        => 'NESTA_SESSION',
    'session_lifetime'    => 120,          // menit
    'session_secure'      => filter_var(env('SESSION_SECURE', 'false'), FILTER_VALIDATE_BOOLEAN),
    'token_bytes'         => 16,           // NESTA-FASE39: 16 byte = 32 karakter heks (128-bit), QR lebih renggang. Token lama tetap berlaku.
    'token_pepper'        => env('TOKEN_PEPPER', ''),
    'qr_default_ttl_hours'=> 24,
    'password_min_length' => 10,
    'pin_max_attempts'    => 5,            // batas salah PIN Kepala Sekolah
    'lockout_minutes'     => 15,
];