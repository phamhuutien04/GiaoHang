const db = require('../db');

let notifTableReady = null;
function ensureNotificationTable() {
  if (!notifTableReady) {
    notifTableReady = db.execute(`
      CREATE TABLE IF NOT EXISTS user_notifications (
        id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        user_id BIGINT UNSIGNED NOT NULL,
        role VARCHAR(30) NULL,
        type VARCHAR(40) NOT NULL DEFAULT 'info',
        title VARCHAR(180) NOT NULL,
        body VARCHAR(500) NOT NULL,
        order_id BIGINT UNSIGNED NULL,
        is_read TINYINT(1) NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_user_notif_lookup (user_id, is_read, created_at)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    `).catch((err) => {
      notifTableReady = null;
      throw err;
    });
  }
  return notifTableReady;
}

async function createNotification({ userId, role = null, type = 'info', title, body, orderId = null }) {
  const uid = Number(userId);
  if (!Number.isSafeInteger(uid) || uid <= 0 || !title || !body) return;
  try {
    await ensureNotificationTable();
    await db.execute(
      `INSERT INTO user_notifications (user_id, role, type, title, body, order_id)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [
        uid,
        role ? String(role).slice(0, 30) : null,
        String(type || 'info').slice(0, 40),
        String(title).slice(0, 180),
        String(body).slice(0, 500),
        orderId != null && Number.isSafeInteger(Number(orderId)) ? Number(orderId) : null,
      ],
    );
  } catch (err) {
    console.error('createNotification failed:', err.message);
  }
}

async function notifyBusinessOwner(businessId, payload) {
  const bid = Number(businessId);
  if (!Number.isSafeInteger(bid) || bid <= 0) return;
  try {
    const [[biz]] = await db.execute(
      'SELECT owner_user_id FROM businesses WHERE id = ? LIMIT 1',
      [bid],
    );
    if (biz?.owner_user_id) {
      await createNotification({
        ...payload,
        userId: biz.owner_user_id,
        role: 'business',
      });
    }
  } catch (err) {
    console.error('notifyBusinessOwner failed:', err.message);
  }
}

module.exports = {
  ensureNotificationTable,
  createNotification,
  notifyBusinessOwner,
};
