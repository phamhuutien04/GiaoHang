-- Phase 6 & 7: Simple Migration (Compatibility)
-- Run each statement separately in phpMyAdmin

USE ghdnt;

-- Add columns to orders table (without IF NOT EXISTS for compatibility)
ALTER TABLE orders 
ADD sender_user_id BIGINT UNSIGNED NULL,
ADD recipient_user_id BIGINT UNSIGNED NULL,
ADD service_id BIGINT UNSIGNED DEFAULT 1,
ADD pickup_address_id BIGINT UNSIGNED NULL,
ADD delivery_address_id BIGINT UNSIGNED NULL,
ADD base_price DECIMAL(12,2) DEFAULT 0,
ADD additional_charges DECIMAL(12,2) DEFAULT 0,
ADD total_price DECIMAL(12,2) DEFAULT 0,
ADD current_status VARCHAR(50) DEFAULT 'pending_assignment',
ADD cancelled_at TIMESTAMP NULL,
ADD cancelled_reason VARCHAR(500) NULL,
ADD cancelled_by INT NULL,
ADD version INT DEFAULT 1;

-- Add indexes
ALTER TABLE orders ADD INDEX idx_orders_customer_status (customer_user_id, current_status);
ALTER TABLE orders ADD INDEX idx_orders_status_created (current_status, created_at DESC);

-- 2. Create order_status_transitions table
CREATE TABLE order_status_transitions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  from_status VARCHAR(50),
  to_status VARCHAR(50) NOT NULL,
  changed_by INT UNSIGNED NOT NULL,
  changed_by_role VARCHAR(50),
  reason VARCHAR(500),
  notes VARCHAR(1000),
  data JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  KEY idx_order_transitions_order (order_id, created_at),
  CONSTRAINT fk_transition_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
);

-- 3. Create order_notes table
CREATE TABLE order_notes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  content VARCHAR(2000) NOT NULL,
  created_by INT UNSIGNED NOT NULL,
  created_by_role VARCHAR(50),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  KEY idx_order_notes_order (order_id, created_at),
  CONSTRAINT fk_notes_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
);

-- 4. Create order_documents table
CREATE TABLE order_documents (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  document_type ENUM('invoice', 'receipt', 'proof_of_delivery', 'photo', 'other') NOT NULL,
  file_name VARCHAR(255) NOT NULL,
  file_url VARCHAR(512) NOT NULL,
  file_size INT UNSIGNED NOT NULL,
  uploaded_by INT UNSIGNED NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  KEY idx_order_documents_order (order_id),
  CONSTRAINT fk_documents_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
);

-- 5. Create driver_assignment_history table
CREATE TABLE driver_assignment_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  driver_user_id BIGINT UNSIGNED NOT NULL,
  assignment_status ENUM('proposed', 'accepted', 'rejected', 'completed', 'cancelled') NOT NULL,
  assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  accepted_at DATETIME NULL,
  rejected_at DATETIME NULL,
  rejection_reason VARCHAR(500),
  completed_at DATETIME NULL,
  assignment_data JSON,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  KEY idx_assignment_history_order (order_id, assignment_status),
  CONSTRAINT fk_assignment_history_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
);

-- Insert system settings
INSERT INTO system_settings (setting_key, setting_value, setting_type, description)
VALUES 
  ('phase6_7_orders_migration', '1', 'integer', 'Phase 6-7 orders system migration applied'),
  ('order_cancellation_allowed_statuses', 'pending_assignment,searching_driver,driver_proposed,driver_assigned,driver_accepted', 'string', 'Statuses where order can be cancelled')
ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value);
