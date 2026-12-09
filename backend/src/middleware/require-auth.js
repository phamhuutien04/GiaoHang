const jwt = require('jsonwebtoken');
const db = require('../db');

async function requireAuth(req, res, next) {
  const header = req.get('authorization') || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) return res.status(401).json({ message: 'Vui lòng đăng nhập.' });
  let claims;
  try {
    claims = jwt.verify(token, process.env.JWT_SECRET, { issuer: 'shipmatch-api', audience: 'shipmatch-app' });
  } catch (_) {
    return res.status(401).json({ message: 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn.' });
  }
  if (!claims.jti || !claims.sub) return res.status(401).json({ message: 'Phiên đăng nhập không hợp lệ.' });
  try {
    const [rows] = await db.execute(`SELECT u.id, u.role FROM auth_sessions s JOIN users u ON u.id = s.user_id WHERE s.token_id = ? AND s.user_id = ? AND s.revoked_at IS NULL AND s.expires_at > NOW() AND u.status = 'active' LIMIT 1`, [claims.jti, claims.sub]);
    if (!rows[0]) return res.status(401).json({ message: 'Phiên đăng nhập đã kết thúc hoặc tài khoản không khả dụng.' });
    req.auth = { ...claims, sub: String(rows[0].id), role: rows[0].role };
    await db.execute('UPDATE auth_sessions SET last_used_at = NOW() WHERE token_id = ?', [claims.jti]);
    return next();
  } catch (error) { return next(error); }
}
module.exports = { requireAuth };
