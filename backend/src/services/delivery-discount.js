const db = require('../db');

async function deliveryDiscount(input, amount) {
  const code = String(input ?? '').trim().toUpperCase();
  if (!code) return { discount: 0, code: null };
  const [[coupon]] = await db.execute(
    `SELECT code, discount_type, discount_value, max_discount, min_order_amount
     FROM discount_codes
     WHERE code=? AND is_active=1 AND (starts_at IS NULL OR starts_at<=NOW())
       AND (expires_at IS NULL OR expires_at>NOW())
     LIMIT 1`,
    [code],
  );
  if (!coupon) return { error: 'Mã giảm giá không hợp lệ hoặc đã hết hạn.' };
  if (amount < Number(coupon.min_order_amount)) {
    return { error: 'Đơn hàng chưa đạt mức tối thiểu để sử dụng mã giảm giá.' };
  }
  const value = Number(coupon.discount_value);
  const discount = Math.round(coupon.discount_type === 'percent' ? amount * value / 100 : value);
  const cap = coupon.max_discount === null ? amount : Math.round(Number(coupon.max_discount));
  return { discount: Math.min(amount, discount, cap), code: coupon.code };
}

module.exports = { deliveryDiscount };
