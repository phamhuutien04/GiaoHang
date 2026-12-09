const express = require('express');
const router = express.Router();
const { OAuth2Client } = require('google-auth-library');
const db = require('./db');
const jwt = require('jsonwebtoken');
const { randomUUID } = require('crypto');
const { withAdminLock } = require('./services/admin-totp');

// ══════════════════════════════════════════════════════════════════════════════
// GOOGLE OAUTH CONFIG
// ══════════════════════════════════════════════════════════════════════════════
const GOOGLE_CLIENT_ID = process.env.GOOGLE_CLIENT_ID;
const GOOGLE_CLIENT_SECRET = process.env.GOOGLE_CLIENT_SECRET;
const GOOGLE_CALLBACK_URL = process.env.GOOGLE_CALLBACK_URL || 'http://localhost:5000/api/auth/google/callback';

const googleClient = new OAuth2Client(
  GOOGLE_CLIENT_ID,
  GOOGLE_CLIENT_SECRET,
  GOOGLE_CALLBACK_URL
);

// ══════════════════════════════════════════════════════════════════════════════
// HELPER: Issue JWT Token
// ══════════════════════════════════════════════════════════════════════════════
async function issueToken(user, connection = db) {
  const expiresIn = process.env.JWT_EXPIRES_IN || '7d';
  const tokenId = randomUUID();
  const token = jwt.sign(
    { sub: String(user.id), role: user.role, jti: tokenId },
    process.env.JWT_SECRET,
    { expiresIn, issuer: 'shipmatch-api', audience: 'shipmatch-app' }
  );
  const decoded = jwt.decode(token);
  await connection.execute(
    'INSERT INTO auth_sessions (token_id, user_id, expires_at) VALUES (?, ?, FROM_UNIXTIME(?))',
    [tokenId, user.id, decoded.exp]
  );
  return {
    token,
    tokenType: 'Bearer',
    expiresIn,
    user: {
      id: user.id,
      fullName: user.full_name,
      email: user.email,
      role: user.role,
    },
  };
}
function googleSession(user) {
  if (user.role !== 'admin') return issueToken(user);
  return withAdminLock(user.id, (connection, current, factor) =>
    factor?.secret_encrypted
      ? { status: 403, message: 'Tài khoản đã bật Authenticator. Hãy đăng nhập bằng email, mật khẩu và mã xác thực.' }
      : issueToken(current, connection));
}


