const db = require('../db');
const { geocodeAddress } = require('./geocode');
const { createNotification } = require('./notifications');

const haversineKm = (lat1, lon1, lat2, lon2) => {
  const rad = value => Number(value) * Math.PI / 180;
  const dLat = rad(Number(lat2) - Number(lat1));
  const dLon = rad(Number(lon2) - Number(lon1));
  const a = Math.sin(dLat / 2) ** 2
    + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 6371.0088 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
};

async function proposeNearestDriver(orderId) {
  const [[order]] = await db.execute(
    `SELECT id, pickup_address, pickup_latitude, pickup_longitude, current_status
     FROM orders WHERE id=? LIMIT 1`,
    [orderId]
  );
  if (!order) return null;
  if (order.pickup_latitude == null || order.pickup_longitude == null) {
    if (!order.pickup_address) return null;
    const geo = await geocodeAddress(order.pickup_address);
    if (!geo) return null;
    order.pickup_latitude = geo.latitude;
    order.pickup_longitude = geo.longitude;
    await db.execute(
      'UPDATE orders SET pickup_latitude=?, pickup_longitude=? WHERE id=? AND pickup_latitude IS NULL',
      [geo.latitude, geo.longitude, order.id]
    ).catch(() => {});
  }

  const [drivers] = await db.execute(
    `SELECT dp.user_id, dp.current_latitude, dp.current_longitude, dp.rating,
            u.full_name, dp.vehicle_type, dp.vehicle_plate
     FROM driver_profiles dp
     JOIN users u ON u.id=dp.user_id AND u.status='active'
     WHERE dp.is_available=1 AND dp.approval_status='approved'
       AND dp.current_latitude IS NOT NULL AND dp.current_longitude IS NOT NULL
       AND (dp.last_location_at IS NULL OR dp.last_location_at >= DATE_SUB(NOW(), INTERVAL 15 MINUTE))
       AND NOT EXISTS (
         SELECT 1 FROM orders busy
         WHERE busy.assigned_driver_user_id=dp.user_id
           AND COALESCE(busy.current_status,'') IN
             ('driver_proposed','driver_assigned','driver_accepted','pickup_in_progress','picked_up','delivery_in_progress','return_in_progress')
       )
       AND NOT EXISTS (
         SELECT 1 FROM driver_assignment_history skipped
         WHERE skipped.order_id=? AND skipped.driver_user_id=dp.user_id
           AND skipped.assignment_status IN ('rejected','cancelled')
       )`,
    [orderId]
  );

  const candidates = drivers
    .map(driver => ({
      ...driver,
      distanceKm: haversineKm(
        order.pickup_latitude, order.pickup_longitude,
        driver.current_latitude, driver.current_longitude
      )
    }))
    .filter(driver => driver.distanceKm <= 5)
    .sort((a, b) => a.distanceKm - b.distanceKm || Number(b.rating) - Number(a.rating));

  if (!candidates.length) {
    await db.execute(
      `UPDATE orders SET status='matching',current_status='searching_driver'
       WHERE id=? AND assigned_driver_user_id IS NULL`,
      [orderId]
    );
    return null;
  }

  const driver = candidates[0];
  const etaMinutes = Math.max(2, Math.ceil(driver.distanceKm / 25 * 60));
  const assignmentData = JSON.stringify({
    distanceKm: Number(driver.distanceKm.toFixed(2)),
    etaMinutes,
    searchRadiusKm: 5
  });

  await db.execute('UPDATE driver_assignments SET is_current=0 WHERE order_id=?', [orderId]);
  await db.execute(
    `INSERT INTO driver_assignments(order_id,driver_user_id,is_current)
     VALUES(?,?,1)`,
    [orderId, driver.user_id]
  );
  await db.execute(
    `INSERT INTO driver_assignment_history
      (order_id,driver_user_id,assignment_status,assignment_data)
     VALUES(?,?,'proposed',?)`,
    [orderId, driver.user_id, assignmentData]
  );
  await db.execute(
    `UPDATE orders SET assigned_driver_user_id=?,status='matching',current_status='driver_proposed'
     WHERE id=?`,
    [driver.user_id, orderId]
  );
  await db.execute(
    `INSERT INTO order_status_transitions
      (order_id,from_status,to_status,changed_by,changed_by_role,reason,data)
     VALUES(?,'searching_driver','driver_proposed',?,'system','Đã tìm thấy tài xế gần nhất',?)`,
    [orderId, driver.user_id, assignmentData]
  );
  await createNotification({
    userId: driver.user_id,
    role: 'driver',
    type: 'order',
    title: 'Có đơn mới gần bạn',
    body: `Cách bạn ${Number(driver.distanceKm).toFixed(1)} km (ước tính ${etaMinutes} phút đến điểm lấy). Mở Tổng quan để nhận đơn.`,
    orderId,
  });
  return { ...driver, distanceKm: Number(driver.distanceKm.toFixed(2)), etaMinutes };
}

async function matchWaitingOrders() {
  const [orders] = await db.execute(
    `SELECT id FROM orders
     WHERE assigned_driver_user_id IS NULL
       AND COALESCE(current_status,'') IN ('pending_assignment','searching_driver')
     ORDER BY created_at DESC LIMIT 50`
  );
  for (const order of orders) await proposeNearestDriver(order.id);
}

module.exports = { proposeNearestDriver, matchWaitingOrders, haversineKm };
