const express=require('express');const fs=require('fs');const path=require('path');const crypto=require('crypto');const db=require('./db');const {requireAuth}=require('./middleware/require-auth');const DriverMatchingService=require('./services/driver-matching.service');const {geocodeAddress}=require('./services/geocode');const {ensureWithdrawalTables}=require('./services/withdrawals');const {getPricingSettings}=require('./services/system-settings');const {awardCoinsForOrder}=require('./services/coins');const {createNotification,notifyBusinessOwner}=require('./services/notifications');const router=express.Router();const types=['motorbike','car','van','truck','other'];router.use(requireAuth);
const driverNetEarning = (fee, commissionPercent = 20) => Math.max(0, Math.round(Number(fee || 0) * (1 - Number(commissionPercent) / 100)));
const isRideOrder = desc => {
  const text = String(desc || '').trim().toLocaleLowerCase('vi');
  return text.startsWith('[đặt xe') || text.includes('chuyến xe di chuyển') || text.startsWith('đặt xe');
};
const isFoodOrder = (desc, businessId = null) => {
  if (businessId != null && Number(businessId) > 0) return true;
  const text = String(desc || '').trim().toLocaleLowerCase('vi');
  return text.startsWith('[đặt đồ ăn');
};
const computeFoodSettlement = (o, shopCommissionPercent = 15) => {
  const food = isFoodOrder(o.packageDescription ?? o.package_description, o.businessId ?? o.business_id);
  const fee = Number(o.deliveryFee ?? o.delivery_fee ?? 0);
  const total = Number(o.totalPrice ?? o.total_price ?? fee);
  const cod = Number(o.codAmount ?? o.cod_amount ?? 0);
  const paymentMethod = String(o.paymentMethod ?? o.payment_method ?? 'cod').toLowerCase();
  const paymentStatus = String(o.paymentStatus ?? o.payment_status ?? 'unpaid').toLowerCase();
  let foodSubtotal = Math.round(Number(o.foodSubtotal ?? o.food_subtotal ?? 0));
  if (food && foodSubtotal <= 0) {
    if (total > fee) foodSubtotal = Math.round(total - fee);
    else if (cod > 0) foodSubtotal = Math.round(cod);
  }
  const keepRatio = Math.max(0, 1 - Number(shopCommissionPercent || 0) / 100);
  const shopPayoutAmount = food && foodSubtotal > 0 ? Math.round(foodSubtotal * keepRatio) : 0;
  const isPaidOnline = paymentMethod === 'wallet' || paymentStatus === 'paid';
  const customerCollectAmount = isPaidOnline
    ? 0
    : (food ? Math.round(total > 0 ? total : (foodSubtotal + fee)) : Math.round(cod));
  return {
    isFood: food,
    foodSubtotal,
    shopCommissionPercent: Number(shopCommissionPercent || 0),
    shopPayoutAmount,
    paymentMethod,
    paymentStatus,
    customerCollectAmount,
  };
};
const proofsDir = path.join(__dirname, '..', 'uploads', 'proofs');
let proofColumnsReady = null;
function ensureProofColumns() {
  if (!proofColumnsReady) {
    proofColumnsReady = (async () => {
      const additions = [
        ['pickup_proof_image', 'VARCHAR(255) NULL'],
        ['delivery_proof_image', 'VARCHAR(255) NULL'],
        ['return_proof_image', 'VARCHAR(255) NULL'],
        ['food_subtotal', 'DECIMAL(12,2) NOT NULL DEFAULT 0.00'],
        ['payment_method', "VARCHAR(20) NOT NULL DEFAULT 'cod'"],
        ['payment_status', "VARCHAR(20) NOT NULL DEFAULT 'unpaid'"],
      ];
      for (const [col, def] of additions) {
        try {
          await db.execute(`ALTER TABLE orders ADD COLUMN ${col} ${def}`);
        } catch (err) {
          if (err.errno !== 1060 && err.code !== 'ER_DUP_FIELDNAME') throw err;
        }
      }
      await db.execute(`
        CREATE TABLE IF NOT EXISTS food_bomb_reports (
          id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
          order_id BIGINT UNSIGNED NOT NULL,
          driver_user_id BIGINT UNSIGNED NOT NULL,
          shop_payout_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
          compensated TINYINT(1) NOT NULL DEFAULT 0,
          proof_image VARCHAR(255) NULL,
          note VARCHAR(300) NULL,
          created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_food_bomb_driver_date (driver_user_id, created_at),
          UNIQUE KEY uq_food_bomb_order (order_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
      `);
    })().catch(err => {
      proofColumnsReady = null;
      throw err;
    });
  }
  return proofColumnsReady;
}
function saveProofImage(orderId, stage, rawDataUrl) {
  if (typeof rawDataUrl !== 'string' || !rawDataUrl.trim()) return null;
  const trimmed = rawDataUrl.trim();
  const base64Part = trimmed.includes(',') ? trimmed.slice(trimmed.indexOf(',') + 1) : trimmed;
  const buffer = Buffer.from(base64Part, 'base64');
  if (!buffer.length || buffer.length > 5 * 1024 * 1024) {
    throw new Error('Ảnh minh chứng không hợp lệ hoặc vượt quá 5MB.');
  }
  let ext = null;
  if (buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    ext = 'jpg';
  } else if (buffer.length >= 8 && buffer.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
    ext = 'png';
  } else if (buffer.length >= 12 && buffer.subarray(0, 4).toString('ascii') === 'RIFF' && buffer.subarray(8, 12).toString('ascii') === 'WEBP') {
    ext = 'webp';
  }
  if (!ext) {
    throw new Error('Định dạng ảnh minh chứng phải là JPG, PNG hoặc WEBP.');
  }
  fs.mkdirSync(proofsDir, { recursive: true });
  const filename = `order-${orderId}-${stage}-${Date.now()}-${crypto.randomBytes(4).toString('hex')}.${ext}`;
  fs.writeFileSync(path.join(proofsDir, filename), buffer);
  return `/api/uploads/proofs/${filename}`;
}
router.post('/applications',async(req,res,next)=>{const license=typeof req.body.licenseNumber==='string'?req.body.licenseNumber.trim():'';const type=req.body.vehicleType;const plate=typeof req.body.vehiclePlate==='string'?req.body.vehiclePlate.trim().toUpperCase():'';if(!license||license.length>50||!types.includes(type)||!plate||plate.length>20)return res.status(400).json({message:'Thông tin đăng ký tài xế/phương tiện không hợp lệ.'});if(req.auth.role!=='customer')return res.status(403).json({message:'Chỉ tài khoản khách hàng mới có thể đăng ký tài xế.'});try{const [prior]=await db.execute("SELECT id FROM driver_applications WHERE user_id=? AND status='pending' LIMIT 1",[req.auth.sub]);if(prior.length)return res.status(409).json({message:'Bạn đã có hồ sơ tài xế đang chờ duyệt.'});await db.execute("INSERT INTO driver_applications (user_id,license_number,vehicle_type,vehicle_plate,vehicle_brand,vehicle_model,applicant_note,status) VALUES (?,?,?,?,?,?,?,'pending') ON DUPLICATE KEY UPDATE license_number=VALUES(license_number),vehicle_type=VALUES(vehicle_type),vehicle_plate=VALUES(vehicle_plate),vehicle_brand=VALUES(vehicle_brand),vehicle_model=VALUES(vehicle_model),applicant_note=VALUES(applicant_note),status='pending',review_note=NULL,reviewed_by_user_id=NULL,reviewed_at=NULL",[req.auth.sub,license,type,plate,req.body.vehicleBrand||null,req.body.vehicleModel||null,req.body.note||null]);res.status(201).json({message:'Đã gửi hồ sơ tài xế chờ quản trị viên duyệt.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Biển số xe đã được đăng ký.'});next(e);}});
router.get('/application',async(req,res,next)=>{try{const [rows]=await db.execute('SELECT license_number AS licenseNumber,vehicle_type AS vehicleType,vehicle_plate AS vehiclePlate,vehicle_brand AS vehicleBrand,vehicle_model AS vehicleModel,status,applicant_note AS applicantNote,review_note AS reviewNote,created_at AS createdAt,reviewed_at AS reviewedAt FROM driver_applications WHERE user_id=? ORDER BY id DESC LIMIT 1',[req.auth.sub]);res.json({application:rows[0]||null});}catch(e){next(e);}});
router.get('/profile',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});try{const [[profile]]=await db.execute('SELECT user_id AS userId,vehicle_type AS vehicleType,vehicle_plate AS vehiclePlate,is_available AS isAvailable,rating,completed_orders AS completedOrders,approval_status AS approvalStatus,review_note AS reviewNote,current_latitude AS currentLatitude,current_longitude AS currentLongitude,last_location_at AS lastLocationAt FROM driver_profiles WHERE user_id=?',[req.auth.sub]);const [users]=await db.execute('SELECT full_name AS fullName,email FROM users WHERE id=?',[req.auth.sub]);res.json({profile:profile?{...profile,...users[0]}:null});}catch(e){next(e);}});
router.patch('/profile',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});const name=typeof req.body.fullName==='string'?req.body.fullName.trim():'';if(!name||name.length>120)return res.status(400).json({message:'Họ tên không hợp lệ.'});try{await db.execute('UPDATE users SET full_name=? WHERE id=?',[name,req.auth.sub]);res.json({message:'Đã cập nhật hồ sơ tài xế.'});}catch(e){next(e);}});
router.get('/vehicles',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});try{const [vehicles]=await db.execute('SELECT id,vehicle_type AS vehicleType,plate_number AS plateNumber,brand,model,year,registration_number AS registrationNumber,max_weight_kg AS maxWeightKg,insurance_expiry_date AS insuranceExpiryDate,last_inspection_date AS lastInspectionDate,is_active AS isActive,review_status AS reviewStatus,review_note AS reviewNote,created_at AS createdAt FROM vehicles WHERE driver_user_id=? ORDER BY id DESC',[req.auth.sub]);res.json({vehicles});}catch(e){next(e);}});
router.post('/vehicles',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chỉ tài xế đã được duyệt mới được đăng ký phương tiện.'});const {vehicleType,plateNumber,brand,model,year,registrationNumber,maxWeightKg}=req.body;const plate=typeof plateNumber==='string'?plateNumber.trim().toUpperCase():'';if(!types.includes(vehicleType)||!plate||plate.length>20||(year!=null&&(!Number.isInteger(Number(year))||Number(year)<1980||Number(year)>new Date().getFullYear()+1))||(maxWeightKg!=null&&(!Number.isFinite(Number(maxWeightKg))||Number(maxWeightKg)<=0)))return res.status(400).json({message:'Thông tin phương tiện không hợp lệ.'});try{const [[p]]=await db.execute("SELECT approval_status FROM driver_profiles WHERE user_id=?",[req.auth.sub]);if(!p||p.approval_status!=='approved')return res.status(403).json({message:'Hồ sơ tài xế chưa được duyệt.'});const [r]=await db.execute("INSERT INTO vehicles (driver_user_id,vehicle_type,plate_number,brand,model,year,registration_number,max_weight_kg,review_status,is_active) VALUES (?,?,?,?,?,?,?,?, 'pending',0)",[req.auth.sub,vehicleType,plate,brand||null,model||null,year||null,registrationNumber||null,maxWeightKg||null]);res.status(201).json({id:r.insertId,reviewStatus:'pending',message:'Đã đăng ký phương tiện, đang chờ quản trị viên duyệt.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Biển số xe đã tồn tại.'});next(e);}});
router.patch('/vehicles/:id',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});const {vehicleType,plateNumber,brand,model,year,registrationNumber,maxWeightKg}=req.body;const plate=typeof plateNumber==='string'?plateNumber.trim().toUpperCase():'';if(!types.includes(vehicleType)||!plate||plate.length>20||(brand&&brand.length>50)||(model&&model.length>50)||(year!=null&&(!Number.isInteger(Number(year))||Number(year)<1980||Number(year)>new Date().getFullYear()+1))||(maxWeightKg!=null&&(!Number.isFinite(Number(maxWeightKg))||Number(maxWeightKg)<=0)))return res.status(400).json({message:'Thông tin phương tiện không hợp lệ.'});let c;try{c=await db.getConnection();await c.beginTransaction();const [[old]]=await c.execute('SELECT plate_number,vehicle_type FROM vehicles WHERE id=? AND driver_user_id=? FOR UPDATE',[req.params.id,req.auth.sub]);if(!old){await c.rollback();return res.status(404).json({message:'Không tìm thấy phương tiện của bạn.'});}await c.execute("UPDATE vehicles SET vehicle_type=?,plate_number=?,brand=?,model=?,year=?,registration_number=?,max_weight_kg=?,review_status='pending',review_note=NULL,reviewed_by_user_id=NULL,reviewed_at=NULL,is_active=0 WHERE id=? AND driver_user_id=?",[vehicleType,plate,brand||null,model||null,year||null,registrationNumber||null,maxWeightKg||null,req.params.id,req.auth.sub]);await c.execute('UPDATE driver_profiles SET is_available=0,vehicle_type=?,vehicle_plate=? WHERE user_id=? AND vehicle_plate=?',[vehicleType,plate,req.auth.sub,old.plate_number]);await c.commit();res.json({message:'Đã cập nhật phương tiện. Phương tiện chờ quản trị viên duyệt lại.'});}catch(e){if(c)await c.rollback();if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Biển số xe đã tồn tại.'});next(e);}finally{if(c)c.release();}});
router.patch('/availability',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});if(typeof req.body.available!=='boolean')return res.status(400).json({message:'Trạng thái sẵn sàng không hợp lệ.'});try{const [[p]]=await db.execute("SELECT approval_status FROM driver_profiles WHERE user_id=?",[req.auth.sub]);const [[v]]=await db.execute("SELECT id FROM vehicles WHERE driver_user_id=? AND review_status='approved' AND is_active=1 LIMIT 1",[req.auth.sub]);if(req.body.available&&(!p||p.approval_status!=='approved'||!v))return res.status(403).json({message:'Cần hồ sơ tài xế và ít nhất một phương tiện được duyệt trước khi bật trạng thái sẵn sàng.'});await db.execute('UPDATE driver_profiles SET is_available=? WHERE user_id=?',[req.body.available?1:0,req.auth.sub]);if(req.body.available)await DriverMatchingService.matchWaitingOrders();res.json({isAvailable:req.body.available});}catch(e){next(e);}});
router.patch('/location',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});const latitude=Number(req.body.latitude),longitude=Number(req.body.longitude),accuracy=req.body.accuracyMeters==null?null:Math.max(0,Math.round(Number(req.body.accuracyMeters)));if(!Number.isFinite(latitude)||latitude < -90||latitude > 90||!Number.isFinite(longitude)||longitude < -180||longitude > 180)return res.status(400).json({message:'Vị trí GPS không hợp lệ.'});try{await db.execute('UPDATE driver_profiles SET current_latitude=?,current_longitude=?,last_location_at=NOW() WHERE user_id=?',[latitude,longitude,req.auth.sub]);await db.execute('INSERT INTO driver_locations(user_id,latitude,longitude,accuracy_meters) VALUES(?,?,?,?)',[req.auth.sub,latitude,longitude,Number.isFinite(accuracy)?accuracy:null]);await DriverMatchingService.matchWaitingOrders();res.json({message:'Đã cập nhật vị trí và tìm đơn gần bạn.'});}catch(e){next(e);}});
router.get('/offers', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    await ensureProofColumns();
    const [[busyOrder]] = await db.execute(
      `SELECT id FROM orders
       WHERE assigned_driver_user_id = ?
         AND COALESCE(current_status, '') IN ('driver_accepted', 'pickup_in_progress', 'picked_up', 'delivery_in_progress', 'return_in_progress')
       LIMIT 1`,
      [req.auth.sub],
    );
    if (busyOrder) {
      return res.json({ offers: [], busy: true });
    }
    await DriverMatchingService.matchWaitingOrders().catch(() => {});
    const { commissionPercent, rideCommissionPercent, shopCommissionPercent } = await getPricingSettings();
    const [[profile]] = await db.execute(
      `SELECT is_available AS isAvailable, approval_status AS approvalStatus,
              CAST(current_latitude AS DOUBLE) AS currentLatitude,
              CAST(current_longitude AS DOUBLE) AS currentLongitude
       FROM driver_profiles WHERE user_id=? LIMIT 1`,
      [req.auth.sub],
    );
    const [proposed] = await db.execute(
      `SELECT o.id, o.order_code AS orderCode, o.business_id AS businessId,
              o.pickup_contact_name AS pickupContactName, o.pickup_address AS pickupAddress,
              o.delivery_address AS deliveryAddress, o.package_description AS packageDescription,
              CAST(o.pickup_latitude AS DOUBLE) AS pickupLatitude,
              CAST(o.pickup_longitude AS DOUBLE) AS pickupLongitude,
              CAST(o.delivery_fee AS DOUBLE) AS deliveryFee,
              CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS totalPrice,
              CAST(COALESCE(o.cod_amount,0) AS DOUBLE) AS codAmount,
              CAST(COALESCE(o.food_subtotal,0) AS DOUBLE) AS foodSubtotal,
              o.payment_method AS paymentMethod,
              o.payment_status AS paymentStatus,
              h.assignment_data AS matching
       FROM orders o
       JOIN driver_assignments a ON a.order_id=o.id AND a.driver_user_id=? AND a.is_current=1
       LEFT JOIN driver_assignment_history h ON h.order_id=o.id AND h.driver_user_id=? AND h.assignment_status='proposed'
       WHERE o.current_status='driver_proposed'
       ORDER BY a.assigned_at DESC
       LIMIT 1`,
      [req.auth.sub, req.auth.sub],
    );
    const openNearby = [];
    if (proposed.length === 0 &&
        profile && profile.approvalStatus === 'approved' && Number(profile.isAvailable) === 1 &&
        profile.currentLatitude != null && profile.currentLongitude != null) {
      const [waiting] = await db.execute(
        `SELECT o.id, o.order_code AS orderCode, o.business_id AS businessId,
                o.pickup_contact_name AS pickupContactName, o.pickup_address AS pickupAddress,
                o.delivery_address AS deliveryAddress, o.package_description AS packageDescription,
                CAST(o.pickup_latitude AS DOUBLE) AS pickupLatitude,
                CAST(o.pickup_longitude AS DOUBLE) AS pickupLongitude,
                CAST(o.delivery_fee AS DOUBLE) AS deliveryFee,
                CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS totalPrice,
                CAST(COALESCE(o.cod_amount,0) AS DOUBLE) AS codAmount,
                CAST(COALESCE(o.food_subtotal,0) AS DOUBLE) AS foodSubtotal,
                o.payment_method AS paymentMethod,
                o.payment_status AS paymentStatus
         FROM orders o
         WHERE o.assigned_driver_user_id IS NULL
           AND COALESCE(o.current_status,'') IN ('pending_assignment','searching_driver')
           AND o.pickup_latitude IS NOT NULL AND o.pickup_longitude IS NOT NULL
           AND NOT EXISTS (
             SELECT 1 FROM driver_assignment_history h
             WHERE h.order_id = o.id AND h.driver_user_id = ?
               AND h.assignment_status = 'rejected'
               AND h.rejected_at >= DATE_SUB(NOW(), INTERVAL 5 MINUTE)
           )
         ORDER BY o.created_at DESC LIMIT 30`,
        [req.auth.sub],
      );
      for (const o of waiting) {
        const distKm = DriverMatchingService.haversineKm(
          profile.currentLatitude,
          profile.currentLongitude,
          o.pickupLatitude,
          o.pickupLongitude,
        );
        if (distKm <= 5) {
          openNearby.push({
            ...o,
            matching: {
              distanceKm: Number(distKm.toFixed(2)),
              etaMinutes: Math.max(2, Math.ceil((distKm / 25) * 60)),
              searchRadiusKm: 5,
            },
          });
          break;
        }
      }
    }
    const allOffers = [...proposed, ...openNearby].slice(0, 1).map(o => {
      const ride = isRideOrder(o.packageDescription);
      const settlement = computeFoodSettlement(o, shopCommissionPercent);
      const rate = ride ? rideCommissionPercent : commissionPercent;
      return {
        ...o,
        ...settlement,
        isRide: ride,
        driverEarning: driverNetEarning(o.deliveryFee, rate),
        commissionRate: rate,
        matching: typeof o.matching === 'string' ? JSON.parse(o.matching) : o.matching,
      };
    });
    res.json({ offers: allOffers });
  } catch (e) {
    next(e);
  }
});
router.post('/offers/:orderId/reject', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const reason = typeof req.body.reason === 'string' ? req.body.reason.trim() : '';
  if (reason.length < 3 || reason.length > 500) {
    return res.status(400).json({ message: 'Vui lòng chọn lý do từ chối chuyến.' });
  }
  try {
    const [r] = await db.execute(
      `UPDATE orders o
       JOIN driver_assignments a ON a.order_id=o.id
       SET o.assigned_driver_user_id=NULL, o.status='matching', o.current_status='searching_driver',
           a.is_current=0, a.rejected_at=NOW(), a.rejection_reason=?
       WHERE o.id=? AND a.driver_user_id=? AND a.is_current=1 AND o.current_status='driver_proposed'`,
      [reason, req.params.orderId, req.auth.sub],
    );
    if (r.affectedRows) {
      await db.execute(
        "UPDATE driver_assignment_history SET assignment_status='rejected', rejected_at=NOW(), rejection_reason=? WHERE order_id=? AND driver_user_id=? AND assignment_status='proposed'",
        [reason, req.params.orderId, req.auth.sub],
      );
      await db.execute(
        "INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,'driver_proposed','searching_driver',?,'driver',?)",
        [req.params.orderId, req.auth.sub, reason],
      );
      await DriverMatchingService.proposeNearestDriver(req.params.orderId);
      return res.json({ message: 'Đã từ chối chuyến. Hệ thống sẽ chuyển cho shipper khác.' });
    }
    const [[openOrder]] = await db.execute(
      `SELECT id FROM orders
       WHERE id=? AND assigned_driver_user_id IS NULL
         AND COALESCE(current_status,'') IN ('pending_assignment','searching_driver')
       LIMIT 1`,
      [req.params.orderId],
    );
    if (!openOrder) {
      return res.status(409).json({ message: 'Đề nghị chuyến không còn khả dụng.' });
    }
    await db.execute(
      "INSERT INTO driver_assignment_history(order_id,driver_user_id,assignment_status,rejected_at,rejection_reason) VALUES(?,?,'rejected',NOW(),?)",
      [req.params.orderId, req.auth.sub, reason],
    );
    await DriverMatchingService.proposeNearestDriver(req.params.orderId);
    return res.json({ message: 'Đã từ chối chuyến. Hệ thống sẽ chuyển cho shipper khác.' });
  } catch (e) {
    next(e);
  }
});
router.post('/offers/:orderId/accept', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    const [[busyOrder]] = await db.execute(
      `SELECT id FROM orders
       WHERE assigned_driver_user_id = ?
         AND COALESCE(current_status, '') IN ('driver_accepted', 'pickup_in_progress', 'picked_up', 'delivery_in_progress', 'return_in_progress')
       LIMIT 1`,
      [req.auth.sub],
    );
    if (busyOrder) {
      return res.status(409).json({
        message: 'Bạn đang thực hiện một chuyến khác. Vui lòng hoàn thành trước khi nhận đơn mới.',
      });
    }
    const [r] = await db.execute(
      `UPDATE orders o
       JOIN driver_assignments a ON a.order_id=o.id
       SET o.status='assigned', o.current_status='driver_accepted', a.accepted_at=NOW()
       WHERE o.id=? AND a.driver_user_id=? AND a.is_current=1 AND o.current_status='driver_proposed'`,
      [req.params.orderId, req.auth.sub],
    );
    if (r.affectedRows) {
      await db.execute(
        "UPDATE driver_assignment_history SET assignment_status='accepted', accepted_at=NOW() WHERE order_id=? AND driver_user_id=? AND assignment_status='proposed'",
        [req.params.orderId, req.auth.sub],
      );
      await db.execute(
        "INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,'driver_proposed','driver_accepted',?,'driver','Tài xế đã nhận đơn')",
        [req.params.orderId, req.auth.sub],
      );
      const [[acceptedOrd]] = await db.execute(
        'SELECT id, order_code AS orderCode, customer_user_id AS customerUserId, business_id AS businessId FROM orders WHERE id=? LIMIT 1',
        [req.params.orderId],
      );
      if (acceptedOrd) {
        await createNotification({
          userId: acceptedOrd.customerUserId,
          role: 'customer',
          type: 'order',
          title: `Tài xế đã nhận đơn ${acceptedOrd.orderCode || '#' + acceptedOrd.id}`,
          body: 'Tài xế đang di chuyển đến điểm lấy. Bạn có thể theo dõi hành trình trong mục Đơn hàng.',
          orderId: acceptedOrd.id,
        });
        if (acceptedOrd.businessId) {
          await notifyBusinessOwner(acceptedOrd.businessId, {
            type: 'order',
            title: `Shipper đã nhận đơn ${acceptedOrd.orderCode || '#' + acceptedOrd.id}`,
            body: 'Shipper đang trên đường đến quán lấy món. Vui lòng chuẩn bị món sẵn sàng.',
            orderId: acceptedOrd.id,
          });
        }
      }
      return res.json({ message: 'Đã nhận đơn thành công.' });
    }
    const [claimed] = await db.execute(
      `UPDATE orders
       SET assigned_driver_user_id=?, status='assigned', current_status='driver_accepted'
       WHERE id=? AND assigned_driver_user_id IS NULL
         AND COALESCE(current_status,'') IN ('pending_assignment','searching_driver')`,
      [req.auth.sub, req.params.orderId],
    );
    if (!claimed.affectedRows) {
      return res.status(409).json({ message: 'Đơn không còn khả dụng.' });
    }
    await db.execute('UPDATE driver_assignments SET is_current=0 WHERE order_id=?', [req.params.orderId]);
    await db.execute(
      'INSERT INTO driver_assignments(order_id,driver_user_id,is_current,accepted_at) VALUES(?,?,1,NOW())',
      [req.params.orderId, req.auth.sub],
    );
    await db.execute(
      "INSERT INTO driver_assignment_history(order_id,driver_user_id,assignment_status,accepted_at) VALUES(?,?,'accepted',NOW())",
      [req.params.orderId, req.auth.sub],
    );
    await db.execute(
      "INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,'searching_driver','driver_accepted',?,'driver','Tài xế đã nhận đơn')",
      [req.params.orderId, req.auth.sub],
    );
    const [[claimedOrd]] = await db.execute(
      'SELECT id, order_code AS orderCode, customer_user_id AS customerUserId, business_id AS businessId FROM orders WHERE id=? LIMIT 1',
      [req.params.orderId],
    );
    if (claimedOrd) {
      await createNotification({
        userId: claimedOrd.customerUserId,
        role: 'customer',
        type: 'order',
        title: `Tài xế đã nhận đơn ${claimedOrd.orderCode || '#' + claimedOrd.id}`,
        body: 'Tài xế đang di chuyển đến điểm lấy. Bạn có thể theo dõi hành trình trong mục Đơn hàng.',
        orderId: claimedOrd.id,
      });
      if (claimedOrd.businessId) {
        await notifyBusinessOwner(claimedOrd.businessId, {
          type: 'order',
          title: `Shipper đã nhận đơn ${claimedOrd.orderCode || '#' + claimedOrd.id}`,
          body: 'Shipper đang trên đường đến quán lấy món. Vui lòng chuẩn bị món sẵn sàng.',
          orderId: claimedOrd.id,
        });
      }
    }
    return res.json({ message: 'Đã nhận đơn thành công.' });
  } catch (e) {
    next(e);
  }
});
router.post('/orders/:orderId/cancel',async(req,res,next)=>{if(req.auth.role!=='driver')return res.status(403).json({message:'Chức năng này dành cho tài xế.'});const reason=typeof req.body.reason==='string'?req.body.reason.trim():'';if(reason.length<3||reason.length>500)return res.status(400).json({message:'Vui lòng chọn lý do hủy chuyến.'});try{const [[order]]=await db.execute("SELECT id,current_status FROM orders WHERE id=? AND assigned_driver_user_id=? AND current_status IN ('driver_accepted','pickup_in_progress')",[req.params.orderId,req.auth.sub]);if(!order)return res.status(409).json({message:'Chuyến không thể hủy ở trạng thái hiện tại.'});await db.execute("UPDATE orders SET assigned_driver_user_id=NULL,status='matching',current_status='searching_driver' WHERE id=?",[order.id]);await db.execute("UPDATE driver_assignments SET is_current=0,rejected_at=NOW(),rejection_reason=? WHERE order_id=? AND driver_user_id=? AND is_current=1",[reason,order.id,req.auth.sub]);await db.execute("UPDATE driver_assignment_history SET assignment_status='cancelled',rejected_at=NOW(),rejection_reason=? WHERE order_id=? AND driver_user_id=? AND assignment_status='accepted'",[reason,order.id,req.auth.sub]);await db.execute("INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,?,'searching_driver',?,'driver',?)",[order.id,order.current_status,req.auth.sub,reason]);await DriverMatchingService.proposeNearestDriver(order.id);res.json({message:'Đã hủy chuyến. Đơn sẽ được chuyển cho tài xế khác.'});}catch(e){next(e);}});
router.post('/orders/:orderId/status', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const transitions = {
    driver_accepted: 'pickup_in_progress',
    pickup_in_progress: 'picked_up',
    picked_up: 'delivery_in_progress',
    delivery_in_progress: 'delivered',
    return_in_progress: 'returned',
  };
  const labels = {
    pickup_in_progress: 'Tài xế đã đến điểm lấy',
    picked_up: 'Tài xế đã chụp minh chứng và nhận hàng',
    delivery_in_progress: 'Bắt đầu giao hàng',
    delivered: 'Đã chụp minh chứng và giao hàng thành công',
    returned: 'Đã chụp minh chứng và trả hàng về người gửi',
  };
  let c;
  try {
    await ensureProofColumns();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[order]] = await c.execute(
      `SELECT id, order_code AS orderCode, business_id AS businessId, customer_user_id,
              current_status, delivery_fee, total_price, cod_amount, food_subtotal,
              payment_method, payment_status, package_description AS packageDescription
       FROM orders WHERE id=? AND assigned_driver_user_id=? FOR UPDATE`,
      [req.params.orderId, req.auth.sub],
    );
    if (!order) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy chuyến của bạn.' });
    }
    const nextStatus = transitions[order.current_status];
    if (!nextStatus) {
      await c.rollback();
      return res.status(409).json({ message: 'Chuyến không thể chuyển sang bước tiếp theo.' });
    }
    let proofUrl = null;
    const isRide = isRideOrder(order.packageDescription);
    const isFood = !isRide && isFoodOrder(order.packageDescription, order.businessId);
    const note = typeof req.body?.note === 'string' ? req.body.note.trim().slice(0, 300) : '';
    const rideLabels = {
      pickup_in_progress: 'Tài xế đã đến điểm đón',
      picked_up: 'Tài xế đã đón khách',
      delivery_in_progress: 'Đang chở khách đến điểm đến',
      delivered: 'Hoàn tất chuyến xe',
    };
    const foodLabels = {
      pickup_in_progress: 'Shipper đã đến quán lấy món',
      picked_up: 'Shipper đã chụp minh chứng và lấy món tại quán',
      delivery_in_progress: 'Shipper đang giao món cho khách',
      delivered: 'Đã chụp minh chứng và giao đồ ăn thành công',
    };
    const stepLabel = isRide
      ? rideLabels[nextStatus]
      : (isFood ? foodLabels[nextStatus] : labels[nextStatus]);
    if (!isRide && (nextStatus === 'picked_up' || nextStatus === 'delivered' || nextStatus === 'returned')) {
      const rawImage = req.body?.proofImageBase64;
      if (typeof rawImage !== 'string' || !rawImage.trim()) {
        await c.rollback();
        return res.status(400).json({
          message: nextStatus === 'picked_up'
            ? (isFood
                ? 'Vui lòng chụp ảnh minh chứng trước khi xác nhận đã lấy món tại quán.'
                : 'Vui lòng chụp ảnh minh chứng trước khi xác nhận đã lấy hàng.')
            : (nextStatus === 'returned'
                ? 'Vui lòng chụp ảnh minh chứng trả hàng về người gửi.'
                : (isFood
                    ? 'Vui lòng chụp ảnh minh chứng trước khi xác nhận giao đồ ăn thành công.'
                    : 'Vui lòng chụp ảnh minh chứng trước khi xác nhận giao thành công.')),
        });
      }
      try {
        const stage = nextStatus === 'picked_up'
          ? 'pickup'
          : (nextStatus === 'returned' ? 'return' : 'delivery');
        proofUrl = saveProofImage(order.id, stage, rawImage);
      } catch (imgErr) {
        await c.rollback();
        return res.status(400).json({ message: imgErr.message });
      }
    }
    const legacyStatus = nextStatus === 'picked_up'
      ? 'picked_up'
      : nextStatus === 'delivery_in_progress'
        ? 'in_transit'
        : nextStatus === 'delivered'
          ? 'delivered'
          : nextStatus === 'returned'
            ? 'failed'
            : 'assigned';
    if (nextStatus === 'picked_up') {
      await c.execute(
        'UPDATE orders SET current_status=?, status=?, pickup_proof_image=? WHERE id=?',
        [nextStatus, legacyStatus, proofUrl, order.id],
      );
    } else if (nextStatus === 'delivered') {
      await c.execute(
        'UPDATE orders SET current_status=?, status=?, delivered_at=NOW(), delivery_proof_image=? WHERE id=?',
        [nextStatus, legacyStatus, proofUrl, order.id],
      );
    } else if (nextStatus === 'returned') {
      await c.execute(
        'UPDATE orders SET current_status=?, status=?, delivered_at=NOW(), return_proof_image=? WHERE id=?',
        [nextStatus, legacyStatus, proofUrl, order.id],
      );
    } else {
      await c.execute(
        'UPDATE orders SET current_status=?, status=? WHERE id=?',
        [nextStatus, legacyStatus, order.id],
      );
    }
    const reasonText = note ? `${stepLabel} (${note})` : stepLabel;
    await c.execute(
      'INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,?,?,?,?,?)',
      [order.id, order.current_status, nextStatus, req.auth.sub, 'driver', reasonText],
    );
    let creditedEarning = null;
    let settledCodAmount = 0;
    if (nextStatus === 'delivered' || nextStatus === 'returned') {
      const codeStr = order.orderCode || `#${order.id}`;
      const parcelCodToSettle = (nextStatus === 'delivered' && !isRide && !isFood && Number(order.cod_amount || 0) > 0)
        ? Math.round(Number(order.cod_amount))
        : 0;

      await c.execute(
        "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
        [req.auth.sub],
      );
      const [[wallet]] = await c.execute(
        'SELECT id, balance FROM wallets WHERE user_id=? FOR UPDATE',
        [req.auth.sub],
      );

      if (parcelCodToSettle > 0) {
        const currentDriverBalance = Number(wallet?.balance || 0);
        if (!wallet || currentDriverBalance < parcelCodToSettle) {
          await c.rollback();
          const shortfall = Math.max(0, parcelCodToSettle - currentDriverBalance);
          return res.status(400).json({
            code: 'INSUFFICIENT_COD_BALANCE',
            requiredCod: parcelCodToSettle,
            currentBalance: currentDriverBalance,
            shortfall,
            message: `Số dư ví (${currentDriverBalance.toLocaleString('vi-VN')} đ) không đủ để khấu trừ tiền thu hộ COD (${parcelCodToSettle.toLocaleString('vi-VN')} đ). Vui lòng nạp thêm ít nhất ${shortfall.toLocaleString('vi-VN')} đ vào ví rồi chụp minh chứng xác nhận lại.`,
          });
        }
        const [[existingCodTxn]] = await c.execute(
          "SELECT id FROM wallet_transactions WHERE wallet_id=? AND reference_type='order' AND reference_id=? AND transaction_type='payment' LIMIT 1",
          [wallet.id, order.id],
        );
        if (!existingCodTxn) {
          const driverBalAfterCod = currentDriverBalance - parcelCodToSettle;
          await c.execute('UPDATE wallets SET balance=? WHERE id=?', [driverBalAfterCod, wallet.id]);
          await c.execute(
            `INSERT INTO wallet_transactions
              (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
             VALUES (?, 'payment', ?, ?, ?, ?, 'order', ?, 'completed')`,
            [
              wallet.id,
              parcelCodToSettle,
              currentDriverBalance,
              driverBalAfterCod,
              `Khấu trừ tiền thu hộ COD đơn ${codeStr}`,
              order.id,
            ],
          );
          wallet.balance = driverBalAfterCod;

          // Cộng tiền thu hộ COD vào ví của người đặt hàng
          await c.execute(
            "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
            [order.customer_user_id],
          );
          const [[custWallet]] = await c.execute(
            'SELECT id, balance FROM wallets WHERE user_id=? FOR UPDATE',
            [order.customer_user_id],
          );
          if (custWallet) {
            const custBefore = Number(custWallet.balance || 0);
            const custAfter = custBefore + parcelCodToSettle;
            await c.execute('UPDATE wallets SET balance=? WHERE id=?', [custAfter, custWallet.id]);
            await c.execute(
              `INSERT INTO wallet_transactions
                (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
               VALUES (?, 'deposit', ?, ?, ?, ?, 'order', ?, 'completed')`,
              [
                custWallet.id,
                parcelCodToSettle,
                custBefore,
                custAfter,
                `Nhận tiền thu hộ COD đơn ${codeStr}`,
                order.id,
              ],
            );
          }
          settledCodAmount = parcelCodToSettle;
        }
      }

      await c.execute(
        'UPDATE driver_assignments SET completed_at=NOW(), is_current=0 WHERE order_id=? AND driver_user_id=?',
        [order.id, req.auth.sub],
      );
      await c.execute(
        "UPDATE driver_assignment_history SET assignment_status='completed', completed_at=NOW() WHERE order_id=? AND driver_user_id=? AND assignment_status='accepted'",
        [order.id, req.auth.sub],
      );
      await c.execute(
        'UPDATE driver_profiles SET completed_orders=completed_orders+1, is_available=1 WHERE user_id=?',
        [req.auth.sub],
      );
      const { commissionPercent, rideCommissionPercent, shopCommissionPercent } = await getPricingSettings();
      const effectiveRate = isRideOrder(order.packageDescription)
        ? rideCommissionPercent
        : commissionPercent;
      const settlement = computeFoodSettlement(order, shopCommissionPercent);
      const baseEarning = driverNetEarning(order.delivery_fee, effectiveRate);
      const reimbursedShopPayout = (nextStatus === 'delivered' && isFood && settlement.paymentMethod === 'wallet' && settlement.shopPayoutAmount > 0)
        ? settlement.shopPayoutAmount
        : 0;
      creditedEarning = baseEarning + reimbursedShopPayout;
      if (creditedEarning > 0 && wallet) {
        const [[existingTxn]] = await c.execute(
          "SELECT id FROM wallet_transactions WHERE wallet_id=? AND reference_type='order' AND reference_id=? AND transaction_type='deposit' LIMIT 1",
          [wallet.id, order.id],
        );
        if (!existingTxn) {
          const balanceBefore = Number(wallet.balance || 0);
          const balanceAfter = balanceBefore + creditedEarning;
          await c.execute('UPDATE wallets SET balance=? WHERE id=?', [balanceAfter, wallet.id]);
          await c.execute(
            `INSERT INTO wallet_transactions
              (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
             VALUES (?, 'deposit', ?, ?, ?, ?, 'order', ?, 'completed')`,
            [
              wallet.id,
              creditedEarning,
              balanceBefore,
              balanceAfter,
              nextStatus === 'returned'
                ? `Thu nhập giao & hoàn trả đơn ${codeStr}`
                : (isRide
                    ? `Thu nhập chuyến xe ${codeStr}`
                    : (isFood
                        ? (reimbursedShopPayout > 0
                            ? `Thu nhập giao đồ ăn ${codeStr} (+ hoàn ứng quán ${reimbursedShopPayout.toLocaleString('vi-VN')} đ)`
                            : `Thu nhập giao đồ ăn ${codeStr}`)
                        : `Thu nhập giao đơn ${codeStr}`)),
              order.id,
            ],
          );
        }
      }
      // Hoàn xu cho khách hàng khi giao thành công (không hoàn xu nếu hoàn trả)
      if (nextStatus === 'delivered') {
        await awardCoinsForOrder(c, {
          customerUserId: order.customer_user_id,
          orderId: order.id,
          orderCode: order.orderCode,
          totalAmount: Number(order.total_price || order.delivery_fee || 0),
        });
      }
    }
    await c.commit();
    if (settledCodAmount > 0) {
      const codeStr = order.orderCode || `#${order.id}`;
      await createNotification({
        userId: order.customer_user_id,
        role: 'customer',
        type: 'wallet',
        title: `Cộng +${settledCodAmount.toLocaleString('vi-VN')} đ tiền thu hộ COD (${codeStr})`,
        body: `Shipper đã giao hàng thành công và tiền thu hộ COD đã được cộng vào ví của bạn.`,
        orderId: order.id,
      });
      await createNotification({
        userId: req.auth.sub,
        role: 'driver',
        type: 'wallet',
        title: `Trừ -${settledCodAmount.toLocaleString('vi-VN')} đ tiền thu hộ COD (${codeStr})`,
        body: `Đã khấu trừ tiền thu hộ COD từ ví shipper để chuyển về người đặt hàng.`,
        orderId: order.id,
      });
    }
    if (nextStatus === 'picked_up' || nextStatus === 'delivery_in_progress' || nextStatus === 'delivered' || nextStatus === 'returned') {
      const codeStr = order.orderCode || `#${order.id}`;
      const custType = nextStatus === 'delivered' ? 'success' : (nextStatus === 'returned' ? 'warning' : 'order');
      await createNotification({
        userId: order.customer_user_id,
        role: 'customer',
        type: custType,
        title: `${stepLabel} (${codeStr})`,
        body: nextStatus === 'delivered'
          ? 'Đơn của bạn đã hoàn tất. Bạn có thể đánh giá tài xế trong chi tiết đơn.'
          : (nextStatus === 'returned'
              ? 'Shipper đã hoàn trả hàng về địa chỉ người gửi có kèm ảnh minh chứng.'
              : 'Theo dõi hành trình trực tiếp trong mục Đơn hàng.'),
        orderId: order.id,
      });
      if (order.businessId && (nextStatus === 'picked_up' || nextStatus === 'delivered')) {
        await notifyBusinessOwner(order.businessId, {
          type: nextStatus === 'delivered' ? 'success' : 'order',
          title: `${stepLabel} (${codeStr})`,
          body: nextStatus === 'delivered'
            ? 'Đơn đồ ăn đã được giao thành công đến khách hàng.'
            : 'Shipper đã lấy món tại quán và chuẩn bị giao cho khách.',
          orderId: order.id,
        });
      }
      if ((nextStatus === 'delivered' || nextStatus === 'returned') && creditedEarning != null && creditedEarning > 0) {
        await createNotification({
          userId: req.auth.sub,
          role: 'driver',
          type: 'wallet',
          title: `Cộng ${creditedEarning.toLocaleString('vi-VN')} đ vào ví`,
          body: nextStatus === 'returned'
            ? `Thu nhập hoàn trả đơn ${codeStr} đã được cộng vào ví của bạn.`
            : `Thu nhập chuyến ${codeStr} đã được cộng vào ví của bạn.`,
          orderId: order.id,
        });
      }
    }
    return res.json({
      message: nextStatus === 'returned' && creditedEarning != null
        ? `Đã trả hàng về người gửi! Đã cộng ${creditedEarning.toLocaleString('vi-VN')} đ vào ví.`
        : (nextStatus === 'delivered' && creditedEarning != null
            ? (isRide
                ? `Hoàn tất chuyến xe! Đã cộng ${creditedEarning.toLocaleString('vi-VN')} đ vào ví.`
                : (isFood
                    ? `Giao đồ ăn thành công! Đã cộng ${creditedEarning.toLocaleString('vi-VN')} đ vào ví.`
                    : `Giao hàng thành công! Đã cộng ${creditedEarning.toLocaleString('vi-VN')} đ vào ví.`))
            : stepLabel),
      currentStatus: nextStatus,
      proofImage: proofUrl,
      earning: creditedEarning,
    });
  } catch (e) {
    if (c) await c.rollback();
    return next(e);
  } finally {
    if (c) c.release();
  }
});
router.post('/orders/:orderId/report-bomb', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const rawImage = req.body?.proofImageBase64;
  if (typeof rawImage !== 'string' || !rawImage.trim()) {
    return res.status(400).json({
      message: 'Vui lòng tải ảnh chụp minh chứng nhật ký gọi khách 3 lần trong vòng 10 phút.',
    });
  }
  const note = typeof req.body?.note === 'string' ? req.body.note.trim().slice(0, 300) : '';
  let c;
  try {
    await ensureProofColumns();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[order]] = await c.execute(
      `SELECT id, order_code AS orderCode, business_id AS businessId, customer_user_id,
              current_status, delivery_fee, total_price, cod_amount, food_subtotal,
              payment_method, payment_status, package_description AS packageDescription
       FROM orders WHERE id=? AND assigned_driver_user_id=? FOR UPDATE`,
      [req.params.orderId, req.auth.sub],
    );
    if (!order) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy đơn của bạn.' });
    }
    const isFood = !isRideOrder(order.packageDescription) && isFoodOrder(order.packageDescription, order.businessId);
    if (!isFood) {
      await c.rollback();
      return res.status(400).json({ message: 'Tính năng báo bom đơn chỉ áp dụng cho đơn giao đồ ăn.' });
    }
    if (!['picked_up', 'delivery_in_progress'].includes(order.current_status)) {
      await c.rollback();
      return res.status(409).json({ message: 'Chỉ có thể báo khách bom đơn sau khi đã lấy món từ quán.' });
    }
    let proofUrl = null;
    try {
      proofUrl = saveProofImage(order.id, 'bomb', rawImage);
    } catch (imgErr) {
      await c.rollback();
      return res.status(400).json({ message: imgErr.message });
    }
    const { shopCommissionPercent } = await getPricingSettings();
    const settlement = computeFoodSettlement(order, shopCommissionPercent);
    const shopPayout = settlement.shopPayoutAmount;

    const [[todayRow]] = await c.execute(
      `SELECT COUNT(*) AS cnt
       FROM food_bomb_reports
       WHERE driver_user_id = ? AND compensated = 1 AND DATE(created_at) = CURDATE()`,
      [req.auth.sub],
    );
    const alreadyCompensatedToday = Number(todayRow?.cnt || 0) >= 1;
    const willCompensate = !alreadyCompensatedToday && shopPayout > 0;
    const refundedAmount = willCompensate ? shopPayout : 0;

    await c.execute(
      `UPDATE orders
       SET current_status='delivery_failed', status='failed', delivery_proof_image=?
       WHERE id=?`,
      [proofUrl, order.id],
    );
    await c.execute(
      'UPDATE driver_assignments SET completed_at=NOW(), is_current=0 WHERE order_id=? AND driver_user_id=?',
      [order.id, req.auth.sub],
    );
    await c.execute(
      "UPDATE driver_assignment_history SET assignment_status='cancelled', rejected_at=NOW(), rejection_reason='Khách bom đơn đồ ăn' WHERE order_id=? AND driver_user_id=? AND assignment_status='accepted'",
      [order.id, req.auth.sub],
    );
    await c.execute(
      'UPDATE driver_profiles SET is_available=1 WHERE user_id=?',
      [req.auth.sub],
    );
    const reasonText = note
      ? `Khách bom đơn (đã chụp nhật ký 3 cuộc gọi/10p) - ${note}`
      : 'Khách bom đơn (đã chụp nhật ký 3 cuộc gọi trong 10 phút)';
    await c.execute(
      "INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,?,'delivery_failed',?,'driver',?)",
      [order.id, order.current_status, req.auth.sub, reasonText],
    );
    await c.execute(
      `INSERT INTO food_bomb_reports
        (order_id, driver_user_id, shop_payout_amount, compensated, proof_image, note)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [order.id, req.auth.sub, shopPayout, willCompensate ? 1 : 0, proofUrl, note || null],
    );

    if (willCompensate) {
      await c.execute(
        "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
        [req.auth.sub],
      );
      const [[wallet]] = await c.execute(
        'SELECT id, balance FROM wallets WHERE user_id=? FOR UPDATE',
        [req.auth.sub],
      );
      if (wallet) {
        const balanceBefore = Number(wallet.balance || 0);
        const balanceAfter = balanceBefore + refundedAmount;
        await c.execute('UPDATE wallets SET balance=? WHERE id=?', [balanceAfter, wallet.id]);
        await c.execute(
          `INSERT INTO wallet_transactions
            (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
           VALUES (?, 'deposit', ?, ?, ?, ?, 'order', ?, 'completed')`,
          [
            wallet.id,
            refundedAmount,
            balanceBefore,
            balanceAfter,
            `Hoàn tiền trả quán do khách bom đơn ${order.orderCode || '#' + order.id}`,
            order.id,
          ],
        );
      }
    }
    await c.commit();
    const bombCode = order.orderCode || `#${order.id}`;
    await createNotification({
      userId: order.customer_user_id,
      role: 'customer',
      type: 'warning',
      title: `Giao thất bại (${bombCode})`,
      body: 'Shipper đã gọi 3 lần trong 10 phút nhưng không liên hệ được người nhận.',
      orderId: order.id,
    });
    if (order.businessId) {
      await notifyBusinessOwner(order.businessId, {
        type: 'warning',
        title: `Khách bom đơn ${bombCode}`,
        body: 'Shipper không liên hệ được khách sau 3 cuộc gọi trong 10 phút.',
        orderId: order.id,
      });
    }
    await createNotification({
      userId: req.auth.sub,
      role: 'driver',
      type: willCompensate ? 'wallet' : 'warning',
      title: willCompensate
        ? `Hoàn ${refundedAmount.toLocaleString('vi-VN')} đ đơn bom ${bombCode}`
        : `Đã ghi nhận bom đơn ${bombCode}`,
      body: willCompensate
        ? 'Tiền ứng trả quán đã được hoàn vào ví (hạn mức 1 đơn/ngày).'
        : 'Đơn đã ghi nhận bom nhưng đã hết hạn mức hoàn tiền 1 đơn/ngày.',
      orderId: order.id,
    });
    const message = willCompensate
      ? `Đã ghi nhận bom đơn và hoàn ${refundedAmount.toLocaleString('vi-VN')} đ vào ví.`
      : (alreadyCompensatedToday
          ? 'Đã ghi nhận bom đơn (đã hết hạn mức hoàn tiền 1 đơn/ngày).'
          : 'Đã ghi nhận bom đơn.');
    return res.json({
      message,
      currentStatus: 'delivery_failed',
      compensated: willCompensate,
      refundedAmount,
      proofImage: proofUrl,
    });
  } catch (e) {
    if (c) await c.rollback();
    return next(e);
  } finally {
    if (c) c.release();
  }
});
router.post('/orders/:orderId/start-return', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const rawImage = req.body?.proofImageBase64;
  if (typeof rawImage !== 'string' || !rawImage.trim()) {
    return res.status(400).json({
      message: 'Vui lòng tải ảnh minh chứng 3 cuộc gọi nhỡ trong vòng 10 phút.',
    });
  }
  const note = typeof req.body?.note === 'string' ? req.body.note.trim().slice(0, 300) : '';
  let c;
  try {
    await ensureProofColumns();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[order]] = await c.execute(
      `SELECT id, order_code AS orderCode, business_id AS businessId, customer_user_id, current_status,
              package_description AS packageDescription
       FROM orders WHERE id=? AND assigned_driver_user_id=? FOR UPDATE`,
      [req.params.orderId, req.auth.sub],
    );
    if (!order) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy đơn của bạn.' });
    }
    const isRide = isRideOrder(order.packageDescription);
    const isFood = !isRide && isFoodOrder(order.packageDescription, order.businessId);
    if (isRide || isFood) {
      await c.rollback();
      return res.status(400).json({ message: 'Tính năng hoàn trả hàng chỉ áp dụng cho đơn giao hàng.' });
    }
    if (order.current_status !== 'delivery_in_progress') {
      await c.rollback();
      return res.status(409).json({ message: 'Chỉ có thể hoàn trả khi đang giao hàng.' });
    }
    let proofUrl = null;
    try {
      proofUrl = saveProofImage(order.id, 'missed-call', rawImage);
    } catch (imgErr) {
      await c.rollback();
      return res.status(400).json({ message: imgErr.message });
    }
    await c.execute(
      "UPDATE orders SET current_status='return_in_progress', status='in_transit', delivery_proof_image=? WHERE id=?",
      [proofUrl, order.id],
    );
    const reasonText = note
      ? `Người nhận không lấy hàng (3 cuộc gọi nhỡ/10p) - Quay về trả hàng (${note})`
      : 'Người nhận không lấy hàng (3 cuộc gọi nhỡ trong 10 phút) - Đang quay về trả hàng';
    await c.execute(
      "INSERT INTO order_status_transitions(order_id,from_status,to_status,changed_by,changed_by_role,reason) VALUES(?,?,'return_in_progress',?,'driver',?)",
      [order.id, order.current_status, req.auth.sub, reasonText],
    );
    await c.commit();
    await createNotification({
      userId: order.customer_user_id,
      role: 'customer',
      type: 'warning',
      title: `Đang hoàn trả đơn ${order.orderCode || '#' + order.id}`,
      body: 'Người nhận không nghe máy (3 cuộc gọi nhỡ/10p). Shipper đang quay về trả hàng cho người gửi.',
      orderId: order.id,
    });
    return res.json({
      message: 'Đã ghi nhận người nhận không lấy hàng. Vui lòng quay về điểm lấy ban đầu và chụp minh chứng trả hàng để nhận tiền vào ví.',
      currentStatus: 'return_in_progress',
      proofImage: proofUrl,
    });
  } catch (e) {
    if (c) await c.rollback();
    return next(e);
  } finally {
    if (c) c.release();
  }
});
router.get('/activity', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    await ensureProofColumns();
    const { commissionPercent, rideCommissionPercent, shopCommissionPercent } = await getPricingSettings();
    const deliveryKeepRatio = Math.max(0, 1 - Number(commissionPercent) / 100);
    const rideKeepRatio = Math.max(0, 1 - Number(rideCommissionPercent) / 100);
    const [orders] = await db.execute(
      `SELECT o.id, o.order_code AS orderCode, o.business_id AS businessId, o.status, o.current_status AS currentStatus,
        o.pickup_address AS pickupAddress, o.delivery_address AS deliveryAddress,
        o.package_description AS packageDescription,
        o.pickup_contact_name AS pickupContactName, o.delivery_contact_name AS deliveryContactName,
        COALESCE(NULLIF(o.pickup_contact_phone, ''), cu.phone) AS pickupContactPhone,
        COALESCE(NULLIF(o.delivery_contact_phone, ''), cu.phone) AS deliveryContactPhone,
        cu.full_name AS customerName,
        cu.phone AS customerPhone,
        CAST(o.pickup_latitude AS DOUBLE) AS pickupLatitude,
        CAST(o.pickup_longitude AS DOUBLE) AS pickupLongitude,
        CAST(o.delivery_latitude AS DOUBLE) AS deliveryLatitude,
        CAST(o.delivery_longitude AS DOUBLE) AS deliveryLongitude,
        CAST(o.delivery_fee AS DOUBLE) AS deliveryFee,
        CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS totalPrice,
        CAST(COALESCE(o.cod_amount, 0) AS DOUBLE) AS codAmount,
        CAST(COALESCE(o.food_subtotal, 0) AS DOUBLE) AS foodSubtotal,
        o.payment_method AS paymentMethod,
        o.payment_status AS paymentStatus,
        COALESCE(
          (SELECT CAST(wt.amount AS DOUBLE)
           FROM wallet_transactions wt
           JOIN wallets w ON w.id = wt.wallet_id
           WHERE w.user_id = o.assigned_driver_user_id
             AND wt.reference_type = 'order'
             AND wt.reference_id = o.id
             AND wt.transaction_type = 'deposit'
           ORDER BY wt.id DESC LIMIT 1),
          ROUND(CAST(o.delivery_fee AS DOUBLE) * CASE WHEN (o.package_description LIKE '[Đặt xe%' OR LOWER(o.package_description) LIKE '%chuyến xe di chuyển%' OR LOWER(o.package_description) LIKE 'đặt xe%') THEN ? ELSE ? END)
        ) AS driverEarning,
        COALESCE(
          (SELECT CAST(wt.amount AS DOUBLE)
           FROM wallet_transactions wt
           JOIN wallets w ON w.id = wt.wallet_id
           WHERE w.user_id = o.assigned_driver_user_id
             AND wt.reference_type = 'order'
             AND wt.reference_id = o.id
             AND wt.transaction_type = 'deposit'
           ORDER BY wt.id DESC LIMIT 1),
          ROUND(CAST(CASE WHEN o.current_status='delivered' THEN o.delivery_fee * (CASE WHEN (o.package_description LIKE '[Đặt xe%' OR LOWER(o.package_description) LIKE '%chuyến xe di chuyển%' OR LOWER(o.package_description) LIKE 'đặt xe%') THEN ? ELSE ? END) ELSE 0 END AS DOUBLE))
        ) AS earnedAmount,
        o.pickup_proof_image AS pickupProofImage,
        o.delivery_proof_image AS deliveryProofImage,
        o.created_at AS createdAt, o.delivered_at AS deliveredAt
      FROM orders o
      LEFT JOIN users cu ON cu.id = o.customer_user_id
      WHERE o.assigned_driver_user_id=?
      ORDER BY o.created_at DESC LIMIT 200`,
      [rideKeepRatio, deliveryKeepRatio, rideKeepRatio, deliveryKeepRatio, req.auth.sub],
    );
    const activeStatuses = new Set(['driver_accepted', 'pickup_in_progress', 'picked_up', 'delivery_in_progress', 'return_in_progress']);
    for (const order of orders) {
      if (!activeStatuses.has(order.currentStatus)) continue;
      if ((order.pickupLatitude == null || order.pickupLongitude == null) && order.pickupAddress) {
        const geo = await geocodeAddress(order.pickupAddress);
        if (geo) {
          order.pickupLatitude = geo.latitude;
          order.pickupLongitude = geo.longitude;
          await db.execute(
            'UPDATE orders SET pickup_latitude=?, pickup_longitude=? WHERE id=? AND pickup_latitude IS NULL',
            [geo.latitude, geo.longitude, order.id],
          ).catch(() => {});
        }
      }
      if ((order.deliveryLatitude == null || order.deliveryLongitude == null) && order.deliveryAddress) {
        const geo = await geocodeAddress(order.deliveryAddress);
        if (geo) {
          order.deliveryLatitude = geo.latitude;
          order.deliveryLongitude = geo.longitude;
          await db.execute(
            'UPDATE orders SET delivery_latitude=?, delivery_longitude=? WHERE id=? AND delivery_latitude IS NULL',
            [geo.latitude, geo.longitude, order.id],
          ).catch(() => {});
        }
      }
    }
    return res.json({
      orders: orders.map(o => ({
        ...o,
        ...computeFoodSettlement(o, shopCommissionPercent),
      })),
    });
  } catch (error) {
    return next(error);
  }
});
router.get('/bank-accounts', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    await ensureWithdrawalTables();
    const [accounts] = await db.execute(
      `SELECT id, bank_name AS bankName, account_number AS accountNumber,
              account_holder AS accountHolder, is_default AS isDefault,
              created_at AS createdAt
       FROM driver_bank_accounts
       WHERE user_id = ?
       ORDER BY is_default DESC, id DESC`,
      [req.auth.sub],
    );
    return res.json({ accounts });
  } catch (error) {
    return next(error);
  }
});

