const express = require('express');
const db = require('./db');
const { requireAuth } = require('./middleware/require-auth');
const { authorize } = require('./middleware/authorize');
const OrderService = require('./services/order.service');
const DriverMatchingService = require('./services/driver-matching.service');
const { packageFees } = require('./services/package-fees');
const { sharedRates, missingRateMessage } = require('./services/shared-rates');
const { deliveryDiscount } = require('./services/delivery-discount');
const { geocodeAddress } = require('./services/geocode');
const { getPricingSettings } = require('./services/system-settings');
const { spendCoinsForOrder, refundCoinsForOrder, ensureCoinTables } = require('./services/coins');
const { createNotification, notifyBusinessOwner } = require('./services/notifications');
const router = express.Router();

let paymentColsReady = false;
async function ensurePaymentColumns() {
  if (paymentColsReady) return;
  const [cols] = await db.execute(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'orders'
       AND COLUMN_NAME IN ('payment_method', 'payment_status', 'food_subtotal')`
  );
  const existing = new Set(cols.map(c => c.COLUMN_NAME));
  if (!existing.has('payment_method')) {
    await db.execute("ALTER TABLE orders ADD COLUMN payment_method VARCHAR(20) NOT NULL DEFAULT 'cod'");
  }
  if (!existing.has('payment_status')) {
    await db.execute("ALTER TABLE orders ADD COLUMN payment_status VARCHAR(20) NOT NULL DEFAULT 'unpaid'");
  }
  if (!existing.has('food_subtotal')) {
    await db.execute("ALTER TABLE orders ADD COLUMN food_subtotal DECIMAL(12,2) NOT NULL DEFAULT 0.00");
  }
  paymentColsReady = true;
}

/**
 * PHASE 6: ORDER MANAGEMENT FOR CUSTOMERS
 * 
 * Tính năng chính:
 * - Khách hàng tạo đơn hàng
 * - Xem chi tiết đơn hàng
 * - Xem danh sách đơn hàng
 * - Tìm kiếm đơn hàng
 * - Hủy đơn hàng
 * - Xem lịch sử trạng thái
 * 
 * Endpoints:
 * POST /api/orders - Tạo đơn hàng mới
 * GET /api/orders - Danh sách đơn hàng
 * GET /api/orders/:id - Chi tiết đơn hàng
 * GET /api/orders/search/:query - Tìm kiếm đơn hàng
 * PATCH /api/orders/:id/cancel - Hủy đơn hàng
 */

/**
 * Bản đồ chuyển trạng thái hợp lệ
 */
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

/**
 * Trạng thái có thể hủy
 */
const CANCELLABLE_STATUSES = [
  'pending_assignment',
  'searching_driver',
  'driver_proposed',
  'driver_assigned',
  'driver_accepted'
];

/**
 * Kiểm tra dữ liệu tạo đơn hàng
 */
function validateOrderData(data) {
  const errors = [];
  
  if (!data.sender_id) errors.push('sender_id (ID người gửi) bắt buộc');
  if (!data.recipient_id) errors.push('recipient_id (ID người nhận) bắt buộc');
  if (!data.service_id) errors.push('service_id (ID dịch vụ) bắt buộc');
  if (!data.pickup_address_id) errors.push('pickup_address_id (ID địa chỉ lấy hàng) bắt buộc');
  if (!data.delivery_address_id) errors.push('delivery_address_id (ID địa chỉ giao hàng) bắt buộc');
  
  if (!data.items || !Array.isArray(data.items) || data.items.length === 0) {
    errors.push('Đơn hàng phải có ít nhất 1 mục hàng');
  } else {
    data.items.forEach((item, idx) => {
      if (!item.name && !item.description) {
        errors.push(`Mục ${idx + 1}: cần có tên hoặc mô tả`);
      }
      if (typeof item.quantity !== 'number' || item.quantity <= 0) {
        errors.push(`Mục ${idx + 1}: số lượng phải là số dương`);
      }
      if (item.unit_price === undefined || typeof item.unit_price !== 'number') {
        errors.push(`Mục ${idx + 1}: giá đơn vị không hợp lệ`);
      }
    });
  }
  
  if (typeof data.total_price !== 'number' || data.total_price <= 0) {
    errors.push('Tổng giá phải là số dương');
  }
  
  if (data.weight && typeof data.weight !== 'number') {
    errors.push('Cân nặng phải là số');
  }
  
  return errors;
}

/**
 * POST /api/orders - TẠO ĐƠN HÀNG MỚI
 * Body: { sender_id, recipient_id, service_id, pickup_address_id, delivery_address_id, description, weight, items, total_price, base_price, additional_charges }
 * 
 * Quy tắc:
 * - Khách hàng chỉ có thể tạo đơn cho chính mình hoặc như người gửi
 * - Phải xác thực địa chỉ thuộc về người gửi/nhận
 * - Dịch vụ phải tồn tại và hoạt động
 * - Tạo số đơn duy nhất theo format: SM-{YYYYMMDD}-{SEQ}-{RANDOM}
 */
router.post('/', requireAuth, async (req, res, next) => {
  if (req.auth.role === 'admin') {
    return res.status(403).json({ message: 'Tài khoản quản trị chỉ dùng để quản lý đơn hàng.' });
  }
  try {
    // Current create-order UI uses a server-generated quote and supports
    // manually entered recipient addresses. Keep the legacy payload below for
    // older clients, but handle the quote-based contract first.
    if (req.body.quoteId || req.body.addressOnly === true) {
      const {
        quoteId,
        businessId = null,
        pickupAddressId = null,
        deliveryAddressId = null,
        pickupName,
        pickupPhone,
        pickupAddress,
        deliveryName,
        deliveryPhone,
        deliveryAddress,
        paymentMethod: rawPaymentMethod = 'cod',
        foodSubtotal: rawFoodSubtotal = 0,
        codAmount: rawCodAmount = 0,
        useCoins: rawUseCoins = false,
        package: pkg
      } = req.body;
      const useCoins = rawUseCoins === true;
      const paymentMethod = String(rawPaymentMethod || 'cod').trim().toLowerCase() === 'wallet'
        ? 'wallet'
        : 'cod';
      const foodSubtotal = Number.isFinite(Number(rawFoodSubtotal)) && Number(rawFoodSubtotal) > 0
        ? Math.round(Number(rawFoodSubtotal))
        : 0;
      const codAmount = Number.isFinite(Number(rawCodAmount)) && Number(rawCodAmount) > 0
        ? Math.min(50000000, Math.round(Number(rawCodAmount)))
        : 0;
      const savedCodAmount = codAmount > 0 ? codAmount : (paymentMethod === 'cod' ? foodSubtotal : 0);
      await ensurePaymentColumns();

      const cleanPickupAddress = typeof pickupAddress === 'string' ? pickupAddress.trim() : '';
      const cleanDeliveryAddress = typeof deliveryAddress === 'string' ? deliveryAddress.trim() : '';
      if (!cleanPickupAddress || !cleanDeliveryAddress ||
          cleanPickupAddress.length > 255 || cleanDeliveryAddress.length > 255) {
        return res.status(400).json({ message: 'Địa chỉ lấy và giao hàng bắt buộc' });
      }

      let quote;
      if (quoteId) {
        [[quote]] = await db.execute(
        `SELECT * FROM delivery_quotes
         WHERE quote_code = ? AND user_id = ? AND expires_at > NOW()
         LIMIT 1`,
        [quoteId, req.auth.sub]
        );
        if (!quote) {
          return res.status(404).json({ message: 'Báo giá không tồn tại hoặc đã hết hạn. Vui lòng tính giá lại.' });
        }
      } else {
        if (req.auth.role !== 'customer') {
          return res.status(403).json({ message: 'Chức năng này dành cho khách hàng.' });
        }
        const { serviceType } = req.body;
        const weight = Number(pkg?.weightKg);
        const description = typeof pkg?.description === 'string' ? pkg.description.trim() : '';
        const dimensions = [pkg?.lengthCm, pkg?.widthCm, pkg?.heightCm].map(Number);
        if (!['standard', 'express', 'overnight'].includes(serviceType) ||
            !Number.isFinite(weight) || weight <= 0 || weight > 2000 ||
            description.length < 2 || description.length > 500 ||
            dimensions.some(side => !Number.isFinite(side) || side <= 0 || side > 2000)) {
          return res.status(400).json({ message: 'Vui lòng kiểm tra dịch vụ và thông tin kiện hàng.' });
        }
        const [service] = await sharedRates(weight, serviceType);
        if (!service) return res.status(409).json({ message: missingRateMessage });
        const [banned] = await db.execute('SELECT name, keyword FROM prohibited_goods WHERE is_active=1');
        const matched = banned.find(item =>
          description.toLocaleLowerCase('vi').includes(String(item.keyword).toLocaleLowerCase('vi')));
        if (matched) {
          return res.status(422).json({ message: `Hàng hóa không nhận vận chuyển: ${matched.name}.` });
        }
        const point = value => typeof value?.latitude === 'number' && typeof value?.longitude === 'number' &&
          Number.isFinite(value.latitude) && Number.isFinite(value.longitude) &&
          Math.abs(value.latitude) <= 90 && Math.abs(value.longitude) <= 180;
        const pickupPoint = point(req.body.pickup) ? req.body.pickup : null;
        const deliveryPoint = point(req.body.delivery) ? req.body.delivery : null;
        if (pickupPoint && deliveryPoint) {
          return res.status(400).json({ message: 'Vui lòng tính cước theo quãng đường trước khi tạo đơn.' });
        }

        const pricingSettings = await getPricingSettings();
        const fees = packageFees(service, weight, dimensions, pricingSettings);
        const amount = fees.baseFee + fees.weightFee + fees.serviceSurcharge + fees.bulkySurcharge;
        const voucher = await deliveryDiscount(req.body.discountCode, amount);
        if (voucher.error) return res.status(422).json({ message: voucher.error });
        quote = {
          service_id: service.id,
          _service: service,
          _discountCode: req.body.discountCode,
          _baseWithoutDistance: amount,
          quoted_amount: amount - voucher.discount,
          pickup_latitude: pickupPoint?.latitude ?? null, pickup_longitude: pickupPoint?.longitude ?? null,
          delivery_latitude: deliveryPoint?.latitude ?? null, delivery_longitude: deliveryPoint?.longitude ?? null,
          package_data: { description, weightKg: weight },
        };
      }

      if ((quote.pickup_latitude == null || quote.pickup_longitude == null) &&
          businessId != null && Number.isSafeInteger(Number(businessId)) && Number(businessId) > 0) {
        const [[bizCoords]] = await db.execute(
          `SELECT a.latitude, a.longitude
           FROM businesses b
           JOIN addresses a ON a.user_id = b.owner_user_id
           WHERE b.id = ? AND a.latitude IS NOT NULL AND a.longitude IS NOT NULL
           ORDER BY a.is_default DESC, a.id DESC LIMIT 1`,
          [Number(businessId)]
        );
        if (bizCoords) {
          quote.pickup_latitude = Number(bizCoords.latitude);
          quote.pickup_longitude = Number(bizCoords.longitude);
        }
      }

      const [geoPickup, geoDelivery] = await Promise.all([
        quote.pickup_latitude == null || quote.pickup_longitude == null
          ? geocodeAddress(cleanPickupAddress)
          : Promise.resolve(null),
        quote.delivery_latitude == null || quote.delivery_longitude == null
          ? geocodeAddress(cleanDeliveryAddress)
          : Promise.resolve(null),
      ]);
      if (geoPickup) {
        quote.pickup_latitude = geoPickup.latitude;
        quote.pickup_longitude = geoPickup.longitude;
      }
      if (geoDelivery) {
        quote.delivery_latitude = geoDelivery.latitude;
        quote.delivery_longitude = geoDelivery.longitude;
      }

      if (quote.pickup_latitude != null && quote.pickup_longitude != null &&
          quote.delivery_latitude != null && quote.delivery_longitude != null) {
        const rad = v => Number(v) * Math.PI / 180;
        const dLat = rad(quote.delivery_latitude - quote.pickup_latitude);
        const dLon = rad(quote.delivery_longitude - quote.pickup_longitude);
        const a = Math.sin(dLat / 2) ** 2 +
          Math.cos(rad(quote.pickup_latitude)) * Math.cos(rad(quote.delivery_latitude)) *
          Math.sin(dLon / 2) ** 2;
        const distKm = 6371.0088 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        if (distKm > 30) {
          return res.status(400).json({
            message: `Khoảng cách giao hàng là ${distKm.toFixed(1)} km, vượt quá giới hạn tối đa 30 km.`,
          });
        }
        if (!quoteId && quote._service) {
          const distanceFee = Math.round(
            Math.max(0, distKm - Number(quote._service.included_distance_km || 0)) *
            Number(quote._service.per_km_fee || 0)
          );
          const beforeDiscount = Number(quote._baseWithoutDistance || 0) + distanceFee;
          const voucher = await deliveryDiscount(quote._discountCode, beforeDiscount);
          if (!voucher.error) {
            quote.quoted_amount = Math.max(0, beforeDiscount - voucher.discount);
          }
        }
      }

      let validBusinessId = null;
      if (businessId != null && Number.isSafeInteger(Number(businessId)) && Number(businessId) > 0) {
        const [[bizRow]] = await db.execute(
          "SELECT id FROM businesses WHERE id = ? AND status <> 'disabled' LIMIT 1",
          [Number(businessId)]
        );
        if (bizRow) validBusinessId = bizRow.id;
      }

      const packageData = typeof quote.package_data === 'string'
        ? JSON.parse(quote.package_data)
        : (quote.package_data || {});
      const description = String(pkg?.description || packageData.description || '').trim();
      const weight = Number(pkg?.weightKg || packageData.weightKg || quote.chargeable_weight_kg);
      const orderNumber = await OrderService.generateOrderNumber();
      let totalPayable = Math.round(Number(quote.quoted_amount || 0)) + foodSubtotal;
      let paymentStatus = 'unpaid';
      let orderId;
      let coinsUsed = 0;
      let coinsDiscount = 0;

      if (useCoins) {
        await ensureCoinTables();
      }

      if (paymentMethod === 'wallet') {
        let conn;
        try {
          conn = await db.getConnection();
          await conn.beginTransaction();
          let coinPreview = 0;
          if (useCoins) {
            await conn.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [req.auth.sub]);
            const [[cRow]] = await conn.execute('SELECT balance FROM user_coins WHERE user_id = ? FOR UPDATE', [req.auth.sub]);
            const avail = Number(cRow?.balance || 0);
            coinPreview = Math.min(avail, Math.floor(totalPayable / 1000));
            coinsDiscount = coinPreview * 1000;
            totalPayable = Math.max(0, totalPayable - coinsDiscount);
          }
          await conn.execute(
            "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
            [req.auth.sub]
          );
          const [[wallet]] = await conn.execute(
            'SELECT id, balance, status FROM wallets WHERE user_id = ? FOR UPDATE',
            [req.auth.sub]
          );
          const currentBalance = Number(wallet?.balance || 0);
          if (!wallet || wallet.status !== 'active') {
            await conn.rollback();
            return res.status(400).json({ message: 'Ví điện tử hiện không khả dụng.' });
          }
          if (currentBalance < totalPayable) {
            await conn.rollback();
            return res.status(400).json({
              message: `Số dư ví (${currentBalance.toLocaleString('vi-VN')} đ) không đủ để thanh toán ${totalPayable.toLocaleString('vi-VN')} đ. Vui lòng nạp thêm hoặc chọn thanh toán khi nhận hàng.`,
            });
          }
          paymentStatus = 'paid';
          const [orderResult] = await conn.execute(
            `INSERT INTO orders (
              order_code, customer_user_id, created_by_user_id, business_id,
              pickup_contact_name, pickup_contact_phone, pickup_address,
              pickup_latitude, pickup_longitude,
              delivery_contact_name, delivery_contact_phone, delivery_address,
              delivery_latitude, delivery_longitude,
              package_description, package_weight_kg, delivery_fee, cod_amount, food_subtotal,
              payment_method, payment_status,
              sender_user_id, service_id, pickup_address_id, delivery_address_id,
              base_price, additional_charges, total_price,
              status, current_status, version, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, 'pending', 'pending_assignment', 1, NOW())`,
            [
              orderNumber, req.auth.sub, req.auth.sub, validBusinessId,
              String(pickupName || 'Người gửi').trim(),
              typeof pickupPhone === 'string' ? pickupPhone.trim().slice(0, 30) : '',
              cleanPickupAddress,
              quote.pickup_latitude, quote.pickup_longitude,
              String(deliveryName || 'Người nhận').trim(),
              typeof deliveryPhone === 'string' ? deliveryPhone.trim().slice(0, 30) : '',
              cleanDeliveryAddress,
              quote.delivery_latitude, quote.delivery_longitude,
              description || null, Number.isFinite(weight) ? weight : null, quote.quoted_amount, savedCodAmount, foodSubtotal,
              'wallet', 'paid',
              req.auth.sub, quote.service_id, pickupAddressId || null, deliveryAddressId || null,
              quote.quoted_amount, totalPayable
            ]
          );
          orderId = orderResult.insertId;
          if (useCoins && coinPreview > 0) {
            const spent = await spendCoinsForOrder(conn, {
              userId: req.auth.sub,
              orderId,
              orderCode: orderNumber,
              maxDiscountVnd: coinPreview * 1000,
            });
            coinsUsed = spent.coinsUsed;
            coinsDiscount = spent.discountVnd;
          }
          if (totalPayable > 0) {
            const balanceAfter = currentBalance - totalPayable;
            await conn.execute('UPDATE wallets SET balance = ? WHERE id = ?', [balanceAfter, wallet.id]);
            await conn.execute(
              `INSERT INTO wallet_transactions
                (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
               VALUES (?, 'payment', ?, ?, ?, ?, 'order', ?, 'completed')`,
              [
                wallet.id,
                totalPayable,
                currentBalance,
                balanceAfter,
                `Thanh toán đơn ${orderNumber}`,
                orderId,
              ]
            );
          }
          await conn.commit();
          if (totalPayable > 0) {
            await createNotification({
              userId: req.auth.sub,
              role: 'customer',
              type: 'wallet',
              title: `Trừ ${totalPayable.toLocaleString('vi-VN')} đ thanh toán đơn ${orderNumber}`,
              body: `Đã thanh toán qua Ví ShipMatch. Số dư còn lại: ${(currentBalance - totalPayable).toLocaleString('vi-VN')} đ.`,
              orderId,
            });
          }
        } catch (err) {
          if (conn) await conn.rollback();
          throw err;
        } finally {
          if (conn) conn.release();
        }
      } else {
        let conn;
        try {
          conn = await db.getConnection();
          await conn.beginTransaction();
          let coinPreview = 0;
          if (useCoins) {
            await conn.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [req.auth.sub]);
            const [[cRow]] = await conn.execute('SELECT balance FROM user_coins WHERE user_id = ? FOR UPDATE', [req.auth.sub]);
            const avail = Number(cRow?.balance || 0);
            coinPreview = Math.min(avail, Math.floor(totalPayable / 1000));
            coinsDiscount = coinPreview * 1000;
            totalPayable = Math.max(0, totalPayable - coinsDiscount);
          }
          const [orderResult] = await conn.execute(
            `INSERT INTO orders (
              order_code, customer_user_id, created_by_user_id, business_id,
              pickup_contact_name, pickup_contact_phone, pickup_address,
              pickup_latitude, pickup_longitude,
              delivery_contact_name, delivery_contact_phone, delivery_address,
              delivery_latitude, delivery_longitude,
              package_description, package_weight_kg, delivery_fee, cod_amount, food_subtotal,
              payment_method, payment_status,
              sender_user_id, service_id, pickup_address_id, delivery_address_id,
              base_price, additional_charges, total_price,
              status, current_status, version, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, 'pending', 'pending_assignment', 1, NOW())`,
            [
              orderNumber, req.auth.sub, req.auth.sub, validBusinessId,
              String(pickupName || 'Người gửi').trim(),
              typeof pickupPhone === 'string' ? pickupPhone.trim().slice(0, 30) : '',
              cleanPickupAddress,
              quote.pickup_latitude, quote.pickup_longitude,
              String(deliveryName || 'Người nhận').trim(),
              typeof deliveryPhone === 'string' ? deliveryPhone.trim().slice(0, 30) : '',
              cleanDeliveryAddress,
              quote.delivery_latitude, quote.delivery_longitude,
              description || null, Number.isFinite(weight) ? weight : null, quote.quoted_amount, savedCodAmount, foodSubtotal,
              'cod', totalPayable === 0 ? 'paid' : 'unpaid',
              req.auth.sub, quote.service_id, pickupAddressId || null, deliveryAddressId || null,
              quote.quoted_amount, totalPayable
            ]
          );
          orderId = orderResult.insertId;
          if (useCoins && coinPreview > 0) {
            const spent = await spendCoinsForOrder(conn, {
              userId: req.auth.sub,
              orderId,
              orderCode: orderNumber,
              maxDiscountVnd: coinPreview * 1000,
            });
            coinsUsed = spent.coinsUsed;
            coinsDiscount = spent.discountVnd;
          }
          await conn.commit();
        } catch (err) {
          if (conn) await conn.rollback();
          throw err;
        } finally {
          if (conn) conn.release();
        }
      }
      if (description) {
        await db.execute(
          `INSERT INTO order_items (order_id, description, quantity, unit_weight_kg)
           VALUES (?, ?, 1, ?)`,
          [orderId, description.slice(0, 255), Number.isFinite(weight) ? weight : null]
        );
      }
      const isRide = /^\[đặt xe|^đặt xe|chuyến xe di chuyển|chuyến đi hành khách/i.test(description);
      await db.execute(
        `INSERT INTO order_status_transitions
          (order_id, from_status, to_status, changed_by, changed_by_role, reason, created_at)
         VALUES (?, NULL, 'pending_assignment', ?, 'customer', ?, NOW())`,
        [orderId, req.auth.sub, isRide ? 'Đặt chuyến xe thành công' : 'Đơn hàng được tạo']
      );

      const canMatchDriver = Boolean(quoteId) ||
        (quote.pickup_latitude != null && quote.pickup_longitude != null);
      const matchedDriver = canMatchDriver
        ? await DriverMatchingService.proposeNearestDriver(orderId)
        : null;

      await createNotification({
        userId: req.auth.sub,
        role: 'customer',
        type: 'order',
        title: isRide
          ? `Đã đặt chuyến xe ${orderNumber}`
          : (validBusinessId ? `Đã đặt đồ ăn ${orderNumber}` : `Đã tạo đơn giao hàng ${orderNumber}`),
        body: matchedDriver
          ? 'Hệ thống đã tìm thấy tài xế gần nhất và gửi yêu cầu nhận đơn.'
          : 'Đơn của bạn đang tìm tài xế gần nhất.',
        orderId,
      });
      if (validBusinessId) {
        await notifyBusinessOwner(validBusinessId, {
          type: 'order',
          title: `Đơn đặt món mới ${orderNumber}`,
          body: `${description ? description.slice(0, 120) : 'Khách vừa đặt món mới'} · Đang tìm shipper đến quán lấy món.`,
          orderId,
        });
      }

      return res.status(201).json({
        message: isRide ? 'Đặt chuyến xe thành công' : 'Đơn hàng được tạo thành công',
        order: {
          id: orderId,
          order_number: orderNumber,
          total_price: Number(quote.quoted_amount),
          current_status: canMatchDriver
            ? (matchedDriver ? 'driver_proposed' : 'searching_driver')
            : 'pending_assignment',
          matched_driver: matchedDriver
        }
      });
    }

    const { sender_id, recipient_id, service_id, pickup_address_id, delivery_address_id, description, weight, items, total_price, base_price, additional_charges } = req.body;
    
    // Kiểm tra dữ liệu
    const errors = validateOrderData({ sender_id, recipient_id, service_id, pickup_address_id, delivery_address_id, items, total_price });
    if (errors.length > 0) {
      return res.status(400).json({ message: 'Lỗi xác thực dữ liệu', errors });
    }

    // Khách hàng chỉ có thể tạo đơn cho chính mình
    const customer_user_id = req.auth.sub;
    if (sender_id !== customer_user_id) {
      return res.status(403).json({ message: 'Bạn chỉ có thể tạo đơn hàng cho chính mình' });
    }

    // Xác thực địa chỉ lấy hàng
    const [[senderAddr]] = await db.execute(
      'SELECT id FROM addresses WHERE id = ? AND user_id = ? LIMIT 1',
      [pickup_address_id, sender_id]
    );
    if (!senderAddr) {
      return res.status(400).json({ message: 'Địa chỉ lấy hàng không hợp lệ' });
    }

    // Xác thực địa chỉ giao hàng
    const [[recipientAddr]] = await db.execute(
      'SELECT id FROM addresses WHERE id = ? AND user_id = ? LIMIT 1',
      [delivery_address_id, recipient_id]
    );
    if (!recipientAddr) {
      return res.status(400).json({ message: 'Địa chỉ giao hàng không hợp lệ' });
    }

    // Xác thực dịch vụ
    const [[service]] = await db.execute(
      'SELECT id, base_fee FROM service_pricing WHERE id = ? AND is_active = 1 LIMIT 1',
      [service_id]
    );
    if (!service) {
      return res.status(400).json({ message: 'Dịch vụ không hợp lệ' });
    }

    // Tạo số đơn duy nhất
    const order_number = await OrderService.generateOrderNumber();

    // Tạo đơn hàng
    const [orderResult] = await db.execute(
      `INSERT INTO orders (
        order_code, order_number, customer_user_id, created_by_user_id,
        sender_user_id, recipient_user_id, service_id,
        pickup_address_id, delivery_address_id,
        package_description, package_weight_kg,
        base_price, additional_charges, total_price,
        current_status, version, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW(), NOW())`,
      [
        order_number, order_number, customer_user_id, customer_user_id,
        sender_id, recipient_id, service_id,
        pickup_address_id, delivery_address_id,
        description || null, weight || null,
        base_price || service.base_fee || 0, 
        additional_charges || 0, 
        total_price || service.base_fee || 0,
        'pending_assignment',
        1
      ]
    );

    const order_id = orderResult.insertId;

    // Thêm các mục hàng
    for (const item of items) {
      await db.execute(
        `INSERT INTO order_items (order_id, description, quantity, unit_price, total_item_price, created_at)
         VALUES (?, ?, ?, ?, ?, NOW())`,
        [order_id, item.name || item.description, item.quantity || 1, item.unit_price || 0, (item.quantity || 1) * (item.unit_price || 0)]
      );
    }

    // Ghi lại chuyển đổi trạng thái
    await db.execute(
      `INSERT INTO order_status_transitions (order_id, from_status, to_status, changed_by, changed_by_role, reason, created_at)
       VALUES (?, NULL, ?, ?, ?, ?, NOW())`,
      [order_id, 'pending_assignment', customer_user_id, 'customer', 'Đơn hàng được tạo']
    );

    return res.status(201).json({
      message: 'Đơn hàng được tạo thành công',
      order: {
        id: order_id,
        order_number: order_number,
        total_price: total_price,
        current_status: 'pending_assignment',
        created_at: new Date().toISOString()
      }
    });

  } catch (error) {
    console.error('Lỗi tạo đơn hàng:', error);
    return next(error);
  }
});

/**
 * GET /api/orders - DANH SÁCH ĐƠN HÀNG
 * Query: page=1, limit=20, status=pending_assignment, search=SM-
 * 
 * Chỉ trả về đơn hàng của khách hàng hiện tại
 */
router.get('/', requireAuth, async (req, res, next) => {
  try {
    const page = Math.max(1, parseInt(req.query.page) || 1);
    const limit = Math.min(100, parseInt(req.query.limit) || 20);
    const offset = (page - 1) * limit;
    const status = req.query.status || null;
    const search = req.query.search || null;

    let where = 'WHERE o.customer_user_id = ?';
    const params = [req.auth.sub];

    if (status) {
      where += ' AND o.current_status = ?';
      params.push(status);
    }

    if (search) {
      where += ' AND o.order_code LIKE ?';
      const searchTerm = `%${search}%`;
      params.push(searchTerm);
    }

    // Lấy tổng số
    const [[{ total }]] = await db.execute(
      `SELECT COUNT(*) as total FROM orders o ${where}`,
      params
    );

    // Lấy danh sách có phân trang
    const [orders] = await db.execute(
      `SELECT o.id, o.order_code, o.order_code AS order_number,
              COALESCE(o.current_status, o.status, 'pending_assignment') AS current_status,
              CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS total_price,
              o.pickup_contact_name, o.pickup_address,
              o.delivery_contact_name, o.delivery_address,
              o.package_description,
              o.pickup_latitude, o.pickup_longitude,
              o.delivery_latitude, o.delivery_longitude,
              u.full_name AS driver_name, dp.vehicle_plate AS driver_plate,
              (SELECT CAST(JSON_UNQUOTE(JSON_EXTRACT(h.assignment_data,'$.distanceKm')) AS DOUBLE)
               FROM driver_assignment_history h WHERE h.order_id=o.id ORDER BY h.id DESC LIMIT 1) AS driver_distance_km,
              (SELECT CAST(JSON_UNQUOTE(JSON_EXTRACT(h.assignment_data,'$.etaMinutes')) AS UNSIGNED)
               FROM driver_assignment_history h WHERE h.order_id=o.id ORDER BY h.id DESC LIMIT 1) AS driver_eta_minutes,
              o.created_at, o.created_at AS updated_at
       FROM orders o
       LEFT JOIN users u ON u.id=o.assigned_driver_user_id
       LEFT JOIN driver_profiles dp ON dp.user_id=o.assigned_driver_user_id
       ${where}
       ORDER BY o.created_at DESC
       LIMIT ? OFFSET ?`,
      [...params, limit, offset]
    );

    return res.json({
      message: 'Lấy danh sách đơn hàng thành công',
      orders,
      pagination: {
        page,
        limit,
        total,
        pages: Math.ceil(total / limit)
      }
    });

  } catch (error) {
    console.error('Lỗi lấy danh sách đơn hàng:', error);
    return next(error);
  }
});

/**
 * GET /api/orders/:id - CHI TIẾT ĐƠN HÀNG
 * 
 * Trả về:
 * - Thông tin đơn hàng
 * - Danh sách các mục hàng
 * - Lịch sử chuyển đổi trạng thái
 * - Ghi chú
 */
router.get('/:id', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;

    // Lấy đơn hàng (chỉ của khách hàng hiện tại) kèm vị trí & thông tin tài xế
    const [[order]] = await db.execute(
      `SELECT o.*,
              s.full_name as sender_name, s.email as sender_email,
              r.full_name as recipient_name, r.email as recipient_email,
              d.full_name as driver_name,
              dp.vehicle_plate as driver_plate,
              CAST(dp.rating AS DOUBLE) as driver_rating,
              CAST(dp.current_latitude AS DOUBLE) as driver_latitude,
              CAST(dp.current_longitude AS DOUBLE) as driver_longitude,
              dp.last_location_at as driver_last_location_at
       FROM orders o
       LEFT JOIN users s ON o.sender_user_id = s.id
       LEFT JOIN users r ON o.recipient_user_id = r.id
       LEFT JOIN users d ON o.assigned_driver_user_id = d.id
       LEFT JOIN driver_profiles dp ON dp.user_id = o.assigned_driver_user_id
       WHERE o.id = ? AND o.customer_user_id = ?`,
      [orderId, req.auth.sub]
    );

    if (!order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng' });
    }

    // Lấy các mục hàng
    const [items] = await db.execute(
      `SELECT id, description, quantity, unit_weight_kg, unit_value
       FROM order_items WHERE order_id = ?`,
      [orderId]
    );

    // Lấy lịch sử chuyển đổi trạng thái
    const [transitions] = await db.execute(
      `SELECT ost.id, ost.from_status, ost.to_status, ost.reason, ost.notes,
              u.id as changed_by_id, u.full_name as changed_by_name, u.role as changed_by_role,
              ost.created_at
       FROM order_status_transitions ost
       LEFT JOIN users u ON ost.changed_by = u.id
       WHERE ost.order_id = ?
       ORDER BY ost.created_at ASC`,
      [orderId]
    );

    // Lấy ghi chú
    const [notes] = await db.execute(
      `SELECT ordn.id, ordn.content, u.full_name as created_by_name, u.role as created_by_role, ordn.created_at
       FROM order_notes ordn
       LEFT JOIN users u ON ordn.created_by = u.id
       WHERE ordn.order_id = ?
       ORDER BY ordn.created_at DESC`,
      [orderId]
    );

    // Lấy đánh giá của khách hàng cho đơn này (nếu có)
    const [[review]] = await db.execute(
      `SELECT id, rating, comment, created_at
       FROM reviews
       WHERE order_id = ? AND reviewer_user_id = ?
       LIMIT 1`,
      [orderId, req.auth.sub]
    );

    return res.json({
      message: 'Chi tiết đơn hàng',
      order,
      items,
      transitions,
      notes,
      review: review || null
    });

  } catch (error) {
    console.error('Lỗi lấy chi tiết đơn hàng:', error);
    return next(error);
  }
});

/**
 * GET /api/orders/search/:query - TÌM KIẾM ĐƠN HÀNG
 * Query: q=SM-2026 hoặc /search/SM-2026
 */
router.get('/search/:query', requireAuth, async (req, res, next) => {
  try {
    const query = req.params.query || req.query.q || '';

    if (!query || query.length < 3) {
      return res.status(400).json({ message: 'Từ khóa tìm kiếm phải ít nhất 3 ký tự' });
    }

    const searchTerm = `%${query}%`;
    const [results] = await db.execute(
      `SELECT id, order_code, order_code AS order_number,
              COALESCE(current_status, status, 'pending_assignment') AS current_status,
              CAST(COALESCE(total_price, delivery_fee, 0) AS DOUBLE) AS total_price,
              pickup_contact_name, pickup_address,
              delivery_contact_name, delivery_address,
              package_description,
              pickup_latitude, pickup_longitude,
              delivery_latitude, delivery_longitude,
              created_at, created_at AS updated_at
       FROM orders
       WHERE customer_user_id = ? AND order_code LIKE ?
       ORDER BY created_at DESC
       LIMIT 20`,
      [req.auth.sub, searchTerm]
    );

    return res.json({
      message: 'Kết quả tìm kiếm',
      results
    });

  } catch (error) {
    console.error('Lỗi tìm kiếm đơn hàng:', error);
    return next(error);
  }
});

/**
 * PATCH /api/orders/:id/cancel - HỦY ĐƠN HÀNG
 * Body: { reason: string }
 * 
 * Quy tắc:
 * - Chỉ chủ đơn hàng có thể hủy
 * - Chỉ hủy được khi ở trạng thái hợp lệ
 * - Sử dụng optimistic locking (versioning)
 */
router.patch('/:id/cancel', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const { reason } = req.body;

    if (!reason) {
      return res.status(400).json({ message: 'Lý do hủy bắt buộc' });
    }

    // Lấy đơn hàng
    await ensurePaymentColumns();
    const [[order]] = await db.execute(
      `SELECT id, order_code, customer_user_id, current_status, version,
              payment_method, payment_status, CAST(COALESCE(total_price, delivery_fee, 0) AS DOUBLE) AS total_price
       FROM orders WHERE id = ? AND customer_user_id = ?`,
      [orderId, req.auth.sub]
    );

    if (!order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng' });
    }

    // Kiểm tra trạng thái có thể hủy
    if (!CANCELLABLE_STATUSES.includes(order.current_status)) {
      return res.status(400).json({
        message: `Không thể hủy đơn hàng với trạng thái: ${order.current_status}`,
        current_status: order.current_status
      });
    }

    // Cập nhật với optimistic locking
    const [updateResult] = await db.execute(
      `UPDATE orders 
       SET current_status = ?, status='cancelled', cancelled_at = NOW(), cancelled_reason = ?, cancelled_by = ?, version = version + 1
       WHERE id = ? AND version = ? AND current_status = ?`,
      ['cancelled', reason, req.auth.sub, orderId, order.version, order.current_status]
    );

    if (updateResult.affectedRows === 0) {
      return res.status(409).json({ message: 'Đơn hàng được thay đổi bởi yêu cầu khác. Vui lòng thử lại.' });
    }

    await db.execute(
      `UPDATE driver_assignments SET is_current=0
       WHERE order_id=? AND is_current=1`,
      [orderId]
    );
    await db.execute(
      `UPDATE driver_assignment_history SET assignment_status='cancelled'
       WHERE order_id=? AND assignment_status IN ('proposed','accepted')`,
      [orderId]
    );

    // Ghi lại chuyển đổi trạng thái
    await db.execute(
      `INSERT INTO order_status_transitions (order_id, from_status, to_status, changed_by, changed_by_role, reason, created_at)
       VALUES (?, ?, ?, ?, ?, ?, NOW())`,
      [orderId, order.current_status, 'cancelled', req.auth.sub, 'customer', reason]
    );

    let refundedAmount = 0;
    if (order.payment_method === 'wallet' && order.payment_status === 'paid' && Number(order.total_price) > 0) {
      let conn;
      try {
        conn = await db.getConnection();
        await conn.beginTransaction();
        await conn.execute(
          "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
          [req.auth.sub]
        );
        const [[wallet]] = await conn.execute(
          'SELECT id, balance FROM wallets WHERE user_id = ? FOR UPDATE',
          [req.auth.sub]
        );
        if (wallet) {
          const before = Number(wallet.balance || 0);
          const amount = Number(order.total_price);
          const after = before + amount;
          await conn.execute('UPDATE wallets SET balance = ? WHERE id = ?', [after, wallet.id]);
          await conn.execute(
            `INSERT INTO wallet_transactions
              (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
             VALUES (?, 'refund', ?, ?, ?, ?, 'order', ?, 'completed')`,
            [wallet.id, amount, before, after, `Hoàn tiền hủy đơn ${order.order_code || '#' + order.id}`, order.id]
          );
          await conn.execute("UPDATE orders SET payment_status = 'refunded' WHERE id = ?", [order.id]);
          refundedAmount = amount;
        }
        await conn.commit();
      } catch (e) {
        if (conn) await conn.rollback();
        throw e;
      } finally {
        if (conn) conn.release();
      }
    }

    // Hoàn lại xu nếu đơn có sử dụng xu giảm giá
    const refundedCoins = await refundCoinsForOrder(null, {
      userId: req.auth.sub,
      orderId: order.id,
      orderCode: order.order_code,
    });

    await createNotification({
      userId: req.auth.sub,
      role: 'customer',
      type: refundedAmount > 0 || refundedCoins > 0 ? 'wallet' : 'warning',
      title: `Đã hủy đơn ${order.order_code || '#' + order.id}`,
      body: refundedAmount > 0 || refundedCoins > 0
        ? [
            refundedAmount > 0 ? `Hoàn ${refundedAmount.toLocaleString('vi-VN')} đ vào ví.` : '',
            refundedCoins > 0 ? `Hoàn ${refundedCoins} xu thưởng.` : '',
          ].filter(Boolean).join(' ')
        : `Lý do: ${reason}`,
      orderId: order.id,
    });
    if (order.business_id) {
      await notifyBusinessOwner(order.business_id, {
        type: 'warning',
        title: `Khách đã hủy đơn ${order.order_code || '#' + order.id}`,
        body: `Lý do: ${reason}`,
        orderId: order.id,
      });
    }

    return res.json({
      message: refundedAmount > 0
        ? `Đã hủy đơn và hoàn ${refundedAmount.toLocaleString('vi-VN')} đ về ví${refundedCoins > 0 ? ` (+${refundedCoins} xu)` : ''}.`
        : (refundedCoins > 0
            ? `Đã hủy đơn và hoàn lại ${refundedCoins} xu.`
            : 'Đơn hàng hủy thành công'),
      order: {
        id: orderId,
        current_status: 'cancelled',
        cancelled_at: new Date().toISOString()
      },
      transition: {
        from_status: order.current_status,
        to_status: 'cancelled',
        reason
      }
    });

  } catch (error) {
    console.error('Lỗi hủy đơn hàng:', error);
    return next(error);
  }
});

/**
 * ========================================
 * PHASE 7: QUẢN LÝ TRẠNG THÁI & LỊCH SỬ
 * ========================================
 */

/**
 * POST /api/orders/:id/status - CẬP NHẬT TRẠNG THÁI ĐƠN HÀNG
 * Body: { new_status: string, reason: string, notes: string }
 * 
 * Chỉ admin/employee có quyền
 */
router.post('/:id/status', requireAuth, authorize(['admin', 'employee']), async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const { new_status, reason, notes } = req.body;

    if (!new_status) {
      return res.status(400).json({ message: 'Trạng thái mới bắt buộc' });
    }

    // Lấy đơn hàng
    const [[order]] = await db.execute(
      `SELECT id, current_status, version FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng' });
    }

    // Kiểm tra chuyển đổi hợp lệ
    const validTransitions = VALID_TRANSITIONS[order.current_status] || [];
    if (!validTransitions.includes(new_status)) {
      return res.status(400).json({
        message: `Chuyển đổi trạng thái không hợp lệ`,
        current_status: order.current_status,
        valid_transitions: validTransitions
      });
    }

    // Cập nhật với versioning
    const [updateResult] = await db.execute(
      `UPDATE orders 
       SET current_status = ?, version = version + 1, updated_at = NOW()
       WHERE id = ? AND version = ? AND current_status = ?`,
      [new_status, orderId, order.version, order.current_status]
    );

    if (updateResult.affectedRows === 0) {
      return res.status(409).json({ message: 'Đơn hàng được thay đổi bởi yêu cầu khác. Vui lòng thử lại.' });
    }

    // Ghi lại chuyển đổi
    const [transitionResult] = await db.execute(
      `INSERT INTO order_status_transitions (order_id, from_status, to_status, changed_by, changed_by_role, reason, notes, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, NOW())`,
      [orderId, order.current_status, new_status, req.auth.sub, req.auth.role, reason, notes]
    );

    return res.json({
      message: 'Trạng thái cập nhật thành công',
      transition: {
        id: transitionResult.insertId,
        from_status: order.current_status,
        to_status: new_status,
        changed_by: req.auth.sub,
        changed_at: new Date().toISOString(),
        reason,
        notes
      },
      order: {
        id: orderId,
        current_status: new_status,
        version: order.version + 1
      }
    });

  } catch (error) {
    console.error('Lỗi cập nhật trạng thái:', error);
    return next(error);
  }
});

