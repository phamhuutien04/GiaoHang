-- Phase 6 & 7: Advanced Order Management & Status Tracking
-- This migration adds versioning, enhanced status tracking, and order management features

USE ghdnt;

-- 1. Alter orders table to add Phase 6-7 columns
ALTER TABLE orders 
ADD COLUMN IF NOT EXISTS sender_user_id BIGINT UNSIGNED NULL,
ADD COLUMN IF NOT EXISTS recipient_user_id BIGINT UNSIGNED NULL,
ADD COLUMN IF NOT EXISTS service_id BIGINT UNSIGNED NOT NULL DEFAULT 1,
ADD COLUMN IF NOT EXISTS pickup_address_id BIGINT UNSIGNED NULL,
ADD COLUMN IF NOT EXISTS delivery_address_id BIGINT UNSIGNED NULL,
ADD COLUMN IF NOT EXISTS base_price DECIMAL(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS additional_charges DECIMAL(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_price DECIMAL(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS current_status VARCHAR(50) DEFAULT 'pending_assignment',
ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMP NULL,
ADD COLUMN IF NOT EXISTS cancelled_reason VARCHAR(500) NULL,
ADD COLUMN IF NOT EXISTS cancelled_by INT NULL,
ADD COLUMN IF NOT EXISTS version INT DEFAULT 1,
ADD COLUMN IF NOT EXISTS created_by INT UNSIGNED NOT NULL DEFAULT 1;

-- Add indexes
ALTER TABLE orders ADD INDEX IF NOT EXISTS idx_orders_customer_status (customer_user_id, current_status);
ALTER TABLE orders ADD INDEX IF NOT EXISTS idx_orders_status_created (current_status, created_at DESC);
ALTER TABLE orders ADD INDEX IF NOT EXISTS idx_orders_sender_recipient (sender_user_id, recipient_user_id);
ALTER TABLE orders ADD INDEX IF NOT EXISTS idx_orders_cancelled (cancelled_at, cancelled_by);

-- Add foreign keys (only if columns exist after alter)
ALTER TABLE orders ADD CONSTRAINT IF NOT EXISTS fk_order_sender FOREIGN KEY (sender_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE orders ADD CONSTRAINT IF NOT EXISTS fk_order_recipient FOREIGN KEY (recipient_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE orders ADD CONSTRAINT IF NOT EXISTS fk_order_service FOREIGN KEY (service_id) REFERENCES service_pricing(id) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE orders ADD CONSTRAINT IF NOT EXISTS fk_order_pickup_address FOREIGN KEY (pickup_address_id) REFERENCES addresses(id) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE orders ADD CONSTRAINT IF NOT EXISTS fk_order_delivery_address FOREIGN KEY (delivery_address_id) REFERENCES addresses(id) ON UPDATE CASCADE ON DELETE SET NULL;

-- 2. Create order_status_transitions table (replaces simple history)
CREATE TABLE IF NOT EXISTS order_status_transitions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  from_status VARCHAR(50),
  to_status VARCHAR(50) NOT NULL,
  
  -- Who changed it
  changed_by INT UNSIGNED NOT NULL,
  changed_by_role VARCHAR(50),
  
  -- Why
  reason VARCHAR(500),
  notes VARCHAR(1000),
  
  -- Metadata
  data JSON,
  
  -- Audit
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  
  KEY idx_order_transitions_order (order_id, created_at),
  KEY idx_order_transitions_status (from_status, to_status),
  CONSTRAINT fk_transition_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_transition_user FOREIGN KEY (changed_by) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 3. Create order_notes table
CREATE TABLE IF NOT EXISTS order_notes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  content VARCHAR(2000) NOT NULL,
  created_by INT UNSIGNED NOT NULL,
  created_by_role VARCHAR(50),
  
  -- Audit
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  
  KEY idx_order_notes_order (order_id, created_at),
  CONSTRAINT fk_notes_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_notes_user FOREIGN KEY (created_by) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 4. Create order_documents table (for attachments)
CREATE TABLE IF NOT EXISTS order_documents (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  document_type ENUM('invoice', 'receipt', 'proof_of_delivery', 'photo', 'other') NOT NULL,
  file_name VARCHAR(255) NOT NULL,
  file_url VARCHAR(512) NOT NULL,
  file_size INT UNSIGNED NOT NULL,
  uploaded_by INT UNSIGNED NOT NULL,
  
  -- Audit
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  
  KEY idx_order_documents_order (order_id),
  KEY idx_order_documents_type (document_type),
  CONSTRAINT fk_documents_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_documents_user FOREIGN KEY (uploaded_by) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 5. Update order_items table (already exists, ensure it's proper)
ALTER TABLE order_items ADD COLUMN IF NOT EXISTS (
  unit_price DECIMAL(12,2) DEFAULT 0,
  total_item_price DECIMAL(12,2) DEFAULT 0
);

-- 6. Create driver_assignments_v2 table (better tracking)
CREATE TABLE IF NOT EXISTS driver_assignment_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  driver_user_id BIGINT UNSIGNED NOT NULL,
  assignment_status ENUM('proposed', 'accepted', 'rejected', 'completed', 'cancelled') NOT NULL,
  
  -- Timing
  assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  accepted_at DATETIME NULL,
  rejected_at DATETIME NULL,
  rejection_reason VARCHAR(500),
  completed_at DATETIME NULL,
  
  -- Metadata
  assignment_data JSON,
  
  -- Audit
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  
  KEY idx_assignment_history_order (order_id, assignment_status),
  KEY idx_assignment_history_driver (driver_user_id, assigned_at DESC),
  CONSTRAINT fk_assignment_history_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_assignment_history_driver FOREIGN KEY (driver_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

-- Insert migration metadata
INSERT INTO system_settings (setting_key, setting_value, setting_type, description)
VALUES 
  ('phase6_7_orders_migration', '1', 'integer', 'Phase 6-7 orders system migration applied'),
  ('order_cancellation_allowed_statuses', 'pending_assignment,searching_driver,driver_proposed,driver_assigned,driver_accepted', 'string', 'Statuses where order can be cancelled')
ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value), updated_at = CURRENT_TIMESTAMP;

-- Create sample orders with new structure
INSERT IGNORE INTO orders (
  order_code, customer_user_id, business_id, created_by_user_id, 
  sender_user_id, recipient_user_id, service_id,
  pickup_contact_name, pickup_contact_phone, pickup_address, pickup_latitude, pickup_longitude,
  delivery_contact_name, delivery_contact_phone, delivery_address, delivery_latitude, delivery_longitude,
  package_description, package_weight_kg, 
  base_price, additional_charges, total_price,
  current_status, status, notes
)
SELECT
  'SM-20261029-001-A1B2', u.id, b.id, u.id,
  u.id, (SELECT id FROM users WHERE email='customer@shipmatch.local' LIMIT 1), sp.id,
  'Nguyễn Minh An', '0900000002', '12 Nguyễn Huệ, Quận 1, TP. Hồ Chí Minh', 10.7736000, 106.7030000,
  'Lê Thu Hà', '0900000003', '25 Lê Lợi, Quận 1, TP. Hồ Chí Minh', 10.7721000, 106.6980000,
  'Tài liệu mẫu Phase 6', 0.50,
  25000.00, 0.00, 25000.00,
  'pending_assignment', 'pending', 'Mẫu đơn hàng Phase 6-7'
FROM users u
JOIN businesses b ON b.tax_code = 'SM-TEST-001'
JOIN service_pricing sp ON sp.is_active = 1 LIMIT 1
WHERE u.email = 'customer@shipmatch.local';

-- Log initial transition
INSERT IGNORE INTO order_status_transitions (order_id, from_status, to_status, changed_by, changed_by_role, reason, notes)
SELECT o.id, NULL, 'pending_assignment', o.created_by_user_id, 'customer', 'Order created', 'Initial order creation'
FROM orders o WHERE o.order_code = 'SM-20261029-001-A1B2';

COMMIT;
