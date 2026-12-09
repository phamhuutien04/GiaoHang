/**
 * PHASE 6: ORDER MANAGEMENT
 * Complete implementation for creating and managing orders for customers
 * 
 * Flow:
 * 1. GET /api/services/quotes - Tính giá cước
 * 2. POST /api/orders - Tạo đơn hàng dựa trên quote
 * 3. GET /api/orders - Xem danh sách đơn
 * 4. GET /api/orders/:id - Xem chi tiết đơn
 * 5. PATCH /api/orders/:id/cancel - Hủy đơn
 */

const express = require('express');
const db = require('./db');
const { requireAuth } = require('./middleware/require-auth');
const { authorize } = require('./middleware/authorize');
const OrderService = require('./services/order.service');
const router = express.Router();

// Valid status transitions
const VALID_TRANSITIONS = {
  'pending_assignment': ['cancelled', 'searching_driver'],
  'searching_driver': ['cancelled', 'driver_proposed', 'pending_assignment'],
  'driver_proposed': ['cancelled', 'driver_assigned', 'searching_driver'],
  'driver_assigned': ['cancelled', 'driver_accepted', 'driver_proposed'],
  'driver_accepted': ['cancelled', 'pickup_in_progress'],
  'pickup_in_progress': ['cancelled', 'picked_up'],
  'picked_up': ['delivery_in_progress'],
  'delivery_in_progress': ['delivery_failed', 'delivered'],
  'delivery_failed': ['cancelled', 'delivery_in_progress'],
  'delivered': [],
  'cancelled': []
};

// Statuses where order can be cancelled
const CANCELLABLE_STATUSES = [
  'pending_assignment',
  'searching_driver',
  'driver_proposed',
  'driver_assigned',
  'driver_accepted'
];

/**
 * POST /api/orders - Create new order
 * Body: {
 *   quoteId: string,
 *   pickupAddressId: number,
 *   deliveryAddressId: number,
 *   senderName: string,
 *   senderPhone: string,
 *   recipientName: string,
 *   recipientPhone: string,
 *   paymentMethod: 'wallet' | 'cash' | 'card',
 *   codAmount: number (optional),
 *   notes: string (optional)
 * }
 */
router.post('/', requireAuth, async (req, res, next) => {
  try {
    const {
      quoteId,
      pickupAddressId,
      deliveryAddressId,
      senderName,
      senderPhone,
      recipientName,
      recipientPhone,
      paymentMethod,
      codAmount = 0,
      notes = ''
    } = req.body;

    // Validate input
    if (!quoteId || typeof quoteId !== 'string') {
      return res.status(400).json({ message: 'quoteId bắt buộc' });
    }
    if (!pickupAddressId || !deliveryAddressId) {
      return res.status(400).json({ message: 'pickupAddressId và deliveryAddressId bắt buộc' });
    }
    if (!senderName || !senderPhone || !recipientName || !recipientPhone) {
      return res.status(400).json({ message: 'Tên và số điện thoại người gửi/nhận bắt buộc' });
    }
    if (!['wallet', 'cash', 'card'].includes(paymentMethod)) {
      return res.status(400).json({ message: 'Phương thức thanh toán không hợp lệ' });
    }

    // Get quote
    const [[quote]] = await db.execute(
      `SELECT q.*, s.id as service_id, s.service_type, s.city
       FROM delivery_quotes q
       JOIN service_pricing s ON q.service_id = s.id
       WHERE q.quote_code = ? AND q.user_id = ? AND q.expires_at > NOW()`,
      [quoteId, req.auth.sub]
    );

    if (!quote) {
      return res.status(404).json({ message: 'Quote không tìm thấy hoặc đã hết hạn' });
    }

    // Get addresses
    const [[pickupAddr]] = await db.execute(
      `SELECT * FROM addresses WHERE id = ? AND user_id = ?`,
      [pickupAddressId, req.auth.sub]
    );
    if (!pickupAddr) {
      return res.status(400).json({ message: 'Địa chỉ lấy hàng không hợp lệ' });
    }

    const [[deliveryAddr]] = await db.execute(
      `SELECT * FROM addresses WHERE id = ?`,
      [deliveryAddressId]
    );
    if (!deliveryAddr) {
      return res.status(400).json({ message: 'Địa chỉ giao hàng không hợp lệ' });
    }

    // Generate order code
    const today = new Date().toISOString().slice(0, 10).replace(/-/g, '');
    const [[{ count }]] = await db.execute(
      `SELECT COUNT(*) as count FROM orders WHERE DATE(created_at) = DATE(NOW())`
    );
    const sequence = String(count + 1).padStart(4, '0');
    const random = Math.random().toString(36).slice(2, 6).toUpperCase();
    const orderCode = `SM-${today}-${sequence}-${random}`;

    // Create order
    const [orderResult] = await db.execute(
      `INSERT INTO orders (
        order_code,
        customer_user_id,
        created_by_user_id,
        pickup_contact_name,
        pickup_contact_phone,
        pickup_address,
        pickup_latitude,
        pickup_longitude,
        delivery_contact_name,
        delivery_contact_phone,
        delivery_address,
        delivery_latitude,
        delivery_longitude,
        package_description,
        package_weight_kg,
        cod_amount,
        delivery_fee,
        notes,
        status,
        created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())`,
      [
        orderCode,
        req.auth.sub,
        req.auth.sub,
        senderName,
        senderPhone,
        pickupAddr.address_line,
        pickupAddr.latitude,
        pickupAddr.longitude,
        recipientName,
        recipientPhone,
        deliveryAddr.address_line,
        deliveryAddr.latitude,
        deliveryAddr.longitude,
        JSON.parse(quote.package_data || '{}').description,
        JSON.parse(quote.package_data || '{}').weightKg,
        codAmount,
        quote.quoted_amount,
        notes,
        'pending'
      ]
    );

    const orderId = orderResult.insertId;

    // Record status history
    await db.execute(
      `INSERT INTO order_status_history (order_id, changed_by_user_id, old_status, new_status, note)
       VALUES (?, ?, NULL, ?, ?)`,
      [orderId, req.auth.sub, 'pending', 'Đơn hàng được tạo']
    );

    // Save payment record if needed
    if (paymentMethod !== 'cash') {
      await db.execute(
        `INSERT INTO payments (order_id, amount, method, status)
         VALUES (?, ?, ?, 'pending')`,
        [orderId, quote.quoted_amount, paymentMethod]
      );
    }

    // Mark quote as used
    await db.execute(
      `UPDATE delivery_quotes SET order_id = ? WHERE quote_code = ?`,
      [orderId, quoteId]
    );

    return res.status(201).json({
      order: {
        id: orderId,
        orderCode: orderCode,
        totalPrice: quote.quoted_amount,
        status: 'pending',
        createdAt: new Date()
      },
      message: 'Đơn hàng được tạo thành công'
    });

  } catch (error) {
    return next(error);
  }
});

