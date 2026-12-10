const express = require('express');
const router = express.Router();
const { OAuth2Client } = require('google-auth-library');
const db = require('./db');
const jwt = require('jsonwebtoken');
const { requireAuth } = require('./middleware/require-auth');
const { randomUUID } = require('crypto');
const { withAdminLock } = require('./services/admin-totp');

// ══════════════════════════════════════════════════════════════════════════════
// GOOGLE OAUTH CONFIG
// ══════════════════════════════════════════════════════════════════════════════
const GOOGLE_CLIENT_ID = process.env.GOOGLE_CLIENT_ID;
const GOOGLE_CLIENT_SECRET = process.env.GOOGLE_CLIENT_SECRET;
const GOOGLE_CALLBACK_URL =
  process.env.GOOGLE_CALLBACK_URL || 'http://localhost:3000/api/auth/google/callback';
const DEFAULT_FRONTEND_URL = (process.env.FRONTEND_URL || 'http://localhost:57009').replace(/\/$/, '');

const pendingGoogleSessions = new Map();
const GOOGLE_SESSION_TTL_MS = 5 * 60 * 1000;

function pruneGoogleSessions() {
  const now = Date.now();
  for (const [key, item] of pendingGoogleSessions.entries()) {
    if (item.expiresAt < now) pendingGoogleSessions.delete(key);
  }
}

function sanitizeRedirectOrigin(raw) {
  if (typeof raw !== 'string' || !raw.trim()) return DEFAULT_FRONTEND_URL;
  try {
    const parsed = new URL(raw.trim());
    const allowedHosts = new Set(['localhost', '127.0.0.1']);
    try {
      allowedHosts.add(new URL(DEFAULT_FRONTEND_URL).hostname);
    } catch {}
    if ((parsed.protocol === 'http:' || parsed.protocol === 'https:') && allowedHosts.has(parsed.hostname)) {
      return parsed.origin;
    }
  } catch {}
  return DEFAULT_FRONTEND_URL;
}

function encodeState(payload) {
  return Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
}

function decodeState(raw) {
  if (typeof raw !== 'string' || !raw) return {};
  try {
    const parsed = JSON.parse(Buffer.from(raw, 'base64url').toString('utf8'));
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

function renderMobileResultHtml({ ok, message, returnUrl }) {
  const safeMsg = String(message || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
  return `<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>ShipMatch AI</title>
  <style>body{font-family:system-ui,-apple-system,sans-serif;background:#0a192f;color:#f1f5f9;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:20px}
  .card{background:#112240;border:1px solid rgba(56,189,248,.25);border-radius:18px;padding:28px 24px;max-width:400px;text-align:center;box-shadow:0 16px 40px rgba(0,0,0,.35)}
  h2{margin:0 0 10px;color:${ok ? '#22c55e' : '#ef4444'}}p{margin:0;color:#cbd5e1;line-height:1.5;font-size:14px}</style></head>
  <body><div class="card"><h2>${ok ? 'Đăng nhập thành công' : 'Đăng nhập thất bại'}</h2><p>${safeMsg}</p></div>
  ${ok ? `<script>setTimeout(function(){try{window.close();}catch(e){}${returnUrl ? `location.replace(${JSON.stringify(returnUrl)});` : ''}}, 700);</script>` : ''}
  </body></html>`;
}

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
// GET /api/auth/google/url - Get Google OAuth URL (Web redirect or Mobile poll)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/url', (req, res) => {
  if (!GOOGLE_CLIENT_ID || !GOOGLE_CLIENT_SECRET) {
    return res.status(503).json({
      message: 'Chưa cấu hình GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET trong .env.',
    });
  }
  pruneGoogleSessions();
  const mode = req.query.mode === 'poll' ? 'poll' : 'web';
  const redirect = sanitizeRedirectOrigin(req.query.redirect);
  const session =
    mode === 'poll' && typeof req.query.session === 'string' && /^[a-zA-Z0-9_-]{8,80}$/.test(req.query.session)
      ? req.query.session
      : null;

  if (mode === 'poll' && session) {
    pendingGoogleSessions.set(session, {
      status: 'pending',
      expiresAt: Date.now() + GOOGLE_SESSION_TTL_MS,
    });
  }

  const state = encodeState({ redirect, mode, session, back: Boolean(req.query.redirect) });
  const authUrl = googleClient.generateAuthUrl({
    access_type: 'offline',
    scope: [
      'https://www.googleapis.com/auth/userinfo.profile',
      'https://www.googleapis.com/auth/userinfo.email',
    ],
    prompt: 'select_account',
    state,
  });

  res.json({ authUrl });
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/auth/google/session/:sessionId - Poll Google login result (Mobile)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/link-status', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await db.query('SELECT email, name, picture FROM google_auth WHERE user_id = ? LIMIT 1', [req.auth.sub]);
    if (!rows.length) return res.json({ linked: false });
    return res.json({ linked: true, email: rows[0].email, name: rows[0].name, picture: rows[0].picture });
  } catch (error) {
    next(error);
  }
});

