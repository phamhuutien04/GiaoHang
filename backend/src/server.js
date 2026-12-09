require('dotenv').config();
const path = require('path');
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const db = require('./db');
const authRoutes = require('./auth.routes');
const googleAuthRoutes = require('./google-auth.routes');
const walletRoutes = require('./wallet.routes');
const locationsRoutes = require('./locations.routes');
const addressRoutes = require('./addresses.routes');
const businessRoutes = require('./business.routes');
const driverRoutes = require('./driver.routes');
const adminRoutes = require('./admin.routes');
const serviceRoutes = require('./services.routes');
const ordersRoutes = require('./orders.routes');
const notificationsRoutes = require('./notifications.routes');
const supportRoutes = require('./support.routes');
const { requireAuth } = require('./middleware/require-auth');

const app = express();
app.use(helmet());

// CORS configuration - Allow all localhost
const corsOptions = {
  origin: (origin, callback) => {
    if (!origin || origin.includes('localhost') || origin.includes('127.0.0.1')) {
      return callback(null, true);
    }
    if (process.env.NODE_ENV !== 'production') return callback(null, true);
    callback(new Error('CORS denied'));
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'Accept']
};
app.use(cors(corsOptions));
app.use('/api/driver/orders/:orderId/status', express.json({ limit: '8mb' }));
app.use('/api/driver/orders/:orderId/report-bomb', express.json({ limit: '8mb' }));
app.use('/api/driver/orders/:orderId/start-return', express.json({ limit: '8mb' }));
app.use('/api/businesses/:businessId/products', express.json({ limit: '8mb' }));
app.use(express.json({ limit: '16kb' }));
app.use('/api/uploads/proofs', (_req, res, next) => {
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  next();
}, express.static(path.join(__dirname, '..', 'uploads', 'proofs')));
app.use('/api/uploads/products', (_req, res, next) => {
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  next();
}, express.static(path.join(__dirname, '..', 'uploads', 'products')));
app.get('/api/health', (_req, res) => res.json({ status: 'ok' }));
app.use('/api/auth', authRoutes);
app.use('/api/auth', googleAuthRoutes);
app.use('/api/wallet', walletRoutes);
app.use('/api/locations', locationsRoutes);
app.use('/api/addresses', addressRoutes);
app.use('/api/businesses', businessRoutes);
app.use('/api/driver', driverRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/services', serviceRoutes);
app.use('/api/orders', ordersRoutes);
app.use('/api/notifications', notificationsRoutes);
app.use('/api/support', supportRoutes);
app.get('/api/auth/me', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await db.execute(
      `SELECT u.id, u.full_name AS fullName, u.email, u.role,
              COALESCE(a.contact_phone, u.phone) AS phone, a.address_line AS addressLine, a.ward, a.city, a.note
       FROM users u LEFT JOIN addresses a ON a.user_id = u.id AND a.is_default = 1
       WHERE u.id = ? AND u.status = 'active' ORDER BY a.id LIMIT 1`,
      [req.auth.sub],
    );
    if (!rows[0]) return res.status(401).json({ message: 'Tài khoản không còn khả dụng.' });
    return res.json({ user: rows[0] });
  } catch (error) { return next(error); }
});
app.use((error, _req, res, _next) => {
  console.error(error);
  return res.status(500).json({ message: 'Đã xảy ra lỗi máy chủ.' });
});

const port = Number(process.env.PORT || 3000);
app.listen(port, () => console.log(`ShipMatch API listening on port ${port}`));
