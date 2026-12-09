const express = require('express');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const { randomUUID } = require('crypto');
const rateLimit = require('express-rate-limit');
const db = require('./db');
const { requireAuth } = require('./middleware/require-auth');

const router = express.Router();
const authLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 10, standardHeaders: 'draft-7', legacyHeaders: false, message: { message: 'Bạn đã thử quá nhiều lần. Vui lòng thử lại sau.' } });
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const scrypt = (password, salt, options = {}) => new Promise((resolve, reject) => {
  crypto.scrypt(password, salt, options.keyLength || 32, { N: options.N || 16384, r: options.r || 8, p: options.p || 1 }, (err, key) => err ? reject(err) : resolve(key));
});

async function hashPassword(password) {
  return bcrypt.hash(password, 12);
}

async function verifyPassword(password, storedHash) {
  if (storedHash.startsWith('$2')) return bcrypt.compare(password, storedHash); // legacy bcrypt hashes
  const parts = storedHash.split('$');
  if (parts.length !== 7 || parts[1] !== 'scrypt') return false;
  const [, , n, r, p, salt64, key64] = parts;
  const expected = Buffer.from(key64, 'base64');
  const actual = await scrypt(password, Buffer.from(salt64, 'base64'), { N: Number(n), r: Number(r), p: Number(p), keyLength: expected.length });
  return actual.length === expected.length && crypto.timingSafeEqual(actual, expected);
}

async function issueToken(user, connection = db) {
  const expiresIn = process.env.JWT_EXPIRES_IN || '1h';
  const tokenId = randomUUID();
  const token = jwt.sign(
    { sub: String(user.id), role: user.role, jti: tokenId },
    process.env.JWT_SECRET,
    { expiresIn, issuer: 'shipmatch-api', audience: 'shipmatch-app' },
  );
  const decoded = jwt.decode(token);
  await connection.execute('INSERT INTO auth_sessions (token_id, user_id, expires_at) VALUES (?, ?, FROM_UNIXTIME(?))', [tokenId, user.id, decoded.exp]);
  return { token, tokenType: 'Bearer', expiresIn, user: { id: user.id, fullName: user.full_name, email: user.email, role: user.role } };
}

router.post('/register', async (req, res, next) => {
  let connection;
  let transactionStarted = false;
  try {
    const fullName = typeof req.body.fullName === 'string' ? req.body.fullName.trim() : '';
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    const password = typeof req.body.password === 'string' ? req.body.password : '';
    const phone = typeof req.body.phone === 'string' ? req.body.phone.trim() : '';
    const application = req.body.driverApplication;
    const registerAsAdmin = req.body.registerAsAdmin === true;
    if (registerAsAdmin && application != null) {
      return res.status(400).json({ message: 'Vui lòng chọn một loại tài khoản.' });
    }
    const role = registerAsAdmin ? 'admin' : 'customer';
    const licenseNumber = typeof application?.licenseNumber === 'string'
      ? application.licenseNumber.trim() : '';
    const vehiclePlate = typeof application?.vehiclePlate === 'string'
      ? application.vehiclePlate.trim().toUpperCase() : '';
    const vehicleType = application?.vehicleType;
    if (application != null && (!licenseNumber || licenseNumber.length > 50 ||
        !vehiclePlate || vehiclePlate.length > 20 ||
        !['motorbike', 'car', 'van', 'truck', 'other'].includes(vehicleType))) {
      return res.status(400).json({ message: 'Vui lòng kiểm tra giấy phép lái xe, loại xe và biển số.' });
    }
    const addressLine = typeof req.body.addressLine === 'string' ? req.body.addressLine.trim() : '';
    const province = typeof req.body.province === 'string' ? req.body.province.trim() : '';
    const ward = typeof req.body.ward === 'string' ? req.body.ward.trim() : '';
    const addressNote = typeof req.body.addressNote === 'string' ? req.body.addressNote.trim() : '';
    const provinceCode = Number(req.body.provinceCode);
    const wardCode = Number(req.body.wardCode);
    const hasAddress = [addressLine, province, ward, addressNote].some(Boolean);
    const phonePattern = /^[+0-9() .-]{8,24}$/;
    if (!fullName || fullName.length > 120 || !emailPattern.test(email) || email.length > 254 || password.length < 8 || password.length > 72 ||
        !phonePattern.test(phone) || (hasAddress && (!addressLine || addressLine.length > 255 || !province || province.length > 100 ||
        !ward || ward.length > 100 || !Number.isSafeInteger(provinceCode) || provinceCode < 1 ||
        !Number.isSafeInteger(wardCode) || wardCode < 1 || addressNote.length > 500))) {
      return res.status(400).json({ message: 'Thông tin đăng ký không hợp lệ.' });
    }

    const passwordHash = await hashPassword(password);
    connection = await db.getConnection();
    await connection.beginTransaction();
    transactionStarted = true;
    const [result] = await connection.execute(
      'INSERT INTO users (full_name, email, password_hash, phone, role) VALUES (?, ?, ?, ?, ?)',
      [fullName, email, passwordHash, phone, role],
    );
    if (hasAddress) {
      await connection.execute(
        `INSERT INTO addresses
         (user_id, label, contact_name, contact_phone, address_line, ward, district, city, is_default, note)
         VALUES (?, 'Nhà', ?, ?, ?, ?, NULL, ?, 1, ?)` ,
        [result.insertId, fullName, phone, addressLine, ward, province, addressNote || null],
      );
    }
    if (application != null) {
      await connection.execute(
        `INSERT INTO driver_applications (user_id, license_number, vehicle_type, vehicle_plate, status)
         VALUES (?, ?, ?, ?, 'pending')`,
        [result.insertId, licenseNumber, vehicleType, vehiclePlate],
      );
    }
    const session = await issueToken({ id: result.insertId, full_name: fullName, email, role }, connection);
    await connection.commit();
    transactionStarted = false;
    return res.status(201).json({ ...session, user: { ...session.user, phone } });
  } catch (error) {
    if (connection && transactionStarted) {
      try { await connection.rollback(); } catch (rollbackError) { console.error('Registration rollback failed:', rollbackError); }
    }
    if (error.code === 'ER_DUP_ENTRY') return res.status(409).json({ message: 'Email này đã được đăng ký.' });
    return next(error);
  } finally {
    if (connection) connection.release();
  }
});

