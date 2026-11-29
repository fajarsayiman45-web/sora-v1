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