/**
 * GET /api/orders/:id/transitions - LỊCH SỬ CHUYỂN ĐỔI TRẠNG THÁI
 */
router.get('/:id/transitions', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;

    // Xác thực quyền truy cập
    const [[order]] = await db.execute(
      `SELECT id, customer_user_id FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order || (Number(order.customer_user_id) !== Number(req.auth.sub) && req.auth.role !== 'admin' && req.auth.role !== 'employee')) {
      return res.status(403).json({ message: 'Truy cập bị từ chối' });
    }

    const [transitions] = await db.execute(
      `SELECT ost.id, ost.from_status, ost.to_status, ost.reason, ost.notes,
              u.id as changed_by_id, u.full_name as changed_by_name, u.role as changed_by_role,
              ost.created_at
       FROM order_status_transitions ost
       LEFT JOIN users u ON ost.changed_by = u.id
       WHERE ost.order_id = ?
       ORDER BY ost.created_at ASC`,
      [orderId]
    );

    return res.json({
      message: 'Lịch sử chuyển đổi trạng thái',
      transitions
    });

  } catch (error) {
    console.error('Lỗi lấy lịch sử chuyển đổi:', error);
    return next(error);
  }
});

/**
 * POST /api/orders/:id/notes - THÊM GHI CHÚ
 * Body: { note: string }
 */
router.post('/:id/notes', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const { note } = req.body;

    if (!note || note.trim().length === 0) {
      return res.status(400).json({ message: 'Ghi chú không được trống' });
    }

    // Xác thực quyền truy cập
    const [[order]] = await db.execute(
      `SELECT id, customer_user_id FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order || (Number(order.customer_user_id) !== Number(req.auth.sub) && req.auth.role !== 'admin' && req.auth.role !== 'employee')) {
      return res.status(403).json({ message: 'Truy cập bị từ chối' });
    }

    const [result] = await db.execute(
      `INSERT INTO order_notes (order_id, content, created_by, created_by_role, created_at)
       VALUES (?, ?, ?, ?, NOW())`,
      [orderId, note, req.auth.sub, req.auth.role]
    );

    return res.status(201).json({
      message: 'Ghi chú được thêm thành công',
      note: {
        id: result.insertId,
        content: note,
        created_by: req.auth.sub,
        created_at: new Date().toISOString()
      }
    });

  } catch (error) {
    console.error('Lỗi thêm ghi chú:', error);
    return next(error);
  }
});

