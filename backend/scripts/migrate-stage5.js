require('dotenv').config();
const db = require('../src/db');
async function hasColumn(table, column) {
  const [rows] = await db.execute('SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name=? AND column_name=?', [table,column]);
  return rows.length > 0;
}
async function addColumn(table,column,definition) {
  if (!(await hasColumn(table,column))) await db.query(`ALTER TABLE \`${table}\` ADD COLUMN \`${column}\` ${definition}`);
}
async function migrate() {
  await db.query(`CREATE TABLE IF NOT EXISTS service_pricing (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    service_type ENUM('standard','express','overnight') NOT NULL DEFAULT 'standard',
    city VARCHAR(100) NOT NULL,
    min_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
    max_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 30,
    base_fee DECIMAL(12,2) NOT NULL DEFAULT 0,
    per_km_fee DECIMAL(8,2) NOT NULL DEFAULT 0,
    included_distance_km DECIMAL(8,2) NOT NULL DEFAULT 0,
    included_weight_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
    fee_per_kg DECIMAL(8,2) NOT NULL DEFAULT 0,
    service_surcharge DECIMAL(12,2) NOT NULL DEFAULT 0,
    bulky_surcharge DECIMAL(12,2) NOT NULL DEFAULT 0,
    max_dimension_cm DECIMAL(8,2) NULL,
    volume_divisor DECIMAL(8,2) NULL,
    max_distance_km DECIMAL(8,2) NOT NULL DEFAULT 100,
    estimated_hours DECIMAL(6,2) NOT NULL DEFAULT 24,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    price_version INT UNSIGNED NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_pricing_service_city_weight (service_type,city,min_weight_kg,max_weight_kg),
    KEY idx_pricing_active_city (is_active,city)
  ) ENGINE=InnoDB`);
  const columns={
    included_distance_km:'DECIMAL(8,2) NOT NULL DEFAULT 0',
    included_weight_kg:'DECIMAL(8,2) NOT NULL DEFAULT 0',
    fee_per_kg:'DECIMAL(8,2) NOT NULL DEFAULT 0',
    service_surcharge:'DECIMAL(12,2) NOT NULL DEFAULT 0',
    bulky_surcharge:'DECIMAL(12,2) NOT NULL DEFAULT 0',
    max_dimension_cm:'DECIMAL(8,2) NULL',
    volume_divisor:'DECIMAL(8,2) NULL',
    center_latitude:'DECIMAL(10,7) NULL',
    center_longitude:'DECIMAL(10,7) NULL',
    coverage_radius_km:'DECIMAL(8,2) NULL',
    max_distance_km:'DECIMAL(8,2) NOT NULL DEFAULT 100',
    estimated_hours:'DECIMAL(6,2) NOT NULL DEFAULT 24',
    price_version:'INT UNSIGNED NOT NULL DEFAULT 1',
  };
  for(const [name,definition] of Object.entries(columns)) await addColumn('service_pricing',name,definition);
  await db.query(`CREATE TABLE IF NOT EXISTS prohibited_goods (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    keyword VARCHAR(100) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_prohibited_keyword(keyword)
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS discount_codes (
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
  ) ENGINE=InnoDB`);
  await db.query(`CREATE TABLE IF NOT EXISTS delivery_quotes (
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
  ) ENGINE=InnoDB`);
  // Do not seed rates or prohibited categories: an administrator must explicitly configure business rules.
  console.log('Stage 5 pricing schema ready; no rates or prohibited-item rules were invented.');
}
migrate().then(()=>db.end()).catch(async e=>{console.error(e.message);await db.end();process.exitCode=1;});
