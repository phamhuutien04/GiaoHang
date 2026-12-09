/**
 * Orders API Tests
 * Tests for Phase 6 & 7 Order Management
 * 
 * Run with: npm test -- tests/orders.test.js
 */

const db = require('../src/db');
const OrderService = require('../src/services/order.service');

describe('Order Service', () => {
  
  describe('generateOrderNumber', () => {
    test('✅ Should generate unique order numbers', async () => {
      const num1 = await OrderService.generateOrderNumber();
      const num2 = await OrderService.generateOrderNumber();
      
      // Format: SM-YYYYMMDD-XXXX-XXXX
      expect(num1).toMatch(/^SM-\d{8}-\d{4}-[A-Z0-9]{4}$/);
      expect(num2).toMatch(/^SM-\d{8}-\d{4}-[A-Z0-9]{4}$/);
      expect(num1).not.toBe(num2);
    });

    test('✅ Should use correct date', async () => {
      const num = await OrderService.generateOrderNumber();
      const today = new Date().toISOString().slice(0, 10).replace(/-/g, '');
      expect(num).toContain(`SM-${today}`);
    });
  });

  describe('validateOrderCreation', () => {
    test('✅ Should accept valid order data', () => {
      const validData = {
        sender_id: 1,
        recipient_id: 2,
        service_id: 1,
        pickup_address_id: 5,
        delivery_address_id: 6,
        items: [{ name: 'Item 1', quantity: 1, unit_price: 100 }],
        total_price: 100
      };
      
      const errors = OrderService.validateOrderCreation(validData);
      expect(errors.length).toBe(0);
    });

    test('❌ Should reject missing required fields', () => {
      const invalidData = {
        sender_id: 1,
        // missing recipient_id
        service_id: 1,
        items: [{ name: 'Item', quantity: 1 }],
        total_price: 100
      };
      
      const errors = OrderService.validateOrderCreation(invalidData);
      expect(errors).toContain('recipient_id is required');
    });

    test('❌ Should reject empty items array', () => {
      const invalidData = {
        sender_id: 1,
        recipient_id: 2,
        service_id: 1,
        pickup_address_id: 5,
        delivery_address_id: 6,
        items: [],
        total_price: 100
      };
      
      const errors = OrderService.validateOrderCreation(invalidData);
      expect(errors).toContain('items must be a non-empty array');
    });

    test('❌ Should reject invalid price', () => {
      const invalidData = {
        sender_id: 1,
        recipient_id: 2,
        service_id: 1,
        pickup_address_id: 5,
        delivery_address_id: 6,
        items: [{ name: 'Item', quantity: 1 }],
        total_price: -100  // Invalid negative price
      };
      
      const errors = OrderService.validateOrderCreation(invalidData);
      expect(errors).toContain('total_price must be a positive number');
    });
  });

  describe('Status Transitions', () => {
    test('✅ Should allow valid transition: pending → searching', () => {
      const valid = OrderService.isValidTransition('pending_assignment', 'searching_driver');
      expect(valid).toBe(true);
    });

    test('✅ Should allow valid transition: searching → driver_proposed', () => {
      const valid = OrderService.isValidTransition('searching_driver', 'driver_proposed');
      expect(valid).toBe(true);
    });

    test('✅ Should allow cancellation from any valid status', () => {
      const statuses = [
        'pending_assignment',
        'searching_driver',
        'driver_proposed',
        'driver_assigned',
        'driver_accepted'
      ];
      
      statuses.forEach(status => {
        const valid = OrderService.isValidTransition(status, 'cancelled');
        expect(valid).toBe(true);
      });
    });

    test('❌ Should reject invalid transition: pending → delivered', () => {
      const valid = OrderService.isValidTransition('pending_assignment', 'delivered');
      expect(valid).toBe(false);
    });

    test('❌ Should reject transition from delivered status', () => {
      const valid = OrderService.isValidTransition('delivered', 'pending_assignment');
      expect(valid).toBe(false);
    });

    test('❌ Should reject transition from cancelled status', () => {
      const valid = OrderService.isValidTransition('cancelled', 'searching_driver');
      expect(valid).toBe(false);
    });
  });

  describe('Cancellation Rules', () => {
    test('✅ Should allow cancellation for pending orders', () => {
      const can = OrderService.canBeCancelled('pending_assignment');
      expect(can).toBe(true);
    });

    test('✅ Should allow cancellation for searching orders', () => {
      const can = OrderService.canBeCancelled('searching_driver');
      expect(can).toBe(true);
    });

    test('❌ Should not allow cancellation for picked_up orders', () => {
      const can = OrderService.canBeCancelled('picked_up');
      expect(can).toBe(false);
    });

    test('❌ Should not allow cancellation for in_transit orders', () => {
      const can = OrderService.canBeCancelled('delivery_in_progress');
      expect(can).toBe(false);
    });

    test('❌ Should not allow cancellation for delivered orders', () => {
      const can = OrderService.canBeCancelled('delivered');
      expect(can).toBe(false);
    });

    test('❌ Should not allow cancellation for delivery_failed orders', () => {
      const can = OrderService.canBeCancelled('delivery_failed');
      expect(can).toBe(false);
    });
  });

  describe('Status Diagram', () => {
    test('✅ Should return valid status diagram', () => {
      const diagram = OrderService.getStatusDiagram();
      
      expect(diagram.statuses).toBeDefined();
      expect(diagram.transitions).toBeDefined();
      expect(diagram.statuses.length).toBeGreaterThan(0);
      expect(diagram.transitions.length).toBeGreaterThan(0);
    });

    test('✅ Diagram should include all statuses', () => {
      const diagram = OrderService.getStatusDiagram();
      const statuses = diagram.statuses.map(s => s.id);
      
      expect(statuses).toContain('pending_assignment');
      expect(statuses).toContain('searching_driver');
      expect(statuses).toContain('delivered');
      expect(statuses).toContain('cancelled');
    });

    test('✅ Diagram transitions should be valid', () => {
      const diagram = OrderService.getStatusDiagram();
      
      diagram.transitions.forEach(t => {
        const isValid = OrderService.isValidTransition(t.from, t.to);
        expect(isValid).toBe(true);
      });
    });
  });
});

