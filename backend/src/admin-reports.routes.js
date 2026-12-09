const express = require('express');
const db = require('./db');

const router = express.Router();
const orderStatus = 'COALESCE(o.current_status, o.status)';
const orders = 'orders o JOIN users u ON u.id=o.customer_user_id LEFT JOIN users d ON d.id=o.assigned_driver_user_id';
const datasets = {
  orders: {
    from: orders, key: 'o.id', created: 'o.created_at', status: orderStatus,
    search: ['o.order_code', 'u.full_name', 'd.full_name', 'o.pickup_address', 'o.delivery_address'],
    columns: `o.id, o.order_code AS code, u.full_name AS customer, d.full_name AS driver,
      ${orderStatus} AS status, o.delivery_fee AS fee, o.cod_amount AS cod, o.created_at AS createdAt`,
  },
  users: {
    from: 'users u', key: 'u.id', created: 'u.created_at', status: 'u.status',
    search: ['u.full_name', 'u.email', 'u.phone', 'u.role'],
    columns: 'u.id, u.full_name AS fullName, u.email, u.phone, u.role, u.status, u.created_at AS createdAt',
  },
  payments: {
    from: 'payments p JOIN orders o ON o.id=p.order_id', key: 'p.id', created: 'p.created_at', status: 'p.status',
    search: ['o.order_code', 'p.transaction_ref', 'p.method'],
    columns: 'p.id, o.order_code AS code, p.transaction_ref AS reference, p.amount, p.method, p.status, p.paid_at AS paidAt, p.created_at AS createdAt',
  },
  wallets: {
    from: 'wallets w JOIN users u ON u.id=w.user_id', key: 'w.id', created: 'w.created_at', status: 'w.status',
    search: ['u.full_name', 'u.email'],
    columns: 'w.id, u.full_name AS fullName, u.email, w.balance, w.status, w.created_at AS createdAt',
  },
  transactions: {
    from: 'wallet_transactions t JOIN wallets w ON w.id=t.wallet_id JOIN users u ON u.id=w.user_id',
    key: 't.id', created: 't.created_at', status: 't.status',
    search: ['u.full_name', 'u.email', 't.transaction_type', 't.description'],
    columns: `t.id, u.full_name AS fullName, t.transaction_type AS method, t.amount,
      t.balance_before AS balanceBefore, t.balance_after AS balanceAfter, t.description, t.status, t.created_at AS createdAt`,
  },
  vnpay: {
    from: 'vnpay_transactions t JOIN users u ON u.id=t.user_id', key: 't.id', created: 't.created_at', status: 't.status',
    search: ['u.full_name', 'u.email', 't.txn_ref', 't.bank_code'],
    columns: `t.id, u.full_name AS fullName, t.txn_ref AS reference, t.bank_code AS bank,
      t.amount, t.status, t.pay_date AS paidAt, t.created_at AS createdAt`,
  },
  reviews: {
    from: 'reviews r JOIN orders o ON o.id=r.order_id JOIN users u ON u.id=r.reviewer_user_id JOIN users d ON d.id=r.reviewed_user_id',
    key: 'r.id', created: 'r.created_at', status: 'r.rating',
    search: ['o.order_code', 'u.full_name', 'd.full_name', 'r.comment'],
    columns: 'r.id, o.order_code AS code, u.full_name AS customer, d.full_name AS reviewed, r.rating, r.comment, r.created_at AS createdAt',
  },
};

async function rows(sql, params = []) {
  const [result] = await db.execute(sql, params);
  return result;
}

router.get('/overview', async (req, res, next) => {
  const days = Number(req.query.days ?? 30);
  if (![7, 30, 90].includes(days)) return res.status(400).json({ message: 'Khoảng thời gian không hợp lệ.' });
  const end = new Date(Date.now() + 7 * 3600000).toISOString().slice(0, 10);
  const startTime = Date.parse(end) / 1000 - (days - 1) * 86400 - 7 * 3600;
  const day = column => `DATE_FORMAT(TIMESTAMPADD(SECOND, UNIX_TIMESTAMP(${column}) + 25200,
    '1970-01-01 00:00:00'), '%Y-%m-%d')`;
  try {
    const [ordersByStatus, orderDays, userDays, roles, totals, recent, paymentDays, walletTotals] = await Promise.all([
      rows(`SELECT ${orderStatus} AS label, COUNT(*) AS total
        FROM orders o WHERE o.created_at >= FROM_UNIXTIME(?) GROUP BY 1`, [startTime]),
      rows(`SELECT ${day('created_at')} AS day, COUNT(*) AS total
        FROM orders WHERE created_at >= FROM_UNIXTIME(?) GROUP BY 1 ORDER BY 1`, [startTime]),
      rows(`SELECT ${day('created_at')} AS day, COUNT(*) AS total
        FROM users WHERE created_at >= FROM_UNIXTIME(?) GROUP BY 1 ORDER BY 1`, [startTime]),
      rows('SELECT role AS label, COUNT(*) AS total FROM users GROUP BY role'),
      rows(`SELECT (SELECT COUNT(*) FROM orders) AS orders, (SELECT COUNT(*) FROM users) AS users,
        (SELECT COUNT(*) FROM driver_applications WHERE status='pending') AS applications,
        (SELECT COUNT(*) FROM vehicles WHERE review_status='pending') AS vehicles,
        (SELECT COUNT(*) FROM businesses) AS businesses,
        (SELECT COUNT(*) FROM driver_profiles WHERE approval_status='approved' AND is_available=1) AS availableDrivers,
        (SELECT COALESCE(SUM(delivery_fee), 0) FROM orders o WHERE ${orderStatus}='delivered'
          AND delivered_at >= FROM_UNIXTIME(?)) AS deliveredFees,
        (SELECT COALESCE(SUM(amount), 0) FROM payments WHERE status='completed'
          AND paid_at >= FROM_UNIXTIME(?)) AS completedPayments,
        (SELECT COUNT(*) FROM reviews) AS reviews,
        (SELECT COUNT(*) FROM payments) AS payments,
        (SELECT COUNT(*) FROM vehicles) AS allVehicles,
        (SELECT COUNT(*) FROM driver_applications) AS allApplications,
        (SELECT COUNT(*) FROM prohibited_goods) AS prohibitedGoods,
        (SELECT COUNT(*) FROM discount_codes) AS discounts,
        (SELECT COUNT(*) FROM service_pricing) AS services`, [startTime, startTime]),
      rows(`SELECT ${datasets.orders.columns} FROM ${orders} ORDER BY o.created_at DESC, o.id DESC LIMIT 6`),
      rows(`SELECT ${day('paid_at')} AS day, SUM(amount) AS total
        FROM payments WHERE status='completed' AND paid_at >= FROM_UNIXTIME(?)
        GROUP BY 1 ORDER BY 1`, [startTime]),
      rows(`SELECT (SELECT COUNT(*) FROM wallets) AS wallets,
        (SELECT COUNT(*) FROM wallet_transactions) AS transactions,
        (SELECT COUNT(*) FROM vnpay_transactions) AS vnpay`).catch(error => {
        if (error.code === 'ER_NO_SUCH_TABLE') return [];
        throw error;
      }),
    ]);
    res.json({ days, end, totals: { ...totals[0], ...walletTotals[0] }, ordersByStatus, orderDays, userDays, roles, recent, paymentDays });
  } catch (error) {
    next(error);
  }
});

