CREATE TABLE IF NOT EXISTS admin_totp (
  user_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  secret_encrypted VARCHAR(128) NULL,
  pending_encrypted VARCHAR(128) NULL,
  pending_session_id CHAR(36) NULL,
  pending_expires_at DATETIME NULL,
  last_counter BIGINT UNSIGNED NULL,
  CONSTRAINT fk_admin_totp_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;
