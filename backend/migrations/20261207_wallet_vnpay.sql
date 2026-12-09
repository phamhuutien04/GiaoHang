-- Migration: Wallet & VNPay Integration
-- Date: 2026-12-07

USE ghdnt;

-- ══════════════════════════════════════════════════════════════════════════════
-- WALLET TABLE - Ví điện tử của người dùng
-- ══════════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS wallets (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  status ENUM('active', 'locked', 'suspended') NOT NULL DEFAULT 'active',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_wallet_balance CHECK (balance >= 0),
  CONSTRAINT fk_wallet_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════════════════════
-- WALLET TRANSACTIONS - Lịch sử giao dịch ví
-- ══════════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS wallet_transactions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  wallet_id BIGINT UNSIGNED NOT NULL,
  transaction_type ENUM('deposit', 'withdraw', 'payment', 'refund', 'bonus') NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  balance_before DECIMAL(12,2) NOT NULL,
  balance_after DECIMAL(12,2) NOT NULL,
  description VARCHAR(500) NULL,
  reference_type ENUM('order', 'payment', 'vnpay', 'admin') NULL,
  reference_id BIGINT UNSIGNED NULL,
  status ENUM('pending', 'completed', 'failed', 'cancelled') NOT NULL DEFAULT 'pending',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_wallet_transactions_wallet (wallet_id, created_at DESC),
  KEY idx_wallet_transactions_status (status),
  CONSTRAINT fk_wallet_transaction_wallet FOREIGN KEY (wallet_id) REFERENCES wallets(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════════════════════
-- VNPAY TRANSACTIONS - Giao dịch VNPay
-- ══════════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS vnpay_transactions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  wallet_transaction_id BIGINT UNSIGNED NULL,
  txn_ref VARCHAR(100) NOT NULL UNIQUE,
  amount DECIMAL(12,2) NOT NULL,
  bank_code VARCHAR(20) NULL,
  bank_tran_no VARCHAR(100) NULL,
  card_type VARCHAR(20) NULL,
  order_info VARCHAR(255) NOT NULL,
  pay_date DATETIME NULL,
  response_code VARCHAR(10) NULL,
  transaction_no VARCHAR(100) NULL,
  transaction_status VARCHAR(10) NULL,
  secure_hash VARCHAR(255) NULL,
  status ENUM('pending', 'success', 'failed', 'cancelled') NOT NULL DEFAULT 'pending',
  raw_response TEXT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_vnpay_user_created (user_id, created_at DESC),
  KEY idx_vnpay_status (status),
  CONSTRAINT fk_vnpay_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_vnpay_wallet_transaction FOREIGN KEY (wallet_transaction_id) REFERENCES wallet_transactions(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════════════════════
-- GOOGLE AUTH - Lưu thông tin Google OAuth
-- ══════════════════════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS google_auth (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  google_id VARCHAR(100) NOT NULL UNIQUE,
  email VARCHAR(254) NOT NULL,
  name VARCHAR(255) NULL,
  picture VARCHAR(500) NULL,
  access_token TEXT NULL,
  refresh_token TEXT NULL,
  token_expires_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_google_auth_google_id (google_id),
  CONSTRAINT fk_google_auth_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════════════════════
-- INDEXES
-- ══════════════════════════════════════════════════════════════════════════════
CREATE INDEX idx_wallets_status ON wallets(status);
CREATE INDEX idx_wallet_transactions_type_status ON wallet_transactions(transaction_type, status);
CREATE INDEX idx_vnpay_txn_ref ON vnpay_transactions(txn_ref);

-- ══════════════════════════════════════════════════════════════════════════════
-- TRIGGER: Tự động tạo ví khi tạo user mới
-- ══════════════════════════════════════════════════════════════════════════════
DELIMITER //

CREATE TRIGGER after_user_insert_create_wallet
AFTER INSERT ON users
FOR EACH ROW
BEGIN
  INSERT INTO wallets (user_id, balance, status)
  VALUES (NEW.id, 0.00, 'active');
END//

DELIMITER ;

-- ══════════════════════════════════════════════════════════════════════════════
-- SAMPLE DATA: Tạo ví cho users hiện có
-- ══════════════════════════════════════════════════════════════════════════════
INSERT IGNORE INTO wallets (user_id, balance, status)
SELECT id, 0.00, 'active'
FROM users
WHERE NOT EXISTS (
  SELECT 1 FROM wallets WHERE wallets.user_id = users.id
);

-- ══════════════════════════════════════════════════════════════════════════════
-- SAMPLE TRANSACTION: Thêm 100,000đ vào ví customer mẫu
-- ══════════════════════════════════════════════════════════════════════════════
INSERT INTO wallet_transactions (wallet_id, transaction_type, amount, balance_before, balance_after, description, status)
SELECT 
  w.id, 
  'bonus', 
  100000.00, 
  0.00, 
  100000.00, 
  'Tiền thưởng chào mừng thành viên mới', 
  'completed'
FROM wallets w
JOIN users u ON w.user_id = u.id
WHERE u.email = 'customer@shipmatch.local'
AND NOT EXISTS (
  SELECT 1 FROM wallet_transactions WHERE wallet_id = w.id
);

-- Update wallet balance
UPDATE wallets w
JOIN users u ON w.user_id = u.id
SET w.balance = 100000.00
WHERE u.email = 'customer@shipmatch.local'
AND w.balance = 0.00;