router.post('/bank-accounts', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const bankName = typeof req.body?.bankName === 'string' ? req.body.bankName.trim() : '';
  const accountNumber = typeof req.body?.accountNumber === 'string'
    ? req.body.accountNumber.replace(/\s+/g, '')
    : '';
  const accountHolder = typeof req.body?.accountHolder === 'string'
    ? req.body.accountHolder.trim().toUpperCase()
    : '';
  if (bankName.length < 2 || bankName.length > 100 ||
      !/^[0-9]{6,25}$/.test(accountNumber) ||
      accountHolder.length < 2 || accountHolder.length > 120 ||
      /^[0-9]+$/.test(accountHolder)) {
    return res.status(400).json({ message: 'Số tài khoản chỉ gồm chữ số (6–25 số) và tên chủ tài khoản phải là chữ.' });
  }
  try {
    await ensureWithdrawalTables();
    const [[existing]] = await db.execute(
      'SELECT COUNT(*) AS total FROM driver_bank_accounts WHERE user_id = ?',
      [req.auth.sub],
    );
    const isDefault = Number(existing?.total || 0) === 0 ? 1 : 0;
    const [result] = await db.execute(
      `INSERT INTO driver_bank_accounts (user_id, bank_name, account_number, account_holder, is_default)
       VALUES (?, ?, ?, ?, ?)`,
      [req.auth.sub, bankName, accountNumber, accountHolder, isDefault],
    );
    return res.status(201).json({
      id: result.insertId,
      message: 'Đã thêm tài khoản ngân hàng.',
    });
  } catch (error) {
    return next(error);
  }
});

