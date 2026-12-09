const db = require('../db');

let withdrawalTablesReady = null;

function ensureWithdrawalTables() {
  if (!withdrawalTablesReady) {
    withdrawalTablesReady = (async () => {
      await db.execute(`
        CREATE TABLE IF NOT EXISTS driver_bank_accounts (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          user_id BIGINT UNSIGNED NOT NULL,
          bank_name VARCHAR(100) NOT NULL,
          account_number VARCHAR(50) NOT NULL,
          account_holder VARCHAR(120) NOT NULL,
          is_default TINYINT(1) NOT NULL DEFAULT 0,
          created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
          KEY idx_driver_bank_user (user_id),
          CONSTRAINT fk_driver_bank_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB
      `);
      await db.execute(`
        CREATE TABLE IF NOT EXISTS withdrawal_requests (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          user_id BIGINT UNSIGNED NOT NULL,
          wallet_id BIGINT UNSIGNED NOT NULL,
          wallet_transaction_id BIGINT UNSIGNED NULL,
          bank_name VARCHAR(100) NOT NULL,
          account_number VARCHAR(50) NOT NULL,
          account_holder VARCHAR(120) NOT NULL,
          amount DECIMAL(12,2) NOT NULL,
          status ENUM('pending', 'approved', 'rejected') NOT NULL DEFAULT 'pending',
          admin_note VARCHAR(500) NULL,
          reviewed_by_user_id BIGINT UNSIGNED NULL,
          reviewed_at TIMESTAMP NULL,
          created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
          KEY idx_withdrawal_user_status (user_id, status),
          KEY idx_withdrawal_status_created (status, created_at DESC),
          CONSTRAINT fk_withdrawal_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
          CONSTRAINT fk_withdrawal_wallet FOREIGN KEY (wallet_id) REFERENCES wallets(id) ON DELETE CASCADE
        ) ENGINE=InnoDB
      `);
    })().catch(err => {
      withdrawalTablesReady = null;
      throw err;
    });
  }
  return withdrawalTablesReady;
}

module.exports = { ensureWithdrawalTables };