router.post('/login', authLimiter, async (req, res, next) => {
  try {
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    const password = typeof req.body.password === 'string' ? req.body.password : '';
    if (!email || !emailPattern.test(email) || !password || password.length > 72) {
      return res.status(400).json({ message: 'Email hoặc mật khẩu không hợp lệ.' });
    }

    const [rows] = await db.execute(
      'SELECT id, full_name, email, password_hash, role, status FROM users WHERE email = ? LIMIT 1',
      [email],
    );
    const user = rows[0];
    if (!user || !(await verifyPassword(password, user.password_hash))) {
      return res.status(401).json({ message: 'Email hoặc mật khẩu không chính xác.' });
    }
    if (user.status !== 'active') return res.status(403).json({ message: 'Tài khoản đã bị vô hiệu hóa.' });
    return res.json(await issueToken(user));
  } catch (error) {
    return next(error);
  }
});

// Users may edit their own contact/address fields. Role, status and email are intentionally immutable here.
router.patch('/profile', requireAuth, async (req, res, next) => {
  const fullName = typeof req.body.fullName === 'string' ? req.body.fullName.trim() : '';
  const phone = typeof req.body.phone === 'string' ? req.body.phone.trim() : '';
  const addressLine = typeof req.body.addressLine === 'string' ? req.body.addressLine.trim() : '';
  const ward = typeof req.body.ward === 'string' ? req.body.ward.trim() : '';
  const city = typeof req.body.city === 'string' ? req.body.city.trim() : '';
  const note = typeof req.body.note === 'string' ? req.body.note.trim() : '';
  if (!fullName || fullName.length > 120 || !/^[+0-9() .-]{8,24}$/.test(phone) ||
      !addressLine || addressLine.length > 255 || ward.length > 100 || !city || city.length > 100 || note.length > 500) {
    return res.status(400).json({ message: 'Thông tin hồ sơ hoặc địa chỉ không hợp lệ.' });
  }

  let connection;
  try {
    connection = await db.getConnection();
    await connection.beginTransaction();
    await connection.execute('UPDATE users SET full_name = ? WHERE id = ?', [fullName, req.auth.sub]);
    const [addresses] = await connection.execute(
      'SELECT id FROM addresses WHERE user_id = ? AND is_default = 1 ORDER BY id LIMIT 1 FOR UPDATE',
      [req.auth.sub],
    );
    if (addresses[0]) {
      await connection.execute(
        'UPDATE addresses SET contact_name = ?, contact_phone = ?, address_line = ?, ward = ?, city = ?, note = ? WHERE id = ?',
        [fullName, phone, addressLine, ward || null, city, note || null, addresses[0].id],
      );
    } else {
      await connection.execute(
        `INSERT INTO addresses (user_id, label, contact_name, contact_phone, address_line, ward, city, note, is_default)
         VALUES (?, 'Nhà', ?, ?, ?, ?, ?, ?, 1)`,
        [req.auth.sub, fullName, phone, addressLine, ward || null, city, note || null],
      );
    }
    await connection.commit();
    const [rows] = await db.execute(
      `SELECT u.id, u.full_name AS fullName, u.email, u.role,
              COALESCE(a.contact_phone, u.phone) AS phone, a.address_line AS addressLine, a.ward, a.city, a.note
       FROM users u LEFT JOIN addresses a ON a.user_id = u.id AND a.is_default = 1
       WHERE u.id = ? AND u.status = 'active' ORDER BY a.id LIMIT 1`,
      [req.auth.sub],
    );
    if (!rows[0]) return res.status(404).json({ message: 'Không tìm thấy tài khoản.' });
    return res.json({ user: rows[0] });
  } catch (error) {
    if (connection) {
      try { await connection.rollback(); } catch (rollbackError) { console.error('Profile rollback failed:', rollbackError); }
    }
    return next(error);
  } finally {
    if (connection) connection.release();
  }
});

