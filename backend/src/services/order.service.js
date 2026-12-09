/**
 * Order Service
 * Business logic for order management, status transitions, and validations
 */

const db = require('../db');

class OrderService {
  /**
   * Generate unique order number
   * Format: SM-{YYYYMMDD}-{SEQUENCE}-{RANDOM}
   */
  static async generateOrderNumber() {
    const today = new Date().toISOString().slice(0, 10).replace(/-/g, '');
    
    // Get count of orders created today
    const [[{ count }]] = await db.execute(
      `SELECT COUNT(*) as count FROM orders WHERE DATE(created_at) = DATE(NOW())`
    );
    
    const sequence = String(count + 1).padStart(4, '0');
    const random = Math.random().toString(36).slice(2, 6).toUpperCase();
    
    return `SM-${today}-${sequence}-${random}`;
  }

  /**
   * Validate order creation data
   */
  static validateOrderCreation(data) {
    const errors = [];
    
    // Required fields
    if (!data.sender_id) errors.push('sender_id is required');
    if (!data.recipient_id) errors.push('recipient_id is required');
    if (!data.service_id) errors.push('service_id is required');
    if (!data.pickup_address_id) errors.push('pickup_address_id is required');
    if (!data.delivery_address_id) errors.push('delivery_address_id is required');
    
    // Items validation
    if (!data.items || !Array.isArray(data.items) || data.items.length === 0) {
      errors.push('items must be a non-empty array');
    } else {
      data.items.forEach((item, idx) => {
        if (!item.name && !item.description) {
          errors.push(`Item ${idx + 1}: name or description required`);
        }
        if (typeof item.quantity !== 'number' || item.quantity <= 0) {
          errors.push(`Item ${idx + 1}: quantity must be positive`);
        }
      });
    }
    
    // Price validation
    if (typeof data.total_price !== 'number' || data.total_price <= 0) {
      errors.push('total_price must be a positive number');
    }
    
    // Weight validation
    if (data.weight && typeof data.weight !== 'number') {
      errors.push('weight must be a number');
    }
    
    return errors;
  }

  /**
   * Get order by ID with full details
   */
  static async getOrderWithDetails(orderId, userId = null) {
    const [[order]] = await db.execute(
      `SELECT o.*, 
              s.full_name as sender_name, s.email as sender_email,
              r.full_name as recipient_name, r.email as recipient_email,
              sp.service_type, sp.base_fee
       FROM orders o
       LEFT JOIN users s ON o.sender_user_id = s.id
       LEFT JOIN users r ON o.recipient_user_id = r.id
       LEFT JOIN service_pricing sp ON o.service_id = sp.id
       WHERE o.id = ?
       ${userId ? 'AND o.customer_user_id = ?' : ''}`,
      userId ? [orderId, userId] : [orderId]
    );

    if (!order) return null;

    // Get items
    const [items] = await db.execute(
      `SELECT id, description, quantity, unit_price, total_item_price 
       FROM order_items WHERE order_id = ?`,
      [orderId]
    );

    // Get transitions
    const [transitions] = await db.execute(
      `SELECT ost.*, u.full_name as changed_by_name, u.role as user_role
       FROM order_status_transitions ost
       LEFT JOIN users u ON ost.changed_by = u.id
       WHERE ost.order_id = ?
       ORDER BY ost.created_at ASC`,
      [orderId]
    );

    // Get notes
    const [notes] = await db.execute(
      `SELECT on.id, on.content, u.full_name as created_by_name, u.role as created_by_role, on.created_at
       FROM order_notes on
       LEFT JOIN users u ON on.created_by = u.id
       WHERE on.order_id = ?
       ORDER BY on.created_at DESC`,
      [orderId]
    );

    return { order, items, transitions, notes };
  }

  /**
   * Check if status transition is valid
   */
  static isValidTransition(fromStatus, toStatus) {
    const VALID_TRANSITIONS = {
      'pending_assignment': ['cancelled', 'searching_driver'],
      'searching_driver': ['cancelled', 'driver_proposed', 'pending_assignment'],
      'driver_proposed': ['cancelled', 'driver_assigned', 'searching_driver'],
      'driver_assigned': ['cancelled', 'driver_accepted', 'driver_proposed'],
      'driver_accepted': ['cancelled', 'pickup_in_progress'],
      'pickup_in_progress': ['cancelled', 'picked_up'],
      'picked_up': ['cancelled', 'delivery_in_progress'],
      'delivery_in_progress': ['delivery_failed', 'delivered'],
      'delivery_failed': ['cancelled', 'delivery_in_progress'],
      'delivered': [],
      'cancelled': []
    };

    const validTransitions = VALID_TRANSITIONS[fromStatus] || [];
    return validTransitions.includes(toStatus);
  }