router.get('/records/:dataset', async (req, res, next) => {
  const key = req.params.dataset;
  if (!Object.hasOwn(datasets, key)) return res.sendStatus(404);
  const dataset = datasets[key];
  const page = Number(req.query.page ?? 1);
  if (!Number.isSafeInteger(page) || page < 1 || page > 10000000) {
    return res.status(400).json({ message: 'Trang không hợp lệ.' });
  }
  const query = typeof req.query.q === 'string' ? req.query.q.trim().slice(0, 150) : '';
  const status = typeof req.query.status === 'string' ? req.query.status.slice(0, 40) : '';
  const filters = [];
  const params = [];
  if (query) {
    filters.push(`(${dataset.search.map(column => `LOCATE(?, ${column}) > 0`).join(' OR ')})`);
    params.push(...dataset.search.map(() => query));
  }
  if (status) {
    filters.push(`${dataset.status} = ?`);
    params.push(status);
  }
  const where = filters.length ? ` WHERE ${filters.join(' AND ')}` : '';
  const size = 25;
  try {
    const [records, [count], statuses] = await Promise.all([
      rows(`SELECT ${dataset.columns} FROM ${dataset.from}${where}
        ORDER BY ${dataset.created} DESC, ${dataset.key} DESC LIMIT ? OFFSET ?`, [...params, size, (page - 1) * size]),
      rows(`SELECT COUNT(*) AS total FROM ${dataset.from}${where}`, params),
      rows(`SELECT DISTINCT ${dataset.status} AS value FROM ${dataset.from} ORDER BY 1`),
    ]);
    res.json({ records, total: Number(count.total), size, statuses: statuses.map(row => String(row.value)) });
  } catch (error) {
    next(error);
  }
});

router.get('/orders/:id', async (req, res, next) => {
  try {
    const [order] = await rows(`SELECT ${datasets.orders.columns}, o.pickup_contact_name AS pickupName,
      o.pickup_contact_phone AS pickupPhone, o.pickup_address AS pickupAddress,
      o.delivery_contact_name AS deliveryName, o.delivery_contact_phone AS deliveryPhone,
      o.delivery_address AS deliveryAddress, o.package_description AS description,
      o.package_weight_kg AS weight, o.notes, o.delivered_at AS deliveredAt
      FROM ${orders} WHERE o.id=?`, [req.params.id]);
    if (!order) return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    const [history, items] = await Promise.all([
      rows(`SELECT to_status AS status, COALESCE(notes, reason) AS description, created_at AS createdAt
        FROM order_status_transitions WHERE order_id=?
        UNION ALL SELECT h.new_status, h.note, h.created_at FROM order_status_history h
        WHERE h.order_id=? AND NOT EXISTS (SELECT 1 FROM order_status_transitions WHERE order_id=h.order_id)
        ORDER BY createdAt DESC`, [order.id, order.id]),
      rows('SELECT description, quantity, unit_weight_kg AS weight, unit_value AS amount FROM order_items WHERE order_id=? ORDER BY id', [order.id]),
    ]);
    res.json({ order, history, items });
  } catch (error) {
    next(error);
  }
});

router.get('/businesses/:id', async (req, res, next) => {
  try {
    const employees = await rows(`SELECT e.id, u.full_name AS fullName, u.email,
      e.permission_level AS permissionLevel, e.status, e.created_at AS createdAt
      FROM business_employees e JOIN users u ON u.id=e.user_id
      WHERE e.business_id=? ORDER BY e.created_at DESC, e.id DESC`, [req.params.id]);
    res.json({ employees });
  } catch (error) {
    next(error);
  }
});

module.exports = router;
