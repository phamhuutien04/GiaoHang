const express = require('express');
const db = require('./db');
const { requireAuth } = require('./middleware/require-auth');
const { ensureNotificationTable } = require('./services/notifications');

const router = express.Router();
router.use(requireAuth);

router.get('/', async (req, res, next) => {
  try {
    await ensureNotificationTable();
    const [rows] = await db.execute(
      `SELECT id, type, title, body, order_id AS orderId,
              is_read AS isRead, created_at AS createdAt
       FROM user_notifications
       WHERE user_id = ?
       ORDER BY created_at DESC, id DESC
       LIMIT 50`,
      [req.auth.sub],
    );
    const [[countRow]] = await db.execute(
      'SELECT COUNT(*) AS unreadCount FROM user_notifications WHERE user_id = ? AND is_read = 0',
      [req.auth.sub],
    );
    return res.json({
      notifications: rows.map((r) => ({ ...r, isRead: r.isRead === 1 || r.isRead === true })),
      unreadCount: Number(countRow?.unreadCount || 0),
    });
  } catch (error) {
    return next(error);
  }
});

router.patch('/:id/read', async (req, res, next) => {
  try {
    await ensureNotificationTable();
    await db.execute(
      'UPDATE user_notifications SET is_read = 1 WHERE id = ? AND user_id = ?',
      [req.params.id, req.auth.sub],
    );
    return res.json({ ok: true });
  } catch (error) {
    return next(error);
  }
});

router.post('/read-all', async (req, res, next) => {
  try {
    await ensureNotificationTable();
    await db.execute(
      'UPDATE user_notifications SET is_read = 1 WHERE user_id = ? AND is_read = 0',
      [req.auth.sub],
    );
    return res.json({ ok: true });
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
