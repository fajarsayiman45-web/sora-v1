ALTER TABLE elections
    ADD COLUMN is_demo TINYINT(1) NOT NULL DEFAULT 0 AFTER status;

ALTER TABLE votes
    ADD COLUMN vote_source ENUM('real','demo') NOT NULL DEFAULT 'real' AFTER cast_hour;
