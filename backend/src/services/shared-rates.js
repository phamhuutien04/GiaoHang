const db = require('../db');

const priority = "CASE WHEN city = 'Toàn quốc' THEN 0 ELSE 1 END, base_fee, id";

async function sharedRates(weight, serviceType) {
  const params = [weight];
  if (serviceType != null) params.push(serviceType);
  const [rows] = await db.execute(
    `SELECT * FROM service_pricing
     WHERE is_active = 1 AND ? BETWEEN min_weight_kg AND max_weight_kg
       ${serviceType == null ? '' : 'AND service_type = ?'}
     ORDER BY ${priority}`,
    params,
  );
  return rows;
}

const missingRateMessage = 'Chưa có bảng giá chung đang hoạt động cho dịch vụ và khối lượng đã chọn.';

module.exports = { sharedRates, missingRateMessage };