// Change password - requires current password verification
router.post('/change-password', requireAuth, authLimiter, async (req, res, next) => {
  try {
    const currentPassword = typeof req.body.currentPassword === 'string' ? req.body.currentPassword : '';
    const newPassword = typeof req.body.newPassword === 'string' ? req.body.newPassword : '';
    
    // Validation
    if (!currentPassword || currentPassword.length > 72 || newPassword.length < 8 || newPassword.length > 72) {
      return res.status(400).json({ message: 'Mật khẩu không hợp lệ.' });
    }
    
    // Password strength check: must have uppercase, lowercase, digit, special char
    const passwordRegex = /^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$/;
    if (!passwordRegex.test(newPassword)) {
      return res.status(400).json({ 
        message: 'Mật khẩu mới phải chứa chữ hoa, chữ thường, chữ số và ký tự đặc biệt.' 
      });
    }

    // Get current password hash
    const [rows] = await db.execute(
      'SELECT password_hash FROM users WHERE id = ? AND status = ? LIMIT 1',
      [req.auth.sub, 'active']
    );
    
    if (!rows[0]) return res.status(401).json({ message: 'Tài khoản không khả dụng.' });
    
    // Verify current password
    const isValid = await verifyPassword(currentPassword, rows[0].password_hash);
    if (!isValid) {
      return res.status(401).json({ message: 'Mật khẩu hiện tại không chính xác.' });
    }

    // Hash new password
    const newPasswordHash = await hashPassword(newPassword);
    
    // Update password
    await db.execute(
      'UPDATE users SET password_hash = ?, updated_at = NOW() WHERE id = ?',
      [newPasswordHash, req.auth.sub]
    );
    await db.execute('UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = ? AND revoked_at IS NULL', [req.auth.sub]);

    return res.json({ message: 'Đổi mật khẩu thành công. Vui lòng đăng nhập lại.' });
  } catch (error) {
    return next(error);
  }
});

// Forgot password - send reset link (email sending in production)
router.post('/forgot-password', authLimiter, async (req, res, next) => {
  try {
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    
    if (!email || !emailPattern.test(email)) {
      return res.status(400).json({ message: 'Email không hợp lệ.' });
    }

    // Check if user exists
    const [rows] = await db.execute(
      'SELECT id, email FROM users WHERE email = ? LIMIT 1',
      [email]
    );

    // For security, always return success (prevent email enumeration)
    if (!rows[0]) {
      return res.json({ message: 'Nếu email tồn tại, bạn sẽ nhận được hướng dẫn đặt lại mật khẩu.' });
    }

    // Generate reset token (valid for 1 hour)
    const resetToken = crypto.randomBytes(32).toString('hex');
    const resetTokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');
    const expiresAt = new Date(Date.now() + 60 * 60 * 1000); // 1 hour

    // Store reset token in database
    await db.execute(
      `INSERT INTO password_resets (user_id, token_hash, expires_at, created_at) 
       VALUES (?, ?, ?, NOW())
       ON DUPLICATE KEY UPDATE token_hash = ?, expires_at = ?, created_at = NOW()`,
      [rows[0].id, resetTokenHash, expiresAt, resetTokenHash, expiresAt]
    );

    // In production, send email with reset link:
    // const resetLink = `${process.env.CLIENT_ORIGIN}/auth/reset-password?token=${resetToken}`;
    // await sendEmail(email, 'Password Reset', `Click here to reset: ${resetLink}`);

    const response = { message: 'Nếu email tồn tại, bạn sẽ nhận được hướng dẫn đặt lại mật khẩu.' };
    if (process.env.PASSWORD_RESET_DEV_RETURN_TOKEN === 'true' && process.env.NODE_ENV !== 'production') response.developmentToken = resetToken;
    return res.json(response);
  } catch (error) {
    return next(error);
  }
});