// ══════════════════════════════════════════════════════════════════════════════
// POST /api/auth/google - Login with Google (Frontend sends ID token)
// ══════════════════════════════════════════════════════════════════════════════
router.post('/google', async (req, res) => {
  try {
    const { idToken } = req.body;

    if (!idToken) {
      return res.status(400).json({ error: 'Missing ID token' });
    }

    // Verify Google ID token
    const ticket = await googleClient.verifyIdToken({
      idToken,
      audience: GOOGLE_CLIENT_ID,
    });

    const payload = ticket.getPayload();
    const googleId = payload.sub;
    const email = payload.email;
    const name = payload.name;
    const picture = payload.picture;

    // Check if google_auth exists
    const [googleAuths] = await db.query(
      'SELECT user_id FROM google_auth WHERE google_id = ?',
      [googleId]
    );

    let userId;

    if (googleAuths.length > 0) {
      // User đã đăng ký Google trước đó
      userId = googleAuths[0].user_id;

      // Update google_auth
      await db.query(
        `UPDATE google_auth 
         SET email = ?, name = ?, picture = ?, updated_at = CURRENT_TIMESTAMP 
         WHERE google_id = ?`,
        [email, name, picture, googleId]
      );
    } else {
      // Check if email exists in users
      const [users] = await db.query('SELECT id, role FROM users WHERE email = ?', [email]);

      if (users.length > 0) {
        // Email đã tồn tại - Link Google account
        userId = users[0].id;

        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture) 
           VALUES (?, ?, ?, ?, ?)`,
          [userId, googleId, email, name, picture]
        );
      } else {
        // Tạo user mới
        const [userResult] = await db.query(
          `INSERT INTO users (full_name, email, password_hash, role, status) 
           VALUES (?, ?, '', 'customer', 'active')`,
          [name, email]
        );

        userId = userResult.insertId;

        // Tạo google_auth
        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture) 
           VALUES (?, ?, ?, ?, ?)`,
          [userId, googleId, email, name, picture]
        );

        // Wallet sẽ được tạo tự động bởi trigger
      }
    }

    // Get user info
    const [users] = await db.query(
      'SELECT id, full_name, email, role FROM users WHERE id = ?',
      [userId]
    );

    if (users.length === 0) {
      return res.status(404).json({ error: 'User not found' });
    }

    const user = users[0];

    // Issue JWT token
    const authResponse = await googleSession(user);
    if (authResponse.status) return res.status(authResponse.status).json({ message: authResponse.message });

    res.json(authResponse);
  } catch (err) {
    console.error('Google auth error:', err);
    res.status(500).json({ error: 'Đăng nhập Google thất bại' });
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/auth/google/url - Get Google OAuth URL (Alternative flow)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/url', (req, res) => {
  const authUrl = googleClient.generateAuthUrl({
    access_type: 'offline',
    scope: [
      'https://www.googleapis.com/auth/userinfo.profile',
      'https://www.googleapis.com/auth/userinfo.email',
    ],
    prompt: 'consent',
  });

  res.json({ authUrl });
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/auth/google/callback - Google OAuth Callback (Alternative flow)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/callback', async (req, res) => {
  try {
    const { code } = req.query;

    if (!code) {
      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/login?error=no_code`);
    }

    // Exchange code for tokens
    const { tokens } = await googleClient.getToken(code);
    googleClient.setCredentials(tokens);

    // Get user info
    const ticket = await googleClient.verifyIdToken({
      idToken: tokens.id_token,
      audience: GOOGLE_CLIENT_ID,
    });

    const payload = ticket.getPayload();
    const googleId = payload.sub;
    const email = payload.email;
    const name = payload.name;
    const picture = payload.picture;

    // Similar logic as POST /google
    const [googleAuths] = await db.query(
      'SELECT user_id FROM google_auth WHERE google_id = ?',
      [googleId]
    );

    let userId;

    if (googleAuths.length > 0) {
      userId = googleAuths[0].user_id;
      await db.query(
        `UPDATE google_auth 
         SET email = ?, name = ?, picture = ?, access_token = ?, refresh_token = ?, token_expires_at = ?, updated_at = CURRENT_TIMESTAMP 
         WHERE google_id = ?`,
        [email, name, picture, tokens.access_token, tokens.refresh_token, new Date(tokens.expiry_date), googleId]
      );
    } else {
      const [users] = await db.query('SELECT id FROM users WHERE email = ?', [email]);

      if (users.length > 0) {
        userId = users[0].id;
        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture, access_token, refresh_token, token_expires_at) 
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
          [userId, googleId, email, name, picture, tokens.access_token, tokens.refresh_token, new Date(tokens.expiry_date)]
        );
      } else {
        const [userResult] = await db.query(
          `INSERT INTO users (full_name, email, password_hash, role, status) 
           VALUES (?, ?, '', 'customer', 'active')`,
          [name, email]
        );

        userId = userResult.insertId;

        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture, access_token, refresh_token, token_expires_at) 
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
          [userId, googleId, email, name, picture, tokens.access_token, tokens.refresh_token, new Date(tokens.expiry_date)]
        );
      }
    }

    // Get user
    const [users] = await db.query(
      'SELECT id, full_name, email, role FROM users WHERE id = ?',
      [userId]
    );

    const user = users[0];
    const authResponse = await googleSession(user);
    if (authResponse.status) return res.status(authResponse.status).send(authResponse.message);

    // Redirect to frontend with token
    res.redirect(
      `${process.env.FRONTEND_URL || 'http://localhost:57009'}/auth/callback?token=${authResponse.token}`
    );
  } catch (err) {
    console.error('Google callback error:', err);
    res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/login?error=auth_failed`);
  }
});

module.exports = router;
