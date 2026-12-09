const express=require('express');const db=require('./db');const {requireAuth}=require('./middleware/require-auth');const {requireAdmin}=require('./middleware/authorize');const {ensureWithdrawalTables}=require('./services/withdrawals');const {getPricingSettings,updatePricingSettings}=require('./services/system-settings');const {createNotification}=require('./services/notifications');const router=express.Router();router.use(requireAuth,requireAdmin);
router.use(require('./admin-reports.routes'));
router.get('/users',async(req,res,next)=>{try{const [users]=await db.execute('SELECT id,full_name AS fullName,email,role,status,created_at AS createdAt FROM users ORDER BY created_at DESC LIMIT 500');res.json({users});}catch(e){next(e);}});
router.get('/users/:id',async(req,res,next)=>{try{const [[user]]=await db.execute('SELECT id,full_name AS fullName,email,role,status,created_at AS createdAt FROM users WHERE id=? LIMIT 1',[req.params.id]);if(!user)return res.status(404).json({message:'Không tìm thấy tài khoản.'});const [addresses]=await db.execute('SELECT id,label,contact_name AS contactName,contact_phone AS contactPhone,address_line AS addressLine,ward,district,city,is_default AS isDefault FROM addresses WHERE user_id=? ORDER BY is_default DESC,id',[req.params.id]);const [history]=await db.execute('SELECT old_status AS oldStatus,new_status AS newStatus,reason,created_at AS createdAt FROM account_status_history WHERE user_id=? ORDER BY created_at DESC LIMIT 20',[req.params.id]);res.json({user,addresses,statusHistory:history});}catch(e){next(e);}});
router.patch('/users/:id/status',async(req,res,next)=>{const status=req.body.status;const reason=typeof req.body.reason==='string'?req.body.reason.trim():'';if(!['active','disabled'].includes(status)||reason.length<3||reason.length>500)return res.status(400).json({message:'Trạng thái không hợp lệ hoặc lý do chưa rõ (3–500 ký tự).'});if(String(req.params.id)===String(req.auth.sub)&&status==='disabled')return res.status(400).json({message:'Không thể tự khóa tài khoản quản trị viên đang sử dụng.'});let c;try{c=await db.getConnection();await c.beginTransaction();const [[user]]=await c.execute('SELECT role,status FROM users WHERE id=? FOR UPDATE',[req.params.id]);if(!user){await c.rollback();return res.status(404).json({message:'Không tìm thấy tài khoản.'});}if(user.status===status){await c.rollback();return res.json({message:'Tài khoản đã ở trạng thái này.'});}if(status==='disabled'&&user.role==='admin'){const [[count]]=await c.execute("SELECT COUNT(*) AS total FROM users WHERE role='admin' AND status='active'");if(Number(count.total)<=1){await c.rollback();return res.status(409).json({message:'Không thể khóa quản trị viên cuối cùng đang hoạt động.'});}}await c.execute('UPDATE users SET status=? WHERE id=?',[status,req.params.id]);await c.execute('INSERT INTO account_status_history(user_id,changed_by_user_id,old_status,new_status,reason) VALUES(?,?,?,?,?)',[req.params.id,req.auth.sub,user.status,status,reason]);if(status==='disabled'){await c.execute('UPDATE auth_sessions SET revoked_at=NOW() WHERE user_id=? AND revoked_at IS NULL',[req.params.id]);await c.execute('UPDATE driver_profiles SET is_available=0 WHERE user_id=?',[req.params.id]);}await c.commit();res.json({message:status==='disabled'?'Đã khóa tài khoản và kết thúc các phiên đăng nhập.':'Đã kích hoạt tài khoản.'});}catch(e){if(c)await c.rollback();next(e);}finally{if(c)c.release();}});
router.get('/driver-applications',async(req,res,next)=>{try{const [applications]=await db.execute("SELECT a.id,a.user_id AS userId,u.full_name AS fullName,u.email,a.license_number AS licenseNumber,a.vehicle_type AS vehicleType,a.vehicle_plate AS vehiclePlate,a.vehicle_brand AS vehicleBrand,a.vehicle_model AS vehicleModel,a.status,a.applicant_note AS applicantNote,a.review_note AS reviewNote,a.created_at AS createdAt FROM driver_applications a JOIN users u ON u.id=a.user_id ORDER BY CASE a.status WHEN 'pending' THEN 0 ELSE 1 END,a.created_at DESC");res.json({applications});}catch(e){next(e);}});
router.patch('/driver-applications/:id/review',async(req,res,next)=>{const status=req.body.status;const note=typeof req.body.reviewNote==='string'?req.body.reviewNote.trim():null;if(!['approved','rejected'].includes(status)||(note&&note.length>500)||(status==='rejected'&&(!note||note.length<3)))return res.status(400).json({message:'Kết quả duyệt không hợp lệ; từ chối cần ghi rõ lý do.'});let c;try{c=await db.getConnection();await c.beginTransaction();const [rows]=await c.execute("SELECT * FROM driver_applications WHERE id=? AND status='pending' FOR UPDATE",[req.params.id]);if(!rows.length){await c.rollback();return res.status(404).json({message:'Không tìm thấy hồ sơ đang chờ duyệt.'});}const a=rows[0];await c.execute('UPDATE driver_applications SET status=?,review_note=?,reviewed_by_user_id=?,reviewed_at=NOW() WHERE id=?',[status,note,req.auth.sub,a.id]);if(status==='approved'){await c.execute("UPDATE users SET role='driver' WHERE id=?",[a.user_id]);await c.execute("INSERT INTO driver_profiles (user_id,vehicle_type,vehicle_plate,is_available,approval_status,reviewed_by_user_id,reviewed_at) VALUES (?,?,?,0,'approved',?,NOW()) ON DUPLICATE KEY UPDATE vehicle_type=VALUES(vehicle_type),vehicle_plate=VALUES(vehicle_plate),is_available=0,approval_status='approved',reviewed_by_user_id=VALUES(reviewed_by_user_id),reviewed_at=NOW()",[a.user_id,a.vehicle_type,a.vehicle_plate,req.auth.sub]);await c.execute("INSERT INTO vehicles (driver_user_id,vehicle_type,plate_number,brand,model,review_status,is_active,reviewed_by_user_id,reviewed_at) VALUES (?,?,?,?,?,'approved',1,?,NOW()) ON DUPLICATE KEY UPDATE review_status='approved',is_active=1,reviewed_by_user_id=VALUES(reviewed_by_user_id),reviewed_at=NOW()",[a.user_id,a.vehicle_type,a.vehicle_plate,a.vehicle_brand,a.vehicle_model,req.auth.sub]);}else await c.execute('UPDATE driver_profiles SET is_available=0,approval_status=\'rejected\',review_note=?,reviewed_by_user_id=?,reviewed_at=NOW() WHERE user_id=?',[note,req.auth.sub,a.user_id]);await c.commit();res.json({message:status==='approved'?'Đã duyệt hồ sơ tài xế và phương tiện đăng ký ban đầu.':'Đã từ chối hồ sơ tài xế.'});}catch(e){if(c)await c.rollback();next(e);}finally{if(c)c.release();}});
router.get('/vehicles',async(req,res,next)=>{try{const [vehicles]=await db.execute('SELECT v.id,v.driver_user_id AS driverUserId,u.full_name AS driverName,v.vehicle_type AS vehicleType,v.plate_number AS plateNumber,v.brand,v.model,v.year,v.registration_number AS registrationNumber,v.max_weight_kg AS maxWeightKg,v.insurance_expiry_date AS insuranceExpiryDate,v.last_inspection_date AS lastInspectionDate,v.is_active AS isActive,v.review_status AS reviewStatus,v.review_note AS reviewNote,v.created_at AS createdAt FROM vehicles v JOIN users u ON u.id=v.driver_user_id ORDER BY CASE v.review_status WHEN \'pending\' THEN 0 ELSE 1 END,v.created_at DESC');res.json({vehicles});}catch(e){next(e);}});
router.patch('/vehicles/:id/review',async(req,res,next)=>{const status=req.body.status;const note=typeof req.body.reviewNote==='string'?req.body.reviewNote.trim():null;if(!['approved','rejected'].includes(status)||(note&&note.length>500)||(status==='rejected'&&(!note||note.length<3)))return res.status(400).json({message:'Kết quả duyệt không hợp lệ; từ chối cần ghi rõ lý do.'});const c=await db.getConnection();try{await c.beginTransaction();const [rows]=await c.execute('SELECT driver_user_id FROM vehicles WHERE id=? FOR UPDATE',[req.params.id]);if(!rows.length){await c.rollback();return res.status(404).json({message:'Không tìm thấy phương tiện.'});}await c.execute('UPDATE vehicles SET review_status=?,review_note=?,reviewed_by_user_id=?,reviewed_at=NOW(),is_active=? WHERE id=?',[status,note,req.auth.sub,status==='approved'?1:0,req.params.id]);if(status==='rejected')await c.execute('UPDATE driver_profiles SET is_available=0 WHERE user_id=?',[rows[0].driver_user_id]);await c.commit();res.json({message:status==='approved'?'Đã duyệt phương tiện.':'Đã từ chối phương tiện và tắt trạng thái nhận đơn.'});}catch(e){await c.rollback();next(e);}finally{c.release();}});
router.get('/businesses',async(req,res,next)=>{try{const [businesses]=await db.execute('SELECT b.id,b.business_name AS businessName,b.tax_code AS taxCode,b.phone,b.status,b.created_at AS createdAt,u.full_name AS ownerName,u.email AS ownerEmail FROM businesses b JOIN users u ON u.id=b.owner_user_id ORDER BY b.created_at DESC');res.json({businesses});}catch(e){next(e);}});
router.patch('/businesses/:id/status',async(req,res,next)=>{const status=req.body.status;if(!['active','disabled','pending'].includes(status))return res.status(400).json({message:'Trạng thái doanh nghiệp không hợp lệ.'});try{const [r]=await db.execute('UPDATE businesses SET status=? WHERE id=?',[status,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy doanh nghiệp.'});res.json({message:'Đã cập nhật trạng thái doanh nghiệp.'});}catch(e){next(e);}});
router.get('/withdrawals', async (req, res, next) => {
  try {
    await ensureWithdrawalTables();
    const [withdrawals] = await db.execute(
      `SELECT w.id, w.user_id AS userId, u.full_name AS driverName, u.email AS driverEmail,
              w.bank_name AS bankName, w.account_number AS accountNumber,
              w.account_holder AS accountHolder, CAST(w.amount AS DOUBLE) AS amount,
              w.status, w.admin_note AS adminNote, w.created_at AS createdAt,
              w.reviewed_at AS reviewedAt
       FROM withdrawal_requests w
       JOIN users u ON u.id = w.user_id
       ORDER BY CASE w.status WHEN 'pending' THEN 0 ELSE 1 END, w.created_at DESC
       LIMIT 200`,
    );
    return res.json({ withdrawals });
  } catch (e) {
    return next(e);
  }
});

router.patch('/withdrawals/:id/review', async (req, res, next) => {
  const status = req.body?.status;
  const note = typeof req.body?.reviewNote === 'string' ? req.body.reviewNote.trim() : '';
  if (!['approved', 'rejected'].includes(status) || note.length > 500 || (status === 'rejected' && note.length < 3)) {
    return res.status(400).json({ message: 'Kết quả duyệt không hợp lệ; từ chối cần ghi rõ lý do (ít nhất 3 ký tự).' });
  }
  let c;
  try {
    await ensureWithdrawalTables();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[item]] = await c.execute(
      "SELECT * FROM withdrawal_requests WHERE id = ? AND status = 'pending' FOR UPDATE",
      [req.params.id],
    );
    if (!item) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy yêu cầu rút tiền đang chờ duyệt.' });
    }
    await c.execute(
      'UPDATE withdrawal_requests SET status = ?, admin_note = ?, reviewed_by_user_id = ?, reviewed_at = NOW() WHERE id = ?',
      [status, note || null, req.auth.sub, item.id],
    );
    if (status === 'approved') {
      if (item.wallet_transaction_id) {
        await c.execute(
          "UPDATE wallet_transactions SET status = 'completed' WHERE id = ?",
          [item.wallet_transaction_id],
        );
      }
    } else {
      if (item.wallet_transaction_id) {
        await c.execute(
          "UPDATE wallet_transactions SET status = 'cancelled' WHERE id = ?",
          [item.wallet_transaction_id],
        );
      }
      const [[wallet]] = await c.execute(
        'SELECT id, balance FROM wallets WHERE id = ? FOR UPDATE',
        [item.wallet_id],
      );
      if (wallet) {
        const refundAmount = Number(item.amount || 0);
        const before = Number(wallet.balance || 0);
        const after = before + refundAmount;
        await c.execute('UPDATE wallets SET balance = ? WHERE id = ?', [after, wallet.id]);
        await c.execute(
          `INSERT INTO wallet_transactions
            (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
           VALUES (?, 'refund', ?, ?, ?, ?, 'admin', ?, 'completed')`,
          [
            wallet.id,
            refundAmount,
            before,
            after,
            `Hoàn tiền yêu cầu rút #${item.id} bị từ chối (${note})`,
            item.id,
          ],
        );
      }
    }
    await c.commit();
    const withdrawAmt = Number(item.amount || 0).toLocaleString('vi-VN');
    await createNotification({
      userId: item.user_id,
      type: status === 'approved' ? 'success' : 'wallet',
      title: status === 'approved'
        ? `Rút tiền thành công ${withdrawAmt} đ`
        : `Từ chối rút tiền — Hoàn ${withdrawAmt} đ`,
      body: status === 'approved'
        ? `Yêu cầu rút tiền về ${item.bank_name} (${item.account_number}) đã được duyệt thành công.`
        : `Yêu cầu rút tiền bị từ chối (${note || 'không đạt điều kiện'}). Số tiền đã được hoàn lại vào ví.`,
    });
    return res.json({
      message: status === 'approved'
        ? 'Đã duyệt yêu cầu rút tiền.'
        : 'Đã từ chối yêu cầu rút tiền và hoàn số dư về ví tài xế.',
    });
  } catch (e) {
    if (c) await c.rollback();
    return next(e);
  } finally {
    if (c) c.release();
  }
});

router.get('/settings/pricing', async (_req, res, next) => {
  try {
    const settings = await getPricingSettings({ bypassCache: true });
    return res.json({ settings });
  } catch (e) {
    return next(e);
  }
});

router.patch('/settings/pricing', async (req, res, next) => {
  const commissionPercent = Number(req.body?.commissionPercent);
  const rideCommissionPercent = req.body?.rideCommissionPercent;
  const shopCommissionPercent = req.body?.shopCommissionPercent;
  const includedWeightKg = Number(req.body?.includedWeightKg);
  const feePerKg = Number(req.body?.feePerKg);
  const volumeDivisor = Number(req.body?.volumeDivisor);
  const applyToAllServices = req.body?.applyToAllServices !== false;

  if (!Number.isFinite(commissionPercent) || commissionPercent < 0 || commissionPercent > 80 ||
      (rideCommissionPercent !== undefined &&
        (!Number.isFinite(rideCommissionPercent) || rideCommissionPercent < 0 || rideCommissionPercent > 80)) ||
      (shopCommissionPercent !== undefined &&
        (!Number.isFinite(shopCommissionPercent) || shopCommissionPercent < 0 || shopCommissionPercent > 80)) ||
      !Number.isFinite(includedWeightKg) || includedWeightKg < 0 || includedWeightKg > 1000 ||
      !Number.isFinite(feePerKg) || feePerKg < 0 || feePerKg > 1000000 ||
      !Number.isFinite(volumeDivisor) || volumeDivisor < 0 || volumeDivisor > 100000) {
    return res.status(400).json({ message: 'Thông số chiết khấu hoặc cách tính khối lượng không hợp lệ.' });
  }
  try {
    const { settings, updatedServices } = await updatePricingSettings({
      commissionPercent: Math.round(commissionPercent * 100) / 100,
      ...(rideCommissionPercent === undefined ? {} : {
        rideCommissionPercent: Math.round(rideCommissionPercent * 100) / 100,
      }),
      ...(shopCommissionPercent === undefined ? {} : {
        shopCommissionPercent: Math.round(shopCommissionPercent * 100) / 100,
      }),
      includedWeightKg: Math.round(includedWeightKg * 100) / 100,
      feePerKg: Math.round(feePerKg),
      volumeDivisor: Math.round(volumeDivisor),
      applyToAllServices,
    });
    return res.json({
      settings,
      updatedServices,
      message: applyToAllServices
        ? `Đã lưu cài đặt chiết khấu (${settings.commissionPercent}%) và áp dụng cách tính khối lượng cho ${updatedServices} bảng giá dịch vụ.`
        : `Đã lưu cài đặt chiết khấu (${settings.commissionPercent}%) và cách tính khối lượng.`,
    });
  } catch (e) {
    return next(e);
  }
});

module.exports=router;