/**
 * GET /api/orders - List orders for current customer
 * Query: page=1, limit=20, status=pending
 */
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const page = Math.max(1, parseInt(req.query.page) || 1);
    const limit = Math.min(100, parseInt(req.query.limit) || 20);
    const offset = (page - 1) * limit;
    const status = req.query.status || null;
    const search = req.query.search || null;

    let where = 'WHERE customer_user_id = ?';
    const params = [req.auth.sub];

    if (status) {
      where += ' AND status = ?';
      params.push(status);
    }

    if (search) {
      where += ' AND (order_code LIKE ? OR pickup_address LIKE ?)';
      const searchTerm = `%${search}%`;
      params.push(searchTerm, searchTerm);
    }

    // Get total count
    const [[{ total }]] = await db.execute(
      `SELECT COUNT(*) as total FROM orders ${where}`,
      params
    );

    // Get paginated orders
    const [orders] = await db.execute(
      `SELECT id, order_code, status, delivery_fee, pickup_address, delivery_address, created_at, updated_at
       FROM orders ${where}
       ORDER BY created_at DESC
       LIMIT ? OFFSET ?`,
      [...params, limit, offset]
    );

    return res.json({
      orders,
      pagination: {
        page,
        limit,
        total,
        pages: Math.ceil(total / limit)
      }
    });

  } catch (error) {
    return next(error);
  }
});

/**
 * GET /api/orders/:id - Get order detail
 */
router.get('/:id', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;

    const [[order]] = await db.execute(
      `SELECT * FROM orders WHERE id = ? AND customer_user_id = ?`,
      [orderId, req.auth.sub]
    );

    if (!order) {
      return res.status(404).json({ message: 'Đơn hàng không tìm thấy' });
    }

    // Get status history
    const [history] = await db.execute(
      `SELECT ost.*, u.full_name
       FROM order_status_history ost
       LEFT JOIN users u ON ost.changed_by_user_id = u.id
       WHERE ost.order_id = ?
       ORDER BY ost.created_at ASC`,
      [orderId]
    );

    // Get payment info
    const [[payment]] = await db.execute(
      `SELECT * FROM payments WHERE order_id = ? LIMIT 1`,
      [orderId]
    );

    return res.json({
      order,
      statusHistory: history,
      payment: payment || null
    });

  } catch (error) {
    return next(error);
  }
});