/**
 * GET /api/orders/:id/notes - LẤY TẤT CẢ GHI CHÚ
 */
router.get('/:id/notes', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;

    // Xác thực quyền truy cập
    const [[order]] = await db.execute(
      `SELECT id, customer_user_id FROM orders WHERE id = ?`,
      [orderId]
    );

    if (!order || (Number(order.customer_user_id) !== Number(req.auth.sub) && req.auth.role !== 'admin' && req.auth.role !== 'employee')) {
      return res.status(403).json({ message: 'Truy cập bị từ chối' });
    }

    const [notes] = await db.execute(
      `SELECT ordn.id, ordn.content, u.full_name as created_by_name, u.role as created_by_role, ordn.created_at
       FROM order_notes ordn
       LEFT JOIN users u ON ordn.created_by = u.id
       WHERE ordn.order_id = ?
       ORDER BY ordn.created_at DESC`,
      [orderId]
    );

    return res.json({
      message: 'Danh sách ghi chú',
      notes
    });

  } catch (error) {
    console.error('Lỗi lấy ghi chú:', error);
    return next(error);
  }
});

/**
 * POST /api/orders/:id/review - KHÁCH HÀNG ĐÁNH GIÁ TÀI XẾ SAU KHI GIAO
 */
router.post('/:id/review', requireAuth, async (req, res, next) => {
  try {
    const orderId = req.params.id;
    const rating = Number(req.body?.rating);
    const comment = typeof req.body?.comment === 'string'
      ? req.body.comment.trim().slice(0, 1000)
      : '';

    if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
      return res.status(400).json({ message: 'Vui lòng chọn số sao từ 1 đến 5.' });
    }

    const [[order]] = await db.execute(
      `SELECT id, customer_user_id, assigned_driver_user_id, current_status
       FROM orders WHERE id = ? AND customer_user_id = ?`,
      [orderId, req.auth.sub]
    );

    if (!order) {
      return res.status(404).json({ message: 'Không tìm thấy đơn hàng.' });
    }
    if (order.current_status !== 'delivered') {
      return res.status(409).json({ message: 'Chỉ có thể đánh giá sau khi đơn hàng đã giao thành công.' });
    }
    if (!order.assigned_driver_user_id) {
      return res.status(409).json({ message: 'Đơn hàng chưa có thông tin tài xế để đánh giá.' });
    }

    const [[existing]] = await db.execute(
      'SELECT id FROM reviews WHERE order_id = ? AND reviewer_user_id = ? LIMIT 1',
      [order.id, req.auth.sub]
    );
    if (existing) {
      return res.status(409).json({ message: 'Bạn đã đánh giá tài xế cho đơn hàng này rồi.' });
    }

    const [insertResult] = await db.execute(
      `INSERT INTO reviews (order_id, reviewer_user_id, reviewed_user_id, rating, comment)
       VALUES (?, ?, ?, ?, ?)`,
      [order.id, req.auth.sub, order.assigned_driver_user_id, rating, comment || null]
    );

    const [[avgRow]] = await db.execute(
      'SELECT ROUND(AVG(rating), 2) AS avgRating FROM reviews WHERE reviewed_user_id = ?',
      [order.assigned_driver_user_id]
    );
    if (avgRow?.avgRating != null) {
      await db.execute(
        'UPDATE driver_profiles SET rating = ? WHERE user_id = ?',
        [avgRow.avgRating, order.assigned_driver_user_id]
      );
    }

    return res.status(201).json({
      message: 'Cảm ơn bạn đã đánh giá tài xế!',
      review: {
        id: insertResult.insertId,
        rating,
        comment: comment || null,
        created_at: new Date().toISOString(),
      },
      driverRating: avgRow?.avgRating != null ? Number(avgRow.avgRating) : rating,
    });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ message: 'Bạn đã đánh giá tài xế cho đơn hàng này rồi.' });
    }
    return next(error);
  }
});

module.exports = router;
