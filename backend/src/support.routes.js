const express = require('express');
const db = require('./db');
const { requireAuth } = require('./middleware/require-auth');
const { requireAdmin } = require('./middleware/authorize');
const { createNotification } = require('./services/notifications');

const router = express.Router();
router.use(requireAuth);

let supportTableReady = null;
function ensureSupportTable() {
  if (!supportTableReady) {
    supportTableReady = db.execute(`
      CREATE TABLE IF NOT EXISTS support_messages (
        id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        user_id BIGINT UNSIGNED NOT NULL,
        sender_user_id BIGINT UNSIGNED NOT NULL,
        sender_role VARCHAR(30) NOT NULL,
        message TEXT NOT NULL,
        is_read_by_user TINYINT(1) NOT NULL DEFAULT 0,
        is_read_by_admin TINYINT(1) NOT NULL DEFAULT 0,
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_support_user_time (user_id, created_at),
        INDEX idx_support_admin_unread (is_read_by_admin, created_at)
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    `).catch((err) => {
      supportTableReady = null;
      throw err;
    });
  }
  return supportTableReady;
}

// ── 3 tác nhân (Khách hàng, Người bán hàng, Shipper) ─────────────────────────
router.get('/my-messages', async (req, res, next) => {
  try {
    await ensureSupportTable();
    if (req.query.markRead === '1' || req.query.markRead === 'true') {
      await db.execute(
        'UPDATE support_messages SET is_read_by_user = 1 WHERE user_id = ? AND is_read_by_user = 0',
        [req.auth.sub],
      );
    }
    const [rows] = await db.execute(
      `SELECT m.id, m.user_id AS userId, m.sender_user_id AS senderUserId,
              m.sender_role AS senderRole, m.message,
              m.is_read_by_user AS isReadByUser,
              m.created_at AS createdAt,
              u.full_name AS senderName
       FROM support_messages m
       LEFT JOIN users u ON u.id = m.sender_user_id
       WHERE m.user_id = ?
       ORDER BY m.created_at ASC, m.id ASC
       LIMIT 200`,
      [req.auth.sub],
    );
    const [[unreadRow]] = await db.execute(
      "SELECT COUNT(*) AS unreadCount FROM support_messages WHERE user_id = ? AND sender_role = 'admin' AND is_read_by_user = 0",
      [req.auth.sub],
    );
    return res.json({
      messages: rows,
      unreadCount: Number(unreadRow?.unreadCount || 0),
    });
  } catch (error) {
    return next(error);
  }
});

router.post('/my-messages', async (req, res, next) => {
  if (req.auth.role === 'admin') {
    return res.status(403).json({ message: 'Quản trị viên vui lòng trả lời trong mục CSKH Admin.' });
  }
  const text = typeof req.body?.message === 'string' ? req.body.message.trim() : '';
  if (!text || text.length > 1000) {
    return res.status(400).json({ message: 'Nội dung tin nhắn không hợp lệ (1–1000 ký tự).' });
  }
  try {
    await ensureSupportTable();
    const [result] = await db.execute(
      `INSERT INTO support_messages
        (user_id, sender_user_id, sender_role, message, is_read_by_user, is_read_by_admin)
       VALUES (?, ?, ?, ?, 1, 0)`,
      [req.auth.sub, req.auth.sub, req.auth.role, text],
    );
    return res.status(201).json({
      message: {
        id: result.insertId,
        userId: req.auth.sub,
        senderUserId: req.auth.sub,
        senderRole: req.auth.role,
        message: text,
        createdAt: new Date().toISOString(),
      },
    });
  } catch (error) {
    return next(error);
  }
});

