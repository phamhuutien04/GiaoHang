const db = require('../db');

const DEFAULTS = {
  commissionPercent: 20,
  rideCommissionPercent: 20,
  shopCommissionPercent: 15,
  includedWeightKg: 2,
  feePerKg: 5000,
  volumeDivisor: 6000,
};

let cache = null;
let cacheExpiresAt = 0;

async function ensureSettingsTable() {
  await db.execute(`
    CREATE TABLE IF NOT EXISTS system_settings (
      id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
      setting_key VARCHAR(100) NOT NULL UNIQUE,
      setting_value VARCHAR(1000) NOT NULL,
      setting_type ENUM('string', 'integer', 'boolean', 'json') NOT NULL DEFAULT 'string',
      description VARCHAR(500) NULL,
      is_public TINYINT(1) NOT NULL DEFAULT 0,
      updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) ENGINE=InnoDB
  `);
}

async function getPricingSettings({ bypassCache = false } = {}) {
  if (!bypassCache && cache && Date.now() < cacheExpiresAt) {
    return cache;
  }
  try {
    await ensureSettingsTable();
    const [rows] = await db.execute(
      `SELECT setting_key, setting_value
       FROM system_settings
       WHERE setting_key IN (
         'platform_fee_percentage',
         'ride_platform_fee_percentage',
         'shop_platform_fee_percentage',
         'default_included_weight_kg',
         'default_fee_per_kg',
         'default_volume_divisor'
       )`,
    );
    const map = Object.fromEntries(rows.map(r => [r.setting_key, r.setting_value]));
    const parseNum = (raw, fallback) => {
      const n = Number(raw);
      return Number.isFinite(n) && n >= 0 ? n : fallback;
    };
    const settings = {
      commissionPercent: Math.min(80, parseNum(map.platform_fee_percentage, DEFAULTS.commissionPercent)),
      rideCommissionPercent: Math.min(80, parseNum(map.ride_platform_fee_percentage, DEFAULTS.rideCommissionPercent)),
      shopCommissionPercent: Math.min(80, parseNum(map.shop_platform_fee_percentage, DEFAULTS.shopCommissionPercent)),
      includedWeightKg: parseNum(map.default_included_weight_kg, DEFAULTS.includedWeightKg),
      feePerKg: parseNum(map.default_fee_per_kg, DEFAULTS.feePerKg),
      volumeDivisor: parseNum(map.default_volume_divisor, DEFAULTS.volumeDivisor),
    };
    cache = settings;
    cacheExpiresAt = Date.now() + 15000;
    return settings;
  } catch (_) {
    return { ...DEFAULTS };
  }
}

async function updatePricingSettings({
  commissionPercent,
  rideCommissionPercent,
  shopCommissionPercent,
  includedWeightKg,
  feePerKg,
  volumeDivisor,
  applyToAllServices = true,
}) {
  await ensureSettingsTable();
  const entries = [
    ['platform_fee_percentage', String(commissionPercent), 'string', 'Tỉ lệ chiết khấu giao hàng (%)'],
    ['default_included_weight_kg', String(includedWeightKg), 'string', 'Khối lượng miễn phí mặc định (kg)'],
    ['default_fee_per_kg', String(feePerKg), 'string', 'Phí vượt mỗi kg (VNĐ)'],
    ['default_volume_divisor', String(volumeDivisor), 'string', 'Hệ số quy đổi thể tích (cm³/kg)'],
  ];
  if (rideCommissionPercent !== undefined) {
    entries.push(['ride_platform_fee_percentage', String(rideCommissionPercent), 'string', 'Phí sàn đặt xe (%)']);
  }
  if (shopCommissionPercent !== undefined) {
    entries.push(['shop_platform_fee_percentage', String(shopCommissionPercent), 'string', 'Phí sàn cửa hàng mỗi món bán ra (%)']);
  }
  let c;
  let updatedServices = 0;
  try {
    c = await db.getConnection();
    await c.beginTransaction();
    for (const [key, value, type, desc] of entries) {
      await c.execute(
        `INSERT INTO system_settings (setting_key, setting_value, setting_type, description, is_public)
         VALUES (?, ?, ?, ?, 0)
         ON DUPLICATE KEY UPDATE setting_value = VALUES(setting_value), description = VALUES(description)`,
        [key, value, type, desc],
      );
    }
    if (applyToAllServices) {
      const [result] = await c.execute(
        `UPDATE service_pricing
         SET included_weight_kg = ?,
             fee_per_kg = ?,
             volume_divisor = ?,
             price_version = price_version + 1`,
        [includedWeightKg, feePerKg, volumeDivisor > 0 ? volumeDivisor : null],
      );
      updatedServices = result.affectedRows || 0;
    }
    await c.commit();
  } catch (err) {
    if (c) await c.rollback();
    throw err;
  } finally {
    if (c) c.release();
  }
  cache = null;
  return { settings: await getPricingSettings({ bypassCache: true }), updatedServices };
}

module.exports = { getPricingSettings, updatePricingSettings };