  /**
   * Check if order can be cancelled
   */
  static canBeCancelled(status) {
    const CANCELLABLE_STATUSES = [
      'pending_assignment',
      'searching_driver',
      'driver_proposed',
      'driver_assigned',
      'driver_accepted'
    ];
    return CANCELLABLE_STATUSES.includes(status);
  }

  /**
   * Get order status diagram
   */
  static getStatusDiagram() {
    return {
      statuses: [
        { id: 'pending_assignment', label: 'Chờ phân công tài xế', level: 1 },
        { id: 'searching_driver', label: 'Đang tìm tài xế', level: 2 },
        { id: 'driver_proposed', label: 'Đã đề xuất tài xế', level: 3 },
        { id: 'driver_assigned', label: 'Đã phân công tài xế', level: 4 },
        { id: 'driver_accepted', label: 'Tài xế đã nhận', level: 5 },
        { id: 'pickup_in_progress', label: 'Đang đến lấy hàng', level: 6 },
        { id: 'picked_up', label: 'Đã lấy hàng', level: 7 },
        { id: 'delivery_in_progress', label: 'Đang giao hàng', level: 8 },
        { id: 'delivered', label: 'Giao hàng thành công', level: 9 },
        { id: 'delivery_failed', label: 'Giao hàng thất bại', level: 8 },
        { id: 'cancelled', label: 'Đã hủy', level: 0 }
      ],
      transitions: [
        { from: 'pending_assignment', to: 'searching_driver', label: 'Tìm kiếm' },
        { from: 'pending_assignment', to: 'cancelled', label: 'Hủy' },
        { from: 'searching_driver', to: 'driver_proposed', label: 'Đề xuất tài xế' },
        { from: 'searching_driver', to: 'cancelled', label: 'Hủy' },
        { from: 'driver_proposed', to: 'driver_assigned', label: 'Phân công' },
        { from: 'driver_proposed', to: 'cancelled', label: 'Hủy' },
        { from: 'driver_assigned', to: 'driver_accepted', label: 'Tài xế nhận' },
        { from: 'driver_assigned', to: 'cancelled', label: 'Hủy' },
        { from: 'driver_accepted', to: 'pickup_in_progress', label: 'Bắt đầu lấy' },
        { from: 'driver_accepted', to: 'cancelled', label: 'Hủy' },
        { from: 'pickup_in_progress', to: 'picked_up', label: 'Đã lấy hàng' },
        { from: 'pickup_in_progress', to: 'cancelled', label: 'Hủy' },
        { from: 'picked_up', to: 'delivery_in_progress', label: 'Bắt đầu giao' },
        { from: 'delivery_in_progress', to: 'delivered', label: 'Giao thành công' },
        { from: 'delivery_in_progress', to: 'delivery_failed', label: 'Giao thất bại' },
        { from: 'delivery_failed', to: 'delivery_in_progress', label: 'Thử lại' },
        { from: 'delivery_failed', to: 'cancelled', label: 'Hủy' }
      ]
    };
  }

  /**
   * Calculate order statistics
   */
  static async getOrderStatistics(userId) {
    const [[stats]] = await db.execute(
      `SELECT
        COUNT(CASE WHEN current_status NOT IN ('delivered', 'cancelled', 'delivery_failed') THEN 1 END) as pending_count,
        COUNT(CASE WHEN current_status = 'delivered' THEN 1 END) as delivered_count,
        COUNT(CASE WHEN current_status = 'cancelled' THEN 1 END) as cancelled_count,
        COUNT(CASE WHEN current_status = 'delivery_failed' THEN 1 END) as failed_count,
        SUM(CASE WHEN current_status = 'delivered' THEN total_price ELSE 0 END) as total_spent
       FROM orders
       WHERE customer_user_id = ?`,
      [userId]
    );

    return stats || {
      pending_count: 0,
      delivered_count: 0,
      cancelled_count: 0,
      failed_count: 0,
      total_spent: 0
    };
  }

  /**
   * Export order data
   */
  static async exportOrderData(orderId) {
    const orderData = await this.getOrderWithDetails(orderId);
    if (!orderData) return null;

    return {
      order_id: orderData.order.id,
      order_number: orderData.order.order_number || orderData.order.order_code,
      status: orderData.order.current_status || orderData.order.status,
      created_at: orderData.order.created_at,
      updated_at: orderData.order.updated_at,
      sender: {
        name: orderData.order.sender_name,
        email: orderData.order.sender_email
      },
      recipient: {
        name: orderData.order.recipient_name,
        email: orderData.order.recipient_email
      },
      price: {
        base: orderData.order.base_price || 0,
        additional: orderData.order.additional_charges || 0,
        total: orderData.order.total_price || orderData.order.delivery_fee || 0
      },
      items: orderData.items,
      status_history: orderData.transitions,
      notes: orderData.notes
    };
  }
}

module.exports = OrderService;
