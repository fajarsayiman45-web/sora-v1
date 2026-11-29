-- =====================================================================
-- ꠹оᏒ⩜ - schema.sql (18 tabel)  MySQL 8 / InnoDB / utf8mb4
-- Aman dijalankan berulang kali (CREATE ... IF NOT EXISTS)
-- =====================================================================
CREATE DATABASE IF NOT EXISTS nesta_evoting CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE nesta_evoting;

CREATE TABLE IF NOT EXISTS roles (
    id          TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_code   VARCHAR(30)  NOT NULL,
    role_name   VARCHAR(60)  NOT NULL,
    description VARCHAR(255) NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_roles_code (role_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS users (
    id                   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_id              TINYINT UNSIGNED NOT NULL,
    full_name            VARCHAR(120) NOT NULL,
    username             VARCHAR(50)  NOT NULL,
    email                VARCHAR(120) NULL,
    password_hash        VARCHAR(255) NOT NULL,
    pin_hash             VARCHAR(255) NULL,
    must_change_password TINYINT(1) NOT NULL DEFAULT 0,
    is_active            TINYINT(1) NOT NULL DEFAULT 1,
    last_login_at        DATETIME NULL,
    created_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_username (username),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS elections (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_code VARCHAR(30)  NOT NULL,
    election_name VARCHAR(150) NOT NULL,
    election_type ENUM('individual','pair') NOT NULL DEFAULT 'individual',
    description   TEXT NULL,
    start_at      DATETIME NOT NULL,
    end_at        DATETIME NOT NULL,
    status        ENUM('draft','scheduled','active','closed','published') NOT NULL DEFAULT 'draft',
    is_demo       TINYINT(1) NOT NULL DEFAULT 0,
    created_by    INT UNSIGNED NOT NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_elections_code (election_code),
    KEY idx_elections_status (status),
    CONSTRAINT fk_elections_creator FOREIGN KEY (created_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_designs (
    id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id    INT UNSIGNED NOT NULL,
    logo_path      VARCHAR(255) NULL,
    background_path VARCHAR(255) NULL,
    banner_path    VARCHAR(255) NULL,
    primary_color  CHAR(7) NOT NULL DEFAULT '#0d6efd',
    secondary_color CHAR(7) NOT NULL DEFAULT '#6610f2',
    created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_designs_election (election_id),
    CONSTRAINT fk_designs_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ballot_options (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id   INT UNSIGNED NOT NULL,
    ballot_number SMALLINT UNSIGNED NOT NULL,
    option_name   VARCHAR(150) NOT NULL,
    option_photo  VARCHAR(255) NULL,
    vision        TEXT NULL,
    mission       TEXT NULL,
    is_active     TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_ballot_number (election_id, ballot_number),
    CONSTRAINT fk_ballot_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS candidate_members (
    id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ballot_option_id INT UNSIGNED NOT NULL,
    full_name        VARCHAR(120) NOT NULL,
    position         ENUM('ketua','wakil','calon_tunggal') NOT NULL DEFAULT 'calon_tunggal',
    photo            VARCHAR(255) NULL,
    class_name       VARCHAR(30)  NULL,
    biography        TEXT NULL,
    PRIMARY KEY (id),
    KEY idx_members_option (ballot_option_id),
    CONSTRAINT fk_members_option FOREIGN KEY (ballot_option_id) REFERENCES ballot_options (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS voters (
    id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    student_number VARCHAR(30)  NULL,
    full_name      VARCHAR(120) NOT NULL,
    class_name     VARCHAR(30)  NULL,
    is_active      TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_voters_number (student_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_voters (
    id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id INT UNSIGNED NOT NULL,
    voter_id    INT UNSIGNED NOT NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_election_voter (election_id, voter_id),
    CONSTRAINT fk_ev_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE,
    CONSTRAINT fk_ev_voter    FOREIGN KEY (voter_id)    REFERENCES voters (id)    ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS qr_tokens (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_voter_id INT UNSIGNED NOT NULL,
    token_hash        CHAR(64) NOT NULL,
    expires_at        DATETIME NOT NULL,
    revoked_at        DATETIME NULL,
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_qr_hash (token_hash),
    KEY idx_qr_voter (election_voter_id),
    CONSTRAINT fk_qr_ev FOREIGN KEY (election_voter_id) REFERENCES election_voters (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS voter_participation (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_voter_id INT UNSIGNED NOT NULL,
    used_at           DATETIME NOT NULL,
    status            VARCHAR(20) NOT NULL DEFAULT 'used',
    PRIMARY KEY (id),
    UNIQUE KEY uq_participation_ev (election_voter_id),
    CONSTRAINT fk_part_ev FOREIGN KEY (election_voter_id) REFERENCES election_voters (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- TABEL VOTES: sengaja TIDAK ada kolom identitas pemilih.
-- id        = kode acak 32 karakter (dibuat PHP dengan random_bytes), bukan angka berurutan
-- cast_hour = waktu dibulatkan ke jam, agar tidak bisa dicocokkan dengan voter_participation
CREATE TABLE IF NOT EXISTS votes (
    id               CHAR(32) NOT NULL,
    election_id      INT UNSIGNED NOT NULL,
    ballot_option_id INT UNSIGNED NOT NULL,
    cast_hour        DATETIME NOT NULL,
    vote_source      ENUM('real','demo') NOT NULL DEFAULT 'real',
    PRIMARY KEY (id),
    KEY idx_votes_count (election_id, ballot_option_id),
    CONSTRAINT fk_votes_election FOREIGN KEY (election_id)      REFERENCES elections (id)      ON DELETE RESTRICT,
    CONSTRAINT fk_votes_option   FOREIGN KEY (ballot_option_id) REFERENCES ballot_options (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS demo_vote_runs (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id   INT UNSIGNED NOT NULL,
    created_by    INT UNSIGNED NULL,
    sample_votes  SMALLINT UNSIGNED NOT NULL,
    results_json  JSON NOT NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_demo_runs_election (election_id, id),
    CONSTRAINT fk_demo_runs_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE,
    CONSTRAINT fk_demo_runs_user FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS result_openings (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id   INT UNSIGNED NOT NULL,
    authorized_by INT UNSIGNED NOT NULL,
    opened_at     DATETIME NOT NULL,
    ip_address    VARCHAR(45) NULL,
    status        ENUM('success','failed') NOT NULL DEFAULT 'success',
    note          VARCHAR(255) NULL,
    PRIMARY KEY (id),
    KEY idx_open_election (election_id),
    CONSTRAINT fk_open_election FOREIGN KEY (election_id)   REFERENCES elections (id),
    CONSTRAINT fk_open_user     FOREIGN KEY (authorized_by) REFERENCES users (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS election_settings (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    election_id       INT UNSIGNED NOT NULL,
    result_public     TINYINT(1) NOT NULL DEFAULT 1,
    countdown_seconds SMALLINT UNSIGNED NOT NULL DEFAULT 10,
    enable_scan_sound TINYINT(1) NOT NULL DEFAULT 1,
    enable_music      TINYINT(1) NOT NULL DEFAULT 1,
    enable_effects    TINYINT(1) NOT NULL DEFAULT 1,
    show_winner_anim  TINYINT(1) NOT NULL DEFAULT 1,
    fullscreen_mode   TINYINT(1) NOT NULL DEFAULT 1,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_settings_election (election_id),
    CONSTRAINT fk_settings_election FOREIGN KEY (election_id) REFERENCES elections (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS audit_logs (
    id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id     INT UNSIGNED NULL,
    action      VARCHAR(80)  NOT NULL,
    entity_type VARCHAR(60)  NULL,
    entity_id   VARCHAR(40)  NULL,
    description VARCHAR(255) NULL,
    ip_address  VARCHAR(45)  NULL,
    user_agent  VARCHAR(255) NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_audit_user (user_id),
    KEY idx_audit_action (action),
    CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS system_settings (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    setting_key   VARCHAR(100) NOT NULL,
    setting_value TEXT NULL,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_system_key (setting_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS backup_logs (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    file_name  VARCHAR(200) NOT NULL,
    file_size  BIGINT UNSIGNED NOT NULL DEFAULT 0,
    status     ENUM('success','failed') NOT NULL DEFAULT 'success',
    created_by INT UNSIGNED NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_backup_user FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- TABEL TAMBAHAN (tidak ada di dokumen awal): membatasi percobaan login / PIN / QR
CREATE TABLE IF NOT EXISTS login_attempts (
    id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier   VARCHAR(100) NOT NULL,
    attempt_type ENUM('admin','pin','qr') NOT NULL,
    ip_address   VARCHAR(45) NULL,
    success      TINYINT(1) NOT NULL DEFAULT 0,
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_attempt_lookup (identifier, attempt_type, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;