require('dotenv').config();
const db = require('../src/db');

async function hasColumn(table, column) {
  const [rows] = await db.execute('SELECT 1 FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', [table, column]);
  return rows.length > 0;
}
async function addColumn(table, column, definition) {
  if (!(await hasColumn(table, column))) {
    await db.query(`ALTER TABLE \`${table}\` ADD COLUMN \`${column}\` ${definition}`);
    console.log(`Added ${table}.${column}`);
  }
}
async function migrate() {
  await addColumn('users', 'updated_at', 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP');
  await addColumn('businesses', 'updated_at', 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP');
  await addColumn('business_employees', 'updated_at', 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP');
  await addColumn('driver_profiles', 'approval_status', "ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending'");
  await addColumn('driver_profiles', 'review_note', 'VARCHAR(500) NULL');
  await addColumn('driver_profiles', 'reviewed_by_user_id', 'BIGINT UNSIGNED NULL');
  await addColumn('driver_profiles', 'reviewed_at', 'DATETIME NULL');
  await addColumn('driver_profiles', 'last_location_at', 'DATETIME NULL');
  await db.query(`CREATE TABLE IF NOT EXISTS account_status_history (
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
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS auth_sessions (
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
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS password_resets (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL UNIQUE,
    token_hash CHAR(64) NOT NULL UNIQUE,
    expires_at DATETIME NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_password_reset_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS driver_applications (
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
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS vehicles (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    driver_user_id BIGINT UNSIGNED NOT NULL,
    vehicle_type ENUM('motorbike','car','van','truck','other') NOT NULL,
    plate_number VARCHAR(20) NOT NULL UNIQUE,
    brand VARCHAR(50) NULL, model VARCHAR(50) NULL, year INT NULL,
    registration_number VARCHAR(50) NULL, max_weight_kg DECIMAL(8,2) NULL,
    insurance_expiry_date DATE NULL, last_inspection_date DATE NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    review_status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
    review_note VARCHAR(500) NULL, reviewed_by_user_id BIGINT UNSIGNED NULL, reviewed_at DATETIME NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    KEY idx_vehicles_driver_active (driver_user_id, is_active, review_status),
    CONSTRAINT fk_vehicle_driver FOREIGN KEY (driver_user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_vehicle_reviewer FOREIGN KEY (reviewed_by_user_id) REFERENCES users(id) ON DELETE SET NULL
  ) ENGINE=InnoDB`);
  await addColumn('vehicles', 'review_status', "ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending'");
  await addColumn('vehicles', 'review_note', 'VARCHAR(500) NULL');
  await addColumn('vehicles', 'reviewed_by_user_id', 'BIGINT UNSIGNED NULL');
  await addColumn('vehicles', 'reviewed_at', 'DATETIME NULL');
  await addColumn('vehicles', 'updated_at', 'TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP');
  // Preserve previously active legacy drivers and their already recorded vehicle information.
  await db.execute("UPDATE driver_profiles SET approval_status='approved' WHERE is_available=1 AND approval_status='pending'");
  await db.execute(`INSERT IGNORE INTO vehicles (driver_user_id, vehicle_type, plate_number, review_status)
    SELECT user_id, vehicle_type, vehicle_plate, 'approved' FROM driver_profiles
    WHERE vehicle_plate IS NOT NULL AND vehicle_plate <> '' AND approval_status='approved'`);
  console.log('Stage 3/4 database migration completed. Existing user records were preserved.');
}
migrate().then(() => db.end()).catch(async (error) => { console.error(error.message); await db.end(); process.exitCode = 1; });