/**
 * GET /api/orders/search/:query - Search orders
 */
router.get('/search/:query', requireAuth, async (req, res, next) => {
  try {
    const query = req.params.query || '';

    if (!query || query.length < 3) {
      return res.status(400).json({ message: 'Tìm kiếm phải ít nhất 3 ký tự' });
    }

    const searchTerm = `%${query}%`;
    const [results] = await db.execute(
      `SELECT id, order_code, status, delivery_fee, created_at
       FROM orders
       WHERE customer_user_id = ? AND order_code LIKE ?
       ORDER BY created_at DESC
       LIMIT 20`,
      [req.auth.sub, searchTerm]
    );

    return res.json({ results });

  } catch (error) {
    return next(error);
  }
});

/**
 * PATCH /api/orders/:id/cancel - Cancel order
 */
router.patch('/:id/cancel', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const { reason } = req.body;

    if (!reason) {
      return res.status(400).json({ message: 'Lý do hủy bắt buộc' });
    }

    const [[order]] = await db.execute(
      `SELECT id, customer_user_id, status FROM orders WHERE id = ? AND customer_user_id = ?`,
      [orderId, req.auth.sub]
    );

    if (!order) {
      return res.status(404).json({ message: 'Đơn hàng không tìm thấy' });
    }

    if (!CANCELLABLE_STATUSES.includes(order.status)) {
      return res.status(400).json({
        message: `Không thể hủy đơn hàng với trạng thái: ${order.status}`,
        currentStatus: order.status
      });
    }

    // Update order
    await db.execute(
      `UPDATE orders SET status = 'cancelled' WHERE id = ?`,
      [orderId]
    );

    // Record status change
    await db.execute(
      `INSERT INTO order_status_history (order_id, changed_by_user_id, old_status, new_status, note)
       VALUES (?, ?, ?, ?, ?)`,
      [orderId, req.auth.sub, order.status, 'cancelled', reason]
    );

    // Process refund if payment was made
    const [[payment]] = await db.execute(
      `SELECT * FROM payments WHERE order_id = ? AND status = 'completed'`,
      [orderId]
    );

    if (payment) {
      await db.execute(
        `UPDATE payments SET status = 'refunded', refunded_at = NOW() WHERE id = ?`,
        [payment.id]
      );
    }

    return res.json({
      order: {
        id: orderId,
        status: 'cancelled',
        cancelledAt: new Date()
      },
      message: 'Đơn hàng được hủy thành công'
    });

  } catch (error) {
    return next(error);
  }
});

/**
 * POST /api/orders/:id/status - Update order status (admin/employee only)
 */
router.post('/:id/status', requireAuth, authorize(['admin', 'employee']), async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const { newStatus, reason } = req.body;

    if (!newStatus) {
      return res.status(400).json({ message: 'newStatus bắt buộc' });
    }

    const [[order]] = await db.execute(
      `SELECT id, status FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order) {
      return res.status(404).json({ message: 'Đơn hàng không tìm thấy' });
    }

    // Validate transition
    const validTransitions = VALID_TRANSITIONS[order.status] || [];
    if (!validTransitions.includes(newStatus)) {
      return res.status(400).json({
        message: 'Chuyển đổi trạng thái không hợp lệ',
        currentStatus: order.status,
        validTransitions: validTransitions
      });
    }

    // Update order
    await db.execute(
      `UPDATE orders SET status = ? WHERE id = ?`,
      [newStatus, orderId]
    );

    // Record transition
    await db.execute(
      `INSERT INTO order_status_history (order_id, changed_by_user_id, old_status, new_status, note)
       VALUES (?, ?, ?, ?, ?)`,
      [orderId, req.auth.sub, order.status, newStatus, reason || '']
    );

    return res.json({
      order: {
        id: orderId,
        status: newStatus
      },
      message: 'Trạng thái được cập nhật'
    });

  } catch (error) {
    return next(error);
  }
});

/**
 * GET /api/orders/:id/status-history - Get status history
 */
router.get('/:id/status-history', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;

    // Verify access
    const [[order]] = await db.execute(
      `SELECT id, customer_user_id FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order || (order.customer_user_id !== req.auth.sub && req.auth.role !== 'admin')) {
      return res.status(403).json({ message: 'Truy cập bị từ chối' });
    }

    const [history] = await db.execute(
      `SELECT ost.*, u.full_name
       FROM order_status_history ost
       LEFT JOIN users u ON ost.changed_by_user_id = u.id
       WHERE ost.order_id = ?
       ORDER BY ost.created_at ASC`,
      [orderId]
    );

    return res.json({ statusHistory: history });

  } catch (error) {
    return next(error);
  }
});

module.exports = router;