// ── Admin CSKH Inbox ─────────────────────────────────────────────────────────
router.get('/admin/threads', requireAdmin, async (_req, res, next) => {
  try {
    await ensureSupportTable();
    const [threads] = await db.execute(
      `SELECT u.id AS userId, u.full_name AS fullName, u.email, u.phone, u.role,
              (SELECT m2.message FROM support_messages m2
               WHERE m2.user_id = u.id ORDER BY m2.created_at DESC, m2.id DESC LIMIT 1) AS lastMessage,
              (SELECT m2.sender_role FROM support_messages m2
               WHERE m2.user_id = u.id ORDER BY m2.created_at DESC, m2.id DESC LIMIT 1) AS lastSenderRole,
              MAX(m.created_at) AS lastAt,
              SUM(CASE WHEN m.sender_role <> 'admin' AND m.is_read_by_admin = 0 THEN 1 ELSE 0 END) AS unreadCount,
              COUNT(m.id) AS totalMessages
       FROM support_messages m
       JOIN users u ON u.id = m.user_id
       GROUP BY u.id, u.full_name, u.email, u.phone, u.role
       ORDER BY unreadCount DESC, lastAt DESC
       LIMIT 200`,
    );
    return res.json({
      threads: threads.map((t) => ({
        ...t,
        unreadCount: Number(t.unreadCount || 0),
        totalMessages: Number(t.totalMessages || 0),
      })),
    });
  } catch (error) {
    return next(error);
  }
});

router.get('/admin/threads/:userId/messages', requireAdmin, async (req, res, next) => {
  const userId = Number(req.params.userId);
  if (!Number.isSafeInteger(userId) || userId <= 0) {
    return res.status(400).json({ message: 'ID người dùng không hợp lệ.' });
  }
  try {
    await ensureSupportTable();
    await db.execute(
      "UPDATE support_messages SET is_read_by_admin = 1 WHERE user_id = ? AND sender_role <> 'admin' AND is_read_by_admin = 0",
      [userId],
    );
    const [[user]] = await db.execute(
      'SELECT id, full_name AS fullName, email, phone, role FROM users WHERE id = ? LIMIT 1',
      [userId],
    );
    if (!user) return res.status(404).json({ message: 'Không tìm thấy người dùng.' });
    const [messages] = await db.execute(
      `SELECT m.id, m.user_id AS userId, m.sender_user_id AS senderUserId,
              m.sender_role AS senderRole, m.message,
              m.created_at AS createdAt,
              u.full_name AS senderName
       FROM support_messages m
       LEFT JOIN users u ON u.id = m.sender_user_id
       WHERE m.user_id = ?
       ORDER BY m.created_at ASC, m.id ASC
       LIMIT 300`,
      [userId],
    );
    return res.json({ user, messages });
  } catch (error) {
    return next(error);
  }
});

router.post('/admin/threads/:userId/messages', requireAdmin, async (req, res, next) => {
  const userId = Number(req.params.userId);
  const text = typeof req.body?.message === 'string' ? req.body.message.trim() : '';
  if (!Number.isSafeInteger(userId) || userId <= 0 || !text || text.length > 1000) {
    return res.status(400).json({ message: 'Dữ liệu phản hồi không hợp lệ (1–1000 ký tự).' });
  }
  try {
    await ensureSupportTable();
    const [[user]] = await db.execute('SELECT id, role FROM users WHERE id = ? LIMIT 1', [userId]);
    if (!user) return res.status(404).json({ message: 'Không tìm thấy người dùng.' });
    const [result] = await db.execute(
      `INSERT INTO support_messages
        (user_id, sender_user_id, sender_role, message, is_read_by_user, is_read_by_admin)
       VALUES (?, ?, 'admin', ?, 0, 1)`,
      [userId, req.auth.sub, text],
    );
    await createNotification({
      userId,
      role: user.role,
      type: 'info',
      title: 'CSKH vừa phản hồi tin nhắn của bạn',
      body: text.slice(0, 140),
    });
    return res.status(201).json({
      message: {
        id: result.insertId,
        userId,
        senderUserId: req.auth.sub,
        senderRole: 'admin',
        message: text,
        createdAt: new Date().toISOString(),
      },
    });
  } catch (error) {
    return next(error);
  }
});

module.exports = router;