// Reset password with token
router.post('/reset-password', authLimiter, async (req, res, next) => {
  try {
    const token = typeof req.body.token === 'string' ? req.body.token.trim() : '';
    const newPassword = typeof req.body.newPassword === 'string' ? req.body.newPassword : '';

    if (!token || !newPassword) {
      return res.status(400).json({ message: 'Token hoặc mật khẩu không hợp lệ.' });
    }

    // Password strength check
    const passwordRegex = /^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$/;
    if (!passwordRegex.test(newPassword)) {
      return res.status(400).json({ 
        message: 'Mật khẩu mới phải chứa chữ hoa, chữ thường, chữ số và ký tự đặc biệt.' 
      });
    }

    // Verify reset token
    const resetTokenHash = crypto.createHash('sha256').update(token).digest('hex');
    const [resetRows] = await db.execute(
      `SELECT user_id FROM password_resets 
       WHERE token_hash = ? AND expires_at > NOW() LIMIT 1`,
      [resetTokenHash]
    );

    if (!resetRows[0]) {
      return res.status(400).json({ message: 'Token không hợp lệ hoặc đã hết hạn.' });
    }

    // Hash new password and update user
    const newPasswordHash = await hashPassword(newPassword);
    
    let connection;
    try {
      connection = await db.getConnection();
      await connection.beginTransaction();

      // Update password
      await connection.execute(
        'UPDATE users SET password_hash = ?, updated_at = NOW() WHERE id = ?',
        [newPasswordHash, resetRows[0].user_id]
      );

      // Delete used reset token
      await connection.execute(
        'DELETE FROM password_resets WHERE user_id = ?',
        [resetRows[0].user_id]
      );
      await connection.execute('UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = ? AND revoked_at IS NULL', [resetRows[0].user_id]);

      await connection.commit();
    } finally {
      if (connection) connection.release();
    }

    return res.json({ message: 'Đặt lại mật khẩu thành công. Vui lòng đăng nhập với mật khẩu mới.' });
  } catch (error) {
    return next(error);
  }
});

// Logout - client-side operation, but can be used for token blacklist (future enhancement)
router.get('/sessions', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await db.execute('SELECT id, created_at AS createdAt, expires_at AS expiresAt, last_used_at AS lastUsedAt FROM auth_sessions WHERE user_id = ? AND revoked_at IS NULL AND expires_at > NOW() ORDER BY created_at DESC', [req.auth.sub]);
    return res.json({ sessions: rows, currentSessionId: req.auth.jti });
  } catch (error) { return next(error); }
});

router.delete('/sessions/:id', requireAuth, async (req, res, next) => {
  try {
    const [result] = await db.execute('UPDATE auth_sessions SET revoked_at = NOW() WHERE id = ? AND user_id = ? AND revoked_at IS NULL', [req.params.id, req.auth.sub]);
    if (!result.affectedRows) return res.status(404).json({ message: 'Không tìm thấy phiên đăng nhập.' });
    return res.json({ message: 'Đã kết thúc phiên đăng nhập.' });
  } catch (error) { return next(error); }
});

router.post('/logout-others', requireAuth, async (req, res, next) => {
  try {
    const [result] = await db.execute('UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = ? AND token_id <> ? AND revoked_at IS NULL', [req.auth.sub, req.auth.jti]);
    return res.json({ message: 'Đã kết thúc các phiên khác.', revokedCount: result.affectedRows });
  } catch (error) { return next(error); }
});

router.post('/logout', requireAuth, async (req, res, next) => {
  try {
    await db.execute('UPDATE auth_sessions SET revoked_at = NOW() WHERE token_id = ? AND user_id = ? AND revoked_at IS NULL', [req.auth.jti, req.auth.sub]);
  return res.json({ message: 'Đã đăng xuất thành công.' });
  } catch (error) { return next(error); }
});

module.exports = router;