router.delete('/bank-accounts/:id', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    await ensureWithdrawalTables();
    const [result] = await db.execute(
      'DELETE FROM driver_bank_accounts WHERE id = ? AND user_id = ?',
      [req.params.id, req.auth.sub],
    );
    if (!result.affectedRows) {
      return res.status(404).json({ message: 'Không tìm thấy tài khoản ngân hàng.' });
    }
    return res.json({ message: 'Đã xóa tài khoản ngân hàng.' });
  } catch (error) {
    return next(error);
  }
});

router.get('/withdrawals', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  try {
    await ensureWithdrawalTables();
    const [withdrawals] = await db.execute(
      `SELECT id, bank_name AS bankName, account_number AS accountNumber,
              account_holder AS accountHolder, CAST(amount AS DOUBLE) AS amount,
              status, admin_note AS adminNote, created_at AS createdAt,
              reviewed_at AS reviewedAt
       FROM withdrawal_requests
       WHERE user_id = ?
       ORDER BY created_at DESC LIMIT 50`,
      [req.auth.sub],
    );
    return res.json({ withdrawals });
  } catch (error) {
    return next(error);
  }
});

router.post('/withdrawals', async (req, res, next) => {
  if (req.auth.role !== 'driver') {
    return res.status(403).json({ message: 'Chức năng này dành cho tài xế.' });
  }
  const bankAccountId = Number(req.body?.bankAccountId);
  const amount = Math.round(Number(req.body?.amount));
  if (!Number.isInteger(bankAccountId) || bankAccountId <= 0 ||
      !Number.isFinite(amount) || amount < 10000 || amount > 500000000) {
    return res.status(400).json({ message: 'Số tiền rút tối thiểu là 10.000 đ và cần chọn tài khoản ngân hàng.' });
  }
  let c;
  try {
    await ensureWithdrawalTables();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[bank]] = await c.execute(
      'SELECT bank_name, account_number, account_holder FROM driver_bank_accounts WHERE id = ? AND user_id = ?',
      [bankAccountId, req.auth.sub],
    );
    if (!bank) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy tài khoản ngân hàng đã chọn.' });
    }
    await c.execute(
      "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
      [req.auth.sub],
    );
    const [[wallet]] = await c.execute(
      'SELECT id, balance, status FROM wallets WHERE user_id = ? FOR UPDATE',
      [req.auth.sub],
    );
    if (!wallet || wallet.status !== 'active') {
      await c.rollback();
      return res.status(403).json({ message: 'Ví hiện không khả dụng để rút tiền.' });
    }
    const balanceBefore = Number(wallet.balance || 0);
    if (balanceBefore < amount) {
      await c.rollback();
      return res.status(400).json({ message: 'Số dư ví không đủ để thực hiện yêu cầu rút tiền.' });
    }
    const balanceAfter = balanceBefore - amount;
    await c.execute('UPDATE wallets SET balance = ? WHERE id = ?', [balanceAfter, wallet.id]);
    const [txnResult] = await c.execute(
      `INSERT INTO wallet_transactions
        (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, status)
       VALUES (?, 'withdraw', ?, ?, ?, ?, 'admin', 'pending')`,
      [
        wallet.id,
        amount,
        balanceBefore,
        balanceAfter,
        `Yêu cầu rút tiền về ${bank.bank_name} - ${bank.account_number}`,
      ],
    );
    const [reqResult] = await c.execute(
      `INSERT INTO withdrawal_requests
        (user_id, wallet_id, wallet_transaction_id, bank_name, account_number, account_holder, amount, status)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'pending')`,
      [
        req.auth.sub,
        wallet.id,
        txnResult.insertId,
        bank.bank_name,
        bank.account_number,
        bank.account_holder,
        amount,
      ],
    );
    await c.commit();
    await createNotification({
      userId: req.auth.sub,
      role: 'driver',
      type: 'wallet',
      title: `Trừ ${Number(amount).toLocaleString('vi-VN')} đ — Yêu cầu rút tiền`,
      body: `Rút về ${bank.bank_name} (${bank.account_number}). Số dư còn lại: ${Number(balanceAfter).toLocaleString('vi-VN')} đ.`,
    });
    return res.status(201).json({
      id: reqResult.insertId,
      balance: balanceAfter,
      message: 'Đã gửi yêu cầu rút tiền. Quản trị viên sẽ kiểm tra và duyệt sớm.',
    });
  } catch (error) {
    if (c) await c.rollback();
    return next(error);
  } finally {
    if (c) c.release();
  }
});

module.exports=router;