router.get('/google/link-url', requireAuth, (req, res) => {
  if (!GOOGLE_CLIENT_ID || !GOOGLE_CLIENT_SECRET) {
    return res.status(503).json({ message: 'Chưa cấu hình GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET trong .env.' });
  }
  pruneGoogleSessions();
  const redirect = sanitizeRedirectOrigin(req.query.redirect);
  const session =
    typeof req.query.session === 'string' && /^[a-zA-Z0-9_-]{8,80}$/.test(req.query.session)
      ? req.query.session
      : null;
  if (session) {
    pendingGoogleSessions.set(session, { status: 'pending', expiresAt: Date.now() + GOOGLE_SESSION_TTL_MS });
  }
  const linkToken = jwt.sign({ sub: String(req.auth.sub) }, process.env.JWT_SECRET, { audience: 'google-link', expiresIn: '10m' });
  const state = encodeState({ redirect, mode: 'link', session, linkToken });
  const authUrl = googleClient.generateAuthUrl({
    access_type: 'offline',
    scope: [
      'https://www.googleapis.com/auth/userinfo.profile',
      'https://www.googleapis.com/auth/userinfo.email',
    ],
    prompt: 'select_account',
    state,
  });
  res.json({ authUrl });
});

router.delete('/google/link', requireAuth, async (req, res, next) => {
  try {
    const [[user]] = await db.query('SELECT password_hash FROM users WHERE id = ?', [req.auth.sub]);
    if (!user || !user.password_hash) {
      return res.status(409).json({ message: 'Tài khoản này chỉ đăng nhập bằng Google. Hãy đặt mật khẩu trước khi hủy liên kết.' });
    }
    await db.query('DELETE FROM google_auth WHERE user_id = ?', [req.auth.sub]);
    res.json({ message: 'Đã hủy liên kết Google.' });
  } catch (error) {
    next(error);
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/auth/google/session/:sessionId - Poll Google login result (Mobile)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/session/:sessionId', (req, res) => {
  pruneGoogleSessions();
  const sessionId = String(req.params.sessionId || '');
  const entry = pendingGoogleSessions.get(sessionId);
  if (!entry) {
    return res.status(404).json({ status: 'expired', message: 'Phiên đăng nhập Google đã hết hạn.' });
  }
  if (entry.status === 'pending') {
    return res.json({ status: 'pending' });
  }
  pendingGoogleSessions.delete(sessionId);
  if (entry.status === 'error') {
    return res.status(400).json({ status: 'error', message: entry.message || 'Đăng nhập Google thất bại.' });
  }
  return res.json({ status: 'done', token: entry.token, user: entry.user });
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/auth/google/callback - Google OAuth Callback
// ══════════════════════════════════════════════════════════════════════════════
router.get('/google/callback', async (req, res) => {
  const stateData = decodeState(req.query.state);
  const redirectOrigin = sanitizeRedirectOrigin(stateData.redirect);
  const isPoll = (stateData.mode === 'poll' || stateData.mode === 'link') && typeof stateData.session === 'string';
  const sessionId = isPoll ? stateData.session : null;

  const fail = (message) => {
    if (isPoll && sessionId) {
      pendingGoogleSessions.set(sessionId, {
        status: 'error',
        message,
        expiresAt: Date.now() + GOOGLE_SESSION_TTL_MS,
      });
      return res.status(400).type('html').send(renderMobileResultHtml({ ok: false, message }));
    }
    const key = stateData.mode === 'link' ? 'googleLinkError' : 'googleError';
    return res.redirect(`${redirectOrigin}/?${key}=${encodeURIComponent(message)}`);
  };

  try {
    const { code, error: oauthError } = req.query;

    if (oauthError) {
      return fail('Bạn đã hủy đăng nhập Google.');
    }
    if (!code) {
      return fail('Thiếu mã xác thực từ Google.');
    }

    // Exchange code for tokens
    const { tokens } = await googleClient.getToken(String(code));

    // Verify ID token
    const ticket = await googleClient.verifyIdToken({
      idToken: tokens.id_token,
      audience: GOOGLE_CLIENT_ID,
    });

    const payload = ticket.getPayload();
    const googleId = payload.sub;
    const email = String(payload.email || '').trim().toLowerCase();
    const name = String(payload.name || email.split('@')[0] || 'Khách hàng').trim();
    const picture = payload.picture || null;
    const tokenExpiresAt = tokens.expiry_date ? new Date(tokens.expiry_date) : null;

    if (!email) {
      return fail('Không lấy được email từ tài khoản Google.');
    }

    if (stateData.mode === 'link' || stateData.linkToken) {
      let linkUserId;
      try {
        const claims = jwt.verify(stateData.linkToken, process.env.JWT_SECRET, { audience: 'google-link' });
        linkUserId = Number(claims.sub);
      } catch {
        return fail('Phiên liên kết Google đã hết hạn. Vui lòng thử lại.');
      }
      const [owners] = await db.query('SELECT user_id FROM google_auth WHERE google_id = ?', [googleId]);
      if (owners.length > 0 && Number(owners[0].user_id) !== linkUserId) {
        return fail('Tài khoản Google này đã được liên kết với một tài khoản ShipMatch khác.');
      }
      const [mine] = await db.query('SELECT id FROM google_auth WHERE user_id = ?', [linkUserId]);
      if (mine.length > 0) {
        await db.query(
          `UPDATE google_auth SET google_id = ?, email = ?, name = ?, picture = ?, access_token = ?, refresh_token = COALESCE(?, refresh_token), token_expires_at = ?, updated_at = CURRENT_TIMESTAMP WHERE user_id = ?`,
          [googleId, email, name, picture, tokens.access_token || null, tokens.refresh_token || null, tokenExpiresAt, linkUserId]
        );
      } else {
        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture, access_token, refresh_token, token_expires_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
          [linkUserId, googleId, email, name, picture, tokens.access_token || null, tokens.refresh_token || null, tokenExpiresAt]
        );
      }
      if (isPoll && sessionId) {
        pendingGoogleSessions.set(sessionId, { status: 'done', linked: true, expiresAt: Date.now() + GOOGLE_SESSION_TTL_MS });
        return res.status(200).type('html').send(
          renderMobileResultHtml({ ok: true, message: 'Đã liên kết Google. Bạn có thể quay lại ứng dụng ShipMatch AI.' })
        );
      }
      return res.redirect(`${redirectOrigin}/?googleLinked=1`);
    }

    const [googleAuths] = await db.query(
      'SELECT user_id FROM google_auth WHERE google_id = ?',
      [googleId]
    );

    let userId;

    if (googleAuths.length > 0) {
      userId = googleAuths[0].user_id;
      await db.query(
        `UPDATE google_auth
         SET email = ?, name = ?, picture = ?, access_token = ?, refresh_token = COALESCE(?, refresh_token), token_expires_at = ?, updated_at = CURRENT_TIMESTAMP
         WHERE google_id = ?`,
        [email, name, picture, tokens.access_token || null, tokens.refresh_token || null, tokenExpiresAt, googleId]
      );
    } else {
      const [users] = await db.query('SELECT id FROM users WHERE email = ?', [email]);

      if (users.length > 0) {
        userId = users[0].id;
        await db.query(
          `INSERT INTO google_auth (user_id, google_id, email, name, picture, access_token, refresh_token, token_expires_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
          [userId, googleId, email, name, picture, tokens.access_token || null, tokens.refresh_token || null, tokenExpiresAt]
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
          [userId, googleId, email, name, picture, tokens.access_token || null, tokens.refresh_token || null, tokenExpiresAt]
        );

        await db.query(
          `INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0, 'active')`,
          [userId]
        );
      }
    }

    const [users] = await db.query(
      'SELECT id, full_name, email, role, status FROM users WHERE id = ?',
      [userId]
    );

    if (users.length === 0) {
      return fail('Không tìm thấy tài khoản.');
    }

    const user = users[0];
    if (user.status && user.status !== 'active') {
      return fail('Tài khoản này đang bị khóa. Vui lòng liên hệ CSKH.');
    }

    const authResponse = await googleSession(user);
    if (authResponse.status) {
      return fail(authResponse.message || 'Không thể đăng nhập bằng Google.');
    }

    if (isPoll && sessionId) {
      pendingGoogleSessions.set(sessionId, {
        status: 'done',
        token: authResponse.token,
        user: authResponse.user,
        expiresAt: Date.now() + GOOGLE_SESSION_TTL_MS,
      });
      if (stateData.back) {
        return res.redirect(`${redirectOrigin}/?googleToken=${encodeURIComponent(authResponse.token)}`);
      }
      return res.status(200).type('html').send(
        renderMobileResultHtml({
          ok: true,
          message: stateData.back
            ? 'Đang quay lại ShipMatch AI...'
            : 'Bạn có thể đóng trang này và quay lại ứng dụng ShipMatch AI.',
          returnUrl: stateData.back
            ? `${redirectOrigin}/?googleToken=${encodeURIComponent(authResponse.token)}`
            : null,
        })
      );
    }

    return res.redirect(`${redirectOrigin}/?googleToken=${encodeURIComponent(authResponse.token)}`);
  } catch (err) {
    console.error('Google callback error:', err);
    return fail('Đăng nhập Google thất bại. Vui lòng thử lại.');
  }
});

module.exports = router;