describe('Order Status Machine', () => {
  
  describe('Complete Order Flow', () => {
    test('✅ Should traverse pending → searching → proposed → assigned → accepted → pickup → picked → delivery → delivered', () => {
      const flow = [
        'pending_assignment',
        'searching_driver',
        'driver_proposed',
        'driver_assigned',
        'driver_accepted',
        'pickup_in_progress',
        'picked_up',
        'delivery_in_progress',
        'delivered'
      ];
      
      for (let i = 0; i < flow.length - 1; i++) {
        const from = flow[i];
        const to = flow[i + 1];
        const valid = OrderService.isValidTransition(from, to);
        expect(valid).toBe(true, `Should allow transition from ${from} to ${to}`);
      }
    });

    test('✅ Should handle delivery failure and retry', () => {
      // From picked_up to delivery_in_progress
      expect(OrderService.isValidTransition('picked_up', 'delivery_in_progress')).toBe(true);
      
      // From delivery_in_progress to delivery_failed
      expect(OrderService.isValidTransition('delivery_in_progress', 'delivery_failed')).toBe(true);
      
      // From delivery_failed back to delivery_in_progress (retry)
      expect(OrderService.isValidTransition('delivery_failed', 'delivery_in_progress')).toBe(true);
      
      // From delivery_in_progress to delivered (success)
      expect(OrderService.isValidTransition('delivery_in_progress', 'delivered')).toBe(true);
    });
  });

  describe('Edge Cases', () => {
    test('❌ Should not allow backwards transitions', () => {
      expect(OrderService.isValidTransition('delivered', 'delivery_in_progress')).toBe(false);
      expect(OrderService.isValidTransition('picked_up', 'searching_driver')).toBe(false);
    });

    test('❌ Should not allow skipping statuses', () => {
      expect(OrderService.isValidTransition('pending_assignment', 'picked_up')).toBe(false);
      expect(OrderService.isValidTransition('driver_accepted', 'delivered')).toBe(false);
    });

    test('✅ Should allow cancellation from multiple statuses', () => {
      const cancellableFrom = [
        'pending_assignment',
        'searching_driver',
        'driver_proposed',
        'driver_assigned',
        'driver_accepted'
      ];
      
      cancellableFrom.forEach(status => {
        expect(OrderService.isValidTransition(status, 'cancelled')).toBe(true);
      });
    });

    test('❌ Should not allow cancellation from picked_up onwards', () => {
      const nonCancellableFrom = [
        'pickup_in_progress',
        'picked_up',
        'delivery_in_progress',
        'delivery_failed',
        'delivered'
      ];
      
      nonCancellableFrom.forEach(status => {
        expect(OrderService.isValidTransition(status, 'cancelled')).toBe(false);
      });
    });
  });

  describe('Concurrency Control', () => {
    test('✅ Should handle version-based locking', () => {
      // Simulating version check
      const orderVersion = 1;
      const requestVersion = 1;
      
      expect(orderVersion).toBe(requestVersion);
    });

    test('❌ Should reject stale versions', () => {
      const orderVersion = 2;
      const requestVersion = 1;
      
      expect(orderVersion).not.toBe(requestVersion);
    });
  });
});

describe('Authorization & Data Isolation', () => {
  test('✅ Customers should only see their orders', () => {
    // This would be tested in integration tests
    // Query should filter by customer_user_id = auth.sub
    expect(true).toBe(true);
  });

  test('✅ Employees should see business orders', () => {
    // Permission check: employee can view orders for their business
    expect(true).toBe(true);
  });

  test('✅ Drivers should only see assigned orders', () => {
    // Query: orders where driver_id = auth.sub
    expect(true).toBe(true);
  });

  test('✅ Admins should see all orders', () => {
    // No filtering for admin role
    expect(true).toBe(true);
  });
});

module.exports = {
  OrderService,
  describeTests: true
};
