-- ShipMatch_AI schema + development sample data (MySQL/MariaDB)
-- Import this file in phpMyAdmin. It creates/selects ghdnt to match backend/.env (DB_NAME=ghdnt).
-- Sample accounts use the password: ShipMatch123!
-- Password hashes below are bcrypt hashes; replace/remove seed accounts before production.
CREATE DATABASE IF NOT EXISTS ghdnt CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ghdnt;

CREATE TABLE IF NOT EXISTS users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(254) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  phone VARCHAR(24) NULL,
  role ENUM('customer', 'business', 'employee', 'driver', 'admin') NOT NULL DEFAULT 'customer',
  status ENUM('active', 'disabled') NOT NULL DEFAULT 'active',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_users_email (email), KEY idx_users_role_status (role, status)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS admin_totp (
  user_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  secret_encrypted VARCHAR(128) NULL,
  pending_encrypted VARCHAR(128) NULL,
  pending_session_id CHAR(36) NULL,
  pending_expires_at DATETIME NULL,
  last_counter BIGINT UNSIGNED NULL,
  CONSTRAINT fk_admin_totp_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS businesses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  owner_user_id BIGINT UNSIGNED NOT NULL,
  business_name VARCHAR(180) NOT NULL,
  tax_code VARCHAR(32) NULL,
  phone VARCHAR(24) NULL,
  status ENUM('pending', 'active', 'disabled') NOT NULL DEFAULT 'pending',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_business_tax_code (tax_code), KEY idx_business_owner (owner_user_id),
  CONSTRAINT fk_business_owner FOREIGN KEY (owner_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS business_employees (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  business_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  permission_level ENUM('order_create', 'order_manage', 'business_admin') NOT NULL DEFAULT 'order_create',
  status ENUM('active', 'disabled') NOT NULL DEFAULT 'active',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_business_employee (business_id, user_id), KEY idx_employee_user (user_id),
  CONSTRAINT fk_employee_business FOREIGN KEY (business_id) REFERENCES businesses(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_employee_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS driver_profiles (
  user_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  vehicle_type ENUM('motorbike', 'car', 'van', 'truck', 'other') NOT NULL DEFAULT 'motorbike',
  vehicle_plate VARCHAR(20) NULL,
  is_available TINYINT(1) NOT NULL DEFAULT 0,
  current_latitude DECIMAL(10,7) NULL,
  current_longitude DECIMAL(10,7) NULL,
  last_location_at DATETIME NULL,
  rating DECIMAL(3,2) NOT NULL DEFAULT 5.00,
  completed_orders INT UNSIGNED NOT NULL DEFAULT 0,
  approval_status ENUM('pending', 'approved', 'rejected') NOT NULL DEFAULT 'pending',
  review_note VARCHAR(500) NULL,
  reviewed_by_user_id BIGINT UNSIGNED NULL,
  reviewed_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_driver_latitude CHECK (current_latitude IS NULL OR current_latitude BETWEEN -90 AND 90),
  CONSTRAINT chk_driver_longitude CHECK (current_longitude IS NULL OR current_longitude BETWEEN -180 AND 180),
  CONSTRAINT fk_driver_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS auth_sessions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  token_id CHAR(36) NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  expires_at DATETIME NOT NULL,
  revoked_at DATETIME NULL,
  last_used_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  user_agent VARCHAR(255) NULL,
  ip_address VARCHAR(45) NULL,
  KEY idx_auth_sessions_user_active (user_id, revoked_at, expires_at),
  CONSTRAINT fk_auth_session_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS driver_applications (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  license_number VARCHAR(50) NOT NULL,
  vehicle_type ENUM('motorbike','car','van','truck','other') NOT NULL,
  vehicle_plate VARCHAR(20) NOT NULL,
  vehicle_brand VARCHAR(50) NULL,
  vehicle_model VARCHAR(50) NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  applicant_note VARCHAR(500) NULL,
  review_note VARCHAR(500) NULL,
  reviewed_by_user_id BIGINT UNSIGNED NULL,
  reviewed_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_driver_applications_review (status, created_at),
  CONSTRAINT fk_driver_application_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_driver_application_reviewer FOREIGN KEY (reviewed_by_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS addresses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  label VARCHAR(80) NOT NULL,
  contact_name VARCHAR(120) NOT NULL,
  contact_phone VARCHAR(24) NOT NULL,
  address_line VARCHAR(255) NOT NULL,
  ward VARCHAR(100) NULL,
  district VARCHAR(100) NULL,
  city VARCHAR(100) NOT NULL,
  note VARCHAR(500) NULL,
  latitude DECIMAL(10,7) NULL,
  longitude DECIMAL(10,7) NULL,
  is_default TINYINT(1) NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_addresses_user (user_id),
  CONSTRAINT chk_address_latitude CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT chk_address_longitude CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT fk_address_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_code VARCHAR(32) NOT NULL,
  customer_user_id BIGINT UNSIGNED NOT NULL,
  business_id BIGINT UNSIGNED NULL,
  created_by_user_id BIGINT UNSIGNED NOT NULL,
  assigned_driver_user_id BIGINT UNSIGNED NULL,
  pickup_contact_name VARCHAR(120) NOT NULL,
  pickup_contact_phone VARCHAR(24) NOT NULL,
  pickup_address VARCHAR(255) NOT NULL,
  pickup_latitude DECIMAL(10,7) NULL,
  pickup_longitude DECIMAL(10,7) NULL,
  delivery_contact_name VARCHAR(120) NOT NULL,
  delivery_contact_phone VARCHAR(24) NOT NULL,
  delivery_address VARCHAR(255) NOT NULL,
  delivery_latitude DECIMAL(10,7) NULL,
  delivery_longitude DECIMAL(10,7) NULL,
  package_description VARCHAR(500) NULL,
  package_weight_kg DECIMAL(8,2) NULL,
  cod_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  delivery_fee DECIMAL(12,2) NULL,
  notes VARCHAR(1000) NULL,
  status ENUM('pending', 'matching', 'assigned', 'picked_up', 'in_transit', 'delivered', 'cancelled', 'failed') NOT NULL DEFAULT 'pending',
  requested_pickup_at DATETIME NULL,
  delivered_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_orders_code (order_code),
  KEY idx_orders_customer_created (customer_user_id, created_at),
  KEY idx_orders_driver_status (assigned_driver_user_id, status),
  KEY idx_orders_business_created (business_id, created_at),
  KEY idx_orders_status_created (status, created_at),
  CONSTRAINT chk_order_weight CHECK (package_weight_kg IS NULL OR package_weight_kg >= 0),
  CONSTRAINT chk_order_cod CHECK (cod_amount >= 0),
  CONSTRAINT chk_order_fee CHECK (delivery_fee IS NULL OR delivery_fee >= 0),
  CONSTRAINT fk_order_customer FOREIGN KEY (customer_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_order_creator FOREIGN KEY (created_by_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_order_business FOREIGN KEY (business_id) REFERENCES businesses(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_order_driver FOREIGN KEY (assigned_driver_user_id) REFERENCES driver_profiles(user_id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS order_status_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  changed_by_user_id BIGINT UNSIGNED NULL,
  old_status ENUM('pending', 'matching', 'assigned', 'picked_up', 'in_transit', 'delivered', 'cancelled', 'failed') NULL,
  new_status ENUM('pending', 'matching', 'assigned', 'picked_up', 'in_transit', 'delivered', 'cancelled', 'failed') NOT NULL,
  note VARCHAR(500) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_order_history_order_time (order_id, created_at),
  CONSTRAINT fk_history_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_history_user FOREIGN KEY (changed_by_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS password_resets (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  token_hash VARCHAR(64) NOT NULL UNIQUE,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_password_resets_expires (expires_at),
  CONSTRAINT fk_password_reset_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS customer_profiles (
  user_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  lifetime_orders INT UNSIGNED NOT NULL DEFAULT 0,
  total_spent DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  rating DECIMAL(3,2) NOT NULL DEFAULT 5.00,
  is_verified TINYINT(1) NOT NULL DEFAULT 0,
  preferred_payment_method ENUM('card', 'wallet', 'cash', 'bank_transfer') NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_customer_profile_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS activity_logs (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NULL,
  action VARCHAR(100) NOT NULL,
  entity_type VARCHAR(50) NOT NULL,
  entity_id BIGINT UNSIGNED NULL,
  old_value JSON NULL,
  new_value JSON NULL,
  ip_address VARCHAR(45) NULL,
  user_agent VARCHAR(500) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_activity_logs_user_time (user_id, created_at),
  KEY idx_activity_logs_entity (entity_type, entity_id),
  CONSTRAINT fk_activity_logs_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS account_status_history (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  changed_by_user_id BIGINT UNSIGNED NOT NULL,
  old_status ENUM('active','disabled') NOT NULL,
  new_status ENUM('active','disabled') NOT NULL,
  reason VARCHAR(500) NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_account_status_user_time(user_id,created_at),
  CONSTRAINT fk_account_status_user FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_account_status_actor FOREIGN KEY(changed_by_user_id) REFERENCES users(id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS notifications (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  title VARCHAR(200) NOT NULL,
  message VARCHAR(1000) NOT NULL,
  type ENUM('order', 'payment', 'review', 'account', 'system') NOT NULL DEFAULT 'system',
  channel ENUM('in_app', 'email', 'sms') NOT NULL DEFAULT 'in_app',
  related_order_id BIGINT UNSIGNED NULL,
  status ENUM('unread', 'read', 'archived') NOT NULL DEFAULT 'unread',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  read_at DATETIME NULL,
  KEY idx_notifications_user_status (user_id, status, created_at DESC),
  CONSTRAINT fk_notification_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_notification_order FOREIGN KEY (related_order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS service_pricing (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  service_type ENUM('standard', 'express', 'overnight') NOT NULL DEFAULT 'standard',
  city VARCHAR(100) NOT NULL,
  min_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
  max_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 30,
  base_fee DECIMAL(12,2) NOT NULL,
  per_km_fee DECIMAL(8,2) NOT NULL,
  included_distance_km DECIMAL(8,2) NOT NULL DEFAULT 0,
  included_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
  fee_per_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
  service_surcharge DECIMAL(12,2) NOT NULL DEFAULT 0,
  bulky_surcharge DECIMAL(12,2) NOT NULL DEFAULT 0,
  max_dimension_cm DECIMAL(8,2) NULL,
  volume_divisor DECIMAL(8,2) NULL,
  center_latitude DECIMAL(10,7) NULL,
  center_longitude DECIMAL(10,7) NULL,
  coverage_radius_km DECIMAL(8,2) NULL,
  max_distance_km DECIMAL(8,2) NOT NULL DEFAULT 100,
  estimated_hours DECIMAL(6,2) NOT NULL DEFAULT 24,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  price_version INT UNSIGNED NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_pricing_service_city_weight (service_type, city, min_weight_kg, max_weight_kg),
  KEY idx_pricing_active_city (is_active, city)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS prohibited_goods (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL,
  keyword VARCHAR(100) NOT NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_prohibited_keyword(keyword)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS discount_codes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(40) NOT NULL UNIQUE,
  discount_type ENUM('fixed','percent') NOT NULL,
  discount_value DECIMAL(12,2) NOT NULL,
  max_discount DECIMAL(12,2) NULL,
  min_order_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
  starts_at DATETIME NULL,
  expires_at DATETIME NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS delivery_quotes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  quote_code CHAR(36) NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  service_type VARCHAR(20) NOT NULL,
  city VARCHAR(100) NOT NULL,
  pickup_latitude DECIMAL(10,7) NOT NULL,
  pickup_longitude DECIMAL(10,7) NOT NULL,
  delivery_latitude DECIMAL(10,7) NOT NULL,
  delivery_longitude DECIMAL(10,7) NOT NULL,
  distance_km DECIMAL(10,3) NOT NULL,
  chargeable_weight_kg DECIMAL(8,2) NOT NULL,
  package_data JSON NOT NULL,
  breakdown JSON NOT NULL,
  quoted_amount DECIMAL(12,2) NOT NULL,
  price_version INT UNSIGNED NOT NULL,
  discount_code VARCHAR(40) NULL,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_delivery_quotes_user_time(user_id,created_at),
  CONSTRAINT fk_delivery_quote_user FOREIGN KEY(user_id) REFERENCES users(id) ON DELETE RESTRICT,
  CONSTRAINT fk_delivery_quote_service FOREIGN KEY(service_id) REFERENCES service_pricing(id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS payments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  method ENUM('card', 'wallet', 'cash', 'bank_transfer', 'cod') NOT NULL DEFAULT 'card',
  status ENUM('pending', 'completed', 'failed', 'refunded', 'cancelled') NOT NULL DEFAULT 'pending',
  transaction_ref VARCHAR(100) NULL UNIQUE,
  gateway_response JSON NULL,
  paid_at DATETIME NULL,
  refunded_at DATETIME NULL,
  note VARCHAR(500) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_payments_order_status (order_id, status),
  KEY idx_payments_created (created_at DESC),
  CONSTRAINT fk_payment_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS reviews (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  reviewer_user_id BIGINT UNSIGNED NOT NULL,
  reviewed_user_id BIGINT UNSIGNED NOT NULL,
  rating INT NOT NULL,
  comment VARCHAR(1000) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_review_order_reviewer (order_id, reviewer_user_id),
  KEY idx_review_reviewed_user (reviewed_user_id, created_at),
  KEY idx_review_order (order_id),
  CONSTRAINT fk_review_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_review_reviewer FOREIGN KEY (reviewer_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_review_reviewed FOREIGN KEY (reviewed_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS order_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  description VARCHAR(255) NOT NULL,
  quantity INT NOT NULL DEFAULT 1,
  unit_weight_kg DECIMAL(8,2) NULL,
  unit_value DECIMAL(12,2) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_order_items_order (order_id),
  CONSTRAINT fk_order_item_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS driver_locations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  latitude DECIMAL(10,7) NOT NULL,
  longitude DECIMAL(10,7) NOT NULL,
  accuracy_meters INT UNSIGNED NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_driver_locations_user_time (user_id, created_at DESC),
  CONSTRAINT chk_driver_location_lat CHECK (latitude BETWEEN -90 AND 90),
  CONSTRAINT chk_driver_location_lng CHECK (longitude BETWEEN -180 AND 180),
  CONSTRAINT fk_driver_location_user FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS driver_assignments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  driver_user_id BIGINT UNSIGNED NOT NULL,
  assigned_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  accepted_at DATETIME NULL,
  rejected_at DATETIME NULL,
  rejection_reason VARCHAR(500) NULL,
  completed_at DATETIME NULL,
  is_current TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_assignments_order_current (order_id, is_current),
  KEY idx_assignments_driver_time (driver_user_id, assigned_at DESC),
  CONSTRAINT fk_assignment_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_assignment_driver FOREIGN KEY (driver_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS vehicles (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  driver_user_id BIGINT UNSIGNED NOT NULL,
  vehicle_type ENUM('motorbike', 'car', 'van', 'truck', 'other') NOT NULL,
  plate_number VARCHAR(20) NOT NULL UNIQUE,
  brand VARCHAR(50) NULL,
  model VARCHAR(50) NULL,
  year INT NULL,
  registration_number VARCHAR(50) NULL,
  max_weight_kg DECIMAL(8,2) NULL,
  insurance_expiry_date DATE NULL,
  last_inspection_date DATE NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  review_status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  review_note VARCHAR(500) NULL,
  reviewed_by_user_id BIGINT UNSIGNED NULL,
  reviewed_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_vehicles_driver_active (driver_user_id, is_active),
  CONSTRAINT fk_vehicle_driver FOREIGN KEY (driver_user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_vehicle_reviewer FOREIGN KEY (reviewed_by_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS ai_recommendations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NULL,
  recommendation_type ENUM('driver_match', 'price_optimization', 'route_suggestion') NOT NULL,
  recommendation_data JSON NOT NULL,
  score DECIMAL(5,4) NOT NULL,
  was_accepted TINYINT(1) NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_ai_recommendations_order (order_id),
  KEY idx_ai_recommendations_type (recommendation_type, created_at DESC),
  CONSTRAINT fk_ai_recommendation_order FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS system_settings (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  setting_key VARCHAR(100) NOT NULL UNIQUE,
  setting_value VARCHAR(1000) NOT NULL,
  setting_type ENUM('string', 'integer', 'boolean', 'json') NOT NULL DEFAULT 'string',
  description VARCHAR(500) NULL,
  is_public TINYINT(1) NOT NULL DEFAULT 0,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_settings_key (setting_key)
) ENGINE=InnoDB;

-- Insert default system settings
INSERT IGNORE INTO system_settings (setting_key, setting_value, setting_type, description, is_public) VALUES
('order_matching_timeout_seconds', '1800', 'integer', 'Time to match order to driver', 0),
('driver_acceptance_timeout_seconds', '300', 'integer', 'Time for driver to accept order', 0),
('max_delivery_distance_km', '100', 'integer', 'Maximum delivery distance', 0),
('platform_fee_percentage', '15', 'integer', 'Platform commission percentage', 0),
('min_driver_rating', '3.5', 'string', 'Minimum driver rating to accept orders', 0),
('admin_notification_email', 'admin@shipmatch.local', 'string', 'Email for admin alerts', 0);

-- DEVELOPMENT SAMPLE DATA. INSERT IGNORE prevents duplicate-email rows on re-import.
-- Shared password for all five accounts: ShipMatch123!
-- Shared Node.js scrypt hash for the exact password above.
INSERT IGNORE INTO users (full_name, email, password_hash, role, status) VALUES
('Nguyễn Minh An', 'customer@shipmatch.local', '$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=', 'customer', 'active'),
('Công ty Mẫu ShipMatch', 'business@shipmatch.local', '$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=', 'business', 'active'),
('Nhân viên Công ty Mẫu', 'employee@shipmatch.local', '$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=', 'employee', 'active'),
('Trần Văn Tài', 'driver@shipmatch.local', '$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=', 'driver', 'active'),
('Quản trị ShipMatch', 'admin@shipmatch.local', '$scrypt$16384$8$1$4fzqj+BGPXfzeJyOSesHwQ==$5frj/jiZWIJyigANNtd8uGjZMBjlk9lRWYmzLcHZNdc=', 'admin', 'active');

INSERT IGNORE INTO businesses (id, owner_user_id, business_name, tax_code, phone, status)
SELECT 1, id, 'Công ty Mẫu ShipMatch', 'SM-TEST-001', '0900000001', 'active'
FROM users WHERE email = 'business@shipmatch.local';

INSERT IGNORE INTO business_employees (business_id, user_id, permission_level, status)
SELECT b.id, u.id, 'order_create', 'active'
FROM businesses b JOIN users u ON u.email = 'employee@shipmatch.local'
WHERE b.tax_code = 'SM-TEST-001';

INSERT IGNORE INTO driver_profiles (user_id, vehicle_type, vehicle_plate, is_available, current_latitude, current_longitude, last_location_at, rating, completed_orders, approval_status)
SELECT id, 'motorbike', '59X1-TEST', 1, 10.7769000, 106.7009000, NOW(), 4.80, 24, 'approved'
FROM users WHERE email = 'driver@shipmatch.local';

INSERT IGNORE INTO vehicles (driver_user_id, vehicle_type, plate_number, brand, model, review_status, is_active)
SELECT id, 'motorbike', '59X1-TEST', 'Dữ liệu mẫu', 'Xe máy mẫu', 'approved', 1
FROM users WHERE email = 'driver@shipmatch.local';

INSERT IGNORE INTO addresses (user_id, label, contact_name, contact_phone, address_line, ward, district, city, latitude, longitude, is_default)
SELECT id, 'Nhà', 'Nguyễn Minh An', '0900000002', '12 Nguyễn Huệ', 'Bến Nghé', 'Quận 1', 'TP. Hồ Chí Minh', 10.7736000, 106.7030000, 1
FROM users WHERE email = 'customer@shipmatch.local';

INSERT IGNORE INTO orders (
  order_code, customer_user_id, business_id, created_by_user_id, assigned_driver_user_id,
  pickup_contact_name, pickup_contact_phone, pickup_address, pickup_latitude, pickup_longitude,
  delivery_contact_name, delivery_contact_phone, delivery_address, delivery_latitude, delivery_longitude,
  package_description, package_weight_kg, cod_amount, delivery_fee, notes, status
)
SELECT
  'SMAI-DEMO-0001', customer.id, business.id, customer.id, driver.user_id,
  'Nguyễn Minh An', '0900000002', '12 Nguyễn Huệ, Quận 1, TP. Hồ Chí Minh', 10.7736000, 106.7030000,
  'Lê Thu Hà', '0900000003', '25 Lê Lợi, Quận 1, TP. Hồ Chí Minh', 10.7721000, 106.6980000,
  'Tài liệu mẫu', 0.50, 0.00, 25000.00, 'Dữ liệu minh họa để kiểm tra; không phải đơn giao thực tế.', 'assigned'
FROM users customer
JOIN businesses business ON business.tax_code = 'SM-TEST-001'
JOIN driver_profiles driver ON driver.user_id = (SELECT id FROM users WHERE email = 'driver@shipmatch.local')
WHERE customer.email = 'customer@shipmatch.local';

INSERT INTO order_status_history (order_id, changed_by_user_id, old_status, new_status, note)
SELECT id, customer_user_id, NULL, 'pending', 'Tạo đơn mẫu phục vụ kiểm thử.'
FROM orders WHERE order_code = 'SMAI-DEMO-0001'
AND NOT EXISTS (
  SELECT 1 FROM order_status_history h WHERE h.order_id = orders.id AND h.new_status = 'pending'
);
INSERT INTO order_status_history (order_id, changed_by_user_id, old_status, new_status, note)
SELECT o.id, driver.user_id, 'pending', 'assigned', 'Gán tài xế mẫu để kiểm tra luồng.'
FROM orders o JOIN driver_profiles driver ON driver.user_id = o.assigned_driver_user_id
WHERE o.order_code = 'SMAI-DEMO-0001'
AND NOT EXISTS (
  SELECT 1 FROM order_status_history h WHERE h.order_id = o.id AND h.new_status = 'assigned'
);
