const express=require('express'); const fs=require('fs/promises'); const path=require('path'); const db=require('./db'); const {requireAuth}=require('./middleware/require-auth'); const {getPricingSettings}=require('./services/system-settings'); const router=express.Router();
router.use(requireAuth);

const PRODUCTS_UPLOAD_DIR = path.join(__dirname, '..', 'uploads', 'products');

async function saveProductImage(businessId, dataUrl) {
  if (typeof dataUrl !== 'string' || !dataUrl.trim()) return null;
  const match = dataUrl.trim().match(/^data:image\/(png|jpeg|jpg|webp);base64,([A-Za-z0-9+/=\s]+)$/i);
  if (!match) throw Object.assign(new Error('Định dạng ảnh không hợp lệ (chỉ hỗ trợ PNG/JPG/WEBP).'), { status: 400 });
  const ext = match[1].toLowerCase() === 'jpeg' ? 'jpg' : match[1].toLowerCase();
  const buffer = Buffer.from(match[2].replace(/\s+/g, ''), 'base64');
  if (!buffer.length || buffer.length > 5 * 1024 * 1024) {
    throw Object.assign(new Error('Ảnh món ăn phải nhỏ hơn 5MB.'), { status: 400 });
  }
  await fs.mkdir(PRODUCTS_UPLOAD_DIR, { recursive: true });
  const filename = `biz_${businessId}_${Date.now()}_${Math.random().toString(36).slice(2, 7)}.${ext}`;
  await fs.writeFile(path.join(PRODUCTS_UPLOAD_DIR, filename), buffer);
  return `/uploads/products/${filename}`;
}

let productsTableReady = false;
async function ensureProductsTable() {
  if (productsTableReady) return;
  await db.execute(`
    CREATE TABLE IF NOT EXISTS business_products (
      id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
      business_id BIGINT UNSIGNED NOT NULL,
      name VARCHAR(180) NOT NULL,
      category VARCHAR(60) NOT NULL DEFAULT 'general',
      price DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
      stock INT NOT NULL DEFAULT 99,
      description TEXT NULL,
      image_url VARCHAR(500) NULL,
      is_available TINYINT(1) NOT NULL DEFAULT 1,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
      INDEX idx_business_products_business (business_id, is_available),
      CONSTRAINT fk_business_products_business
        FOREIGN KEY (business_id) REFERENCES businesses(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);
  productsTableReady = true;
}

const VALID_CATEGORIES = new Set(['food', 'drink', 'combo']);

router.get('/marketplace/products', async (req, res, next) => {
  try {
    await ensureProductsTable();
    const category = typeof req.query.category === 'string' ? req.query.category.trim().toLowerCase() : '';
    const params = [];
    let where = "p.is_available = 1 AND b.status <> 'disabled'";
    if (category && VALID_CATEGORIES.has(category)) {
      where += ' AND p.category = ?';
      params.push(category);
    }
    const [products] = await db.execute(
      `SELECT p.id, p.business_id AS businessId, p.name, p.category,
              CAST(p.price AS DOUBLE) AS price, p.description, p.image_url AS imageUrl,
              b.business_name AS businessName, b.phone AS businessPhone, b.status AS businessStatus,
              COALESCE(
                (SELECT CONCAT_WS(', ', NULLIF(a.address_line, ''), NULLIF(a.ward, ''), NULLIF(a.city, ''))
                 FROM addresses a WHERE a.user_id = b.owner_user_id ORDER BY a.is_default DESC, a.id DESC LIMIT 1),
                ''
              ) AS businessAddress,
              (SELECT CAST(a.latitude AS DOUBLE)
               FROM addresses a WHERE a.user_id = b.owner_user_id AND a.latitude IS NOT NULL ORDER BY a.is_default DESC, a.id DESC LIMIT 1) AS businessLatitude,
              (SELECT CAST(a.longitude AS DOUBLE)
               FROM addresses a WHERE a.user_id = b.owner_user_id AND a.longitude IS NOT NULL ORDER BY a.is_default DESC, a.id DESC LIMIT 1) AS businessLongitude
       FROM business_products p
       JOIN businesses b ON b.id = p.business_id
       WHERE ${where}
       ORDER BY (b.status = 'active') DESC, p.created_at DESC
       LIMIT 100`,
      params,
    );
    const { shopCommissionPercent } = await getPricingSettings();
    const keepRatio = Math.max(0, 1 - Number(shopCommissionPercent) / 100);
    const enriched = products.map(p => ({
      ...p,
      shopCommissionPercent,
      netPrice: Math.round(Number(p.price || 0) * keepRatio),
    }));
    return res.json({ products: enriched, shopCommissionPercent });
  } catch (e) {
    return next(e);
  }
});

async function resolveBusiness(req,res){const [rows]=await db.execute(`SELECT b.id,b.owner_user_id AS ownerUserId,b.business_name AS businessName,b.tax_code AS taxCode,b.phone,b.status,be.permission_level AS permissionLevel FROM businesses b LEFT JOIN business_employees be ON be.business_id=b.id AND be.user_id=? AND be.status='active' WHERE b.id=? AND b.status<>'disabled' LIMIT 1`,[req.auth.sub,req.params.businessId]);const b=rows[0];if(!b||(String(b.ownerUserId)!==String(req.auth.sub)&&!b.permissionLevel)){res.status(404).json({message:'Không tìm thấy doanh nghiệp hoặc bạn không có quyền truy cập.'});return null;}return b;}
function ownerOnly(b,req,res){if(String(b.ownerUserId)!==String(req.auth.sub)){res.status(403).json({message:'Chỉ chủ doanh nghiệp mới được thực hiện thao tác này.'});return false;}return true;}
router.get('/me',async(req,res,next)=>{try{const [rows]=await db.execute(`SELECT DISTINCT b.id,b.owner_user_id AS ownerUserId,b.business_name AS businessName,b.tax_code AS taxCode,b.phone,b.status,b.created_at AS createdAt,CASE WHEN b.owner_user_id=? THEN 'business_admin' ELSE be.permission_level END AS permissionLevel FROM businesses b LEFT JOIN business_employees be ON be.business_id=b.id AND be.user_id=? AND be.status='active' WHERE b.owner_user_id=? OR be.user_id=? ORDER BY b.created_at DESC`,[req.auth.sub,req.auth.sub,req.auth.sub,req.auth.sub]);res.json({businesses:rows});}catch(e){next(e);}});
router.post('/',async(req,res,next)=>{const name=typeof req.body.businessName==='string'?req.body.businessName.trim():'';const tax=typeof req.body.taxCode==='string'?req.body.taxCode.trim():null;const phone=typeof req.body.phone==='string'?req.body.phone.trim():null;if(!name||name.length>180||(tax&&tax.length>32)||(phone&&!/^[+0-9() .-]{8,24}$/.test(phone)))return res.status(400).json({message:'Thông tin doanh nghiệp không hợp lệ.'});if(!['customer','business'].includes(req.auth.role))return res.status(403).json({message:'Tài khoản này không thể đăng ký doanh nghiệp.'});try{const [r]=await db.execute("INSERT INTO businesses (owner_user_id,business_name,tax_code,phone,status) VALUES (?,?,?,?,'pending')",[req.auth.sub,name,tax||null,phone||null]);await db.execute("UPDATE users SET role='business' WHERE id=? AND role='customer'",[req.auth.sub]);res.status(201).json({id:r.insertId,status:'pending',message:'Đã gửi đăng ký doanh nghiệp để quản trị viên duyệt.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Mã số thuế đã được sử dụng.'});next(e);}});
router.get('/:businessId',async(req,res,next)=>{try{const b=await resolveBusiness(req,res);if(!b)return;res.json({business:b});}catch(e){next(e);}});
router.patch('/:businessId',async(req,res,next)=>{const name=typeof req.body.businessName==='string'?req.body.businessName.trim():'';const tax=typeof req.body.taxCode==='string'?req.body.taxCode.trim():null;const phone=typeof req.body.phone==='string'?req.body.phone.trim():null;if(!name||name.length>180||(tax&&tax.length>32)||(phone&&!/^[+0-9() .-]{8,24}$/.test(phone)))return res.status(400).json({message:'Thông tin doanh nghiệp không hợp lệ.'});try{const b=await resolveBusiness(req,res);if(!b||!ownerOnly(b,req,res))return;await db.execute('UPDATE businesses SET business_name=?,tax_code=?,phone=? WHERE id=?',[name,tax||null,phone||null,b.id]);res.json({message:'Đã cập nhật doanh nghiệp.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Mã số thuế đã được sử dụng.'});next(e);}});

router.get('/:businessId/products', async (req, res, next) => {
  try {
    await ensureProductsTable();
    const b = await resolveBusiness(req, res);
    if (!b) return;
    const [products] = await db.execute(
      `SELECT id, business_id AS businessId, name, category,
              CAST(price AS DOUBLE) AS price, stock, description,
              image_url AS imageUrl, is_available AS isAvailable,
              created_at AS createdAt, updated_at AS updatedAt
       FROM business_products
       WHERE business_id = ?
       ORDER BY created_at DESC`,
      [b.id],
    );
    const { shopCommissionPercent } = await getPricingSettings();
    const keepRatio = Math.max(0, 1 - Number(shopCommissionPercent) / 100);
    const enriched = products.map(p => ({
      ...p,
      shopCommissionPercent,
      netPrice: Math.round(Number(p.price || 0) * keepRatio),
    }));
    return res.json({ products: enriched, shopCommissionPercent });
  } catch (e) {
    return next(e);
  }
});

router.post('/:businessId/products', async (req, res, next) => {
  try {
    await ensureProductsTable();
    const b = await resolveBusiness(req, res);
    if (!b || !ownerOnly(b, req, res)) return;
    const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';
    const categoryRaw = typeof req.body.category === 'string' ? req.body.category.trim().toLowerCase() : 'food';
    const category = VALID_CATEGORIES.has(categoryRaw) ? categoryRaw : 'food';
    const price = Number(req.body.price);
    const stock = req.body.stock == null ? 99 : Math.floor(Number(req.body.stock));
    const description = typeof req.body.description === 'string' ? req.body.description.trim() : '';
    const isAvailable = req.body.isAvailable === false ? 0 : 1;
    if (!name || name.length > 180 || !Number.isFinite(price) || price < 0 || price > 1000000000 ||
        !Number.isFinite(stock) || stock < 0 || stock > 1000000 || description.length > 1000) {
      return res.status(400).json({ message: 'Thông tin sản phẩm không hợp lệ.' });
    }
    let imageUrl = null;
    if (req.body.imageData) {
      imageUrl = await saveProductImage(b.id, req.body.imageData);
    }
    const [r] = await db.execute(
      `INSERT INTO business_products (business_id, name, category, price, stock, description, image_url, is_available)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [b.id, name, category, price, stock, description || null, imageUrl, isAvailable],
    );
    return res.status(201).json({
      id: r.insertId,
      imageUrl,
      message: 'Đã đăng món thành công.',
    });
  } catch (e) {
    if (e.status) return res.status(e.status).json({ message: e.message });
    return next(e);
  }
});

router.patch('/:businessId/products/:productId', async (req, res, next) => {
  try {
    await ensureProductsTable();
    const b = await resolveBusiness(req, res);
    if (!b || !ownerOnly(b, req, res)) return;
    const [[existing]] = await db.execute(
      'SELECT * FROM business_products WHERE id = ? AND business_id = ? LIMIT 1',
      [req.params.productId, b.id],
    );
    if (!existing) return res.status(404).json({ message: 'Không tìm thấy sản phẩm.' });

    const name = req.body.name !== undefined ? String(req.body.name).trim() : existing.name;
    const categoryRaw = req.body.category !== undefined ? String(req.body.category).trim().toLowerCase() : existing.category;
    const category = VALID_CATEGORIES.has(categoryRaw) ? categoryRaw : existing.category;
    const price = req.body.price !== undefined ? Number(req.body.price) : Number(existing.price);
    const stock = req.body.stock !== undefined ? Math.floor(Number(req.body.stock)) : Number(existing.stock);
    const description = req.body.description !== undefined ? String(req.body.description).trim() : (existing.description || '');
    const isAvailable = req.body.isAvailable !== undefined ? (req.body.isAvailable ? 1 : 0) : existing.is_available;

    if (!name || name.length > 180 || !Number.isFinite(price) || price < 0 || price > 1000000000 ||
        !Number.isFinite(stock) || stock < 0 || stock > 1000000 || description.length > 1000) {
      return res.status(400).json({ message: 'Thông tin sản phẩm không hợp lệ.' });
    }
    let imageUrl = existing.image_url;
    if (req.body.removeImage === true) {
      imageUrl = null;
    } else if (req.body.imageData) {
      imageUrl = await saveProductImage(b.id, req.body.imageData);
    }
    await db.execute(
      `UPDATE business_products
       SET name = ?, category = ?, price = ?, stock = ?, description = ?, image_url = ?, is_available = ?
       WHERE id = ? AND business_id = ?`,
      [name, category, price, stock, description || null, imageUrl, isAvailable, existing.id, b.id],
    );
    return res.json({ message: 'Đã cập nhật món.', imageUrl });
  } catch (e) {
    if (e.status) return res.status(e.status).json({ message: e.message });
    return next(e);
  }
});

router.delete('/:businessId/products/:productId', async (req, res, next) => {
  try {
    await ensureProductsTable();
    const b = await resolveBusiness(req, res);
    if (!b || !ownerOnly(b, req, res)) return;
    const [r] = await db.execute(
      'DELETE FROM business_products WHERE id = ? AND business_id = ?',
      [req.params.productId, b.id],
    );
    if (!r.affectedRows) return res.status(404).json({ message: 'Không tìm thấy sản phẩm.' });
    return res.json({ message: 'Đã xóa sản phẩm.' });
  } catch (e) {
    return next(e);
  }
});

router.get('/:businessId/employees',async(req,res,next)=>{try{const b=await resolveBusiness(req,res);if(!b)return;if(req.auth.role==='employee'&&b.permissionLevel!=='business_admin')return res.status(403).json({message:'Bạn không có quyền xem danh sách nhân viên.'});const [rows]=await db.execute(`SELECT be.id,u.id AS userId,u.full_name AS fullName,u.email,be.permission_level AS permissionLevel,be.status,be.created_at AS createdAt FROM business_employees be JOIN users u ON u.id=be.user_id WHERE be.business_id=? ORDER BY be.id`,[b.id]);res.json({employees:rows});}catch(e){next(e);}});
router.post('/:businessId/employees',async(req,res,next)=>{const email=typeof req.body.email==='string'?req.body.email.trim().toLowerCase():'';const permission=req.body.permissionLevel||'order_create';if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)||!['order_create','order_manage','business_admin'].includes(permission))return res.status(400).json({message:'Email hoặc quyền nhân viên không hợp lệ.'});try{const b=await resolveBusiness(req,res);if(!b||!ownerOnly(b,req,res))return;const [users]=await db.execute("SELECT id,role,status FROM users WHERE email=? AND status='active' LIMIT 1",[email]);if(!users.length)return res.status(404).json({message:'Không tìm thấy tài khoản đang hoạt động với email này.'});const target=users[0];if(['admin','driver','business'].includes(target.role)||String(target.id)===String(b.ownerUserId))return res.status(409).json({message:'Tài khoản này không thể được thêm làm nhân viên.'});const c=await db.getConnection();try{await c.beginTransaction();await c.execute("INSERT INTO business_employees (business_id,user_id,permission_level,status) VALUES (?,?,?,'active') ON DUPLICATE KEY UPDATE permission_level=VALUES(permission_level),status='active'",[b.id,target.id,permission]);await c.execute("UPDATE users SET role='employee' WHERE id=? AND role='customer'",[target.id]);await c.commit();}catch(e){await c.rollback();throw e;}finally{c.release();}res.status(201).json({message:'Đã thêm nhân viên.'});}catch(e){next(e);}});
router.patch('/:businessId/employees/:employeeId',async(req,res,next)=>{const permission=req.body.permissionLevel;if(!['order_create','order_manage','business_admin'].includes(permission))return res.status(400).json({message:'Quyền nhân viên không hợp lệ.'});try{const b=await resolveBusiness(req,res);if(!b||!ownerOnly(b,req,res))return;const [r]=await db.execute('UPDATE business_employees SET permission_level=? WHERE id=? AND business_id=? AND status=\'active\'',[permission,req.params.employeeId,b.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy nhân viên đang hoạt động.'});res.json({message:'Đã cập nhật quyền nhân viên.'});}catch(e){next(e);}});
router.delete('/:businessId/employees/:employeeId',async(req,res,next)=>{try{const b=await resolveBusiness(req,res);if(!b||!ownerOnly(b,req,res))return;const c=await db.getConnection();try{await c.beginTransaction();const [items]=await c.execute('SELECT user_id FROM business_employees WHERE id=? AND business_id=? AND status=\'active\' FOR UPDATE',[req.params.employeeId,b.id]);if(!items.length){await c.rollback();return res.status(404).json({message:'Không tìm thấy nhân viên.'});}await c.execute("UPDATE business_employees SET status='disabled' WHERE id=?",[req.params.employeeId]);const [remaining]=await c.execute("SELECT 1 FROM business_employees WHERE user_id=? AND status='active' LIMIT 1",[items[0].user_id]);if(!remaining.length)await c.execute("UPDATE users SET role='customer' WHERE id=? AND role='employee'",[items[0].user_id]);await c.commit();}catch(e){await c.rollback();throw e;}finally{c.release();}res.json({message:'Đã gỡ nhân viên khỏi doanh nghiệp.'});}catch(e){next(e);}});
router.get('/:businessId/orders',async(req,res,next)=>{try{const b=await resolveBusiness(req,res);if(!b)return;if(req.auth.role==='employee'&&!['business_admin','order_manage'].includes(b.permissionLevel))return res.status(403).json({message:'Bạn không có quyền xem lịch sử đơn và chi phí.'});const {shopCommissionPercent}=await getPricingSettings();const keepRatio=Math.max(0,1-Number(shopCommissionPercent||0)/100);const [rows]=await db.execute(`SELECT o.id, o.order_code AS orderCode, o.status, COALESCE(o.current_status, o.status, 'pending_assignment') AS currentStatus, CAST(o.delivery_fee AS DOUBLE) AS deliveryFee, CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS totalPrice, CAST(COALESCE(o.cod_amount, 0) AS DOUBLE) AS codAmount, o.package_description AS packageDescription, o.pickup_address AS pickupAddress, o.delivery_address AS deliveryAddress, o.delivery_contact_name AS deliveryContactName, COALESCE(NULLIF(o.delivery_contact_phone,''), cu.phone) AS deliveryContactPhone, CAST(o.pickup_latitude AS DOUBLE) AS pickupLatitude, CAST(o.pickup_longitude AS DOUBLE) AS pickupLongitude, CAST(o.delivery_latitude AS DOUBLE) AS deliveryLatitude, CAST(o.delivery_longitude AS DOUBLE) AS deliveryLongitude, d.full_name AS driverName, d.phone AS driverPhone, dp.vehicle_plate AS driverPlate, CAST(dp.current_latitude AS DOUBLE) AS driverLatitude, CAST(dp.current_longitude AS DOUBLE) AS driverLongitude, o.created_at AS createdAt FROM orders o LEFT JOIN users cu ON cu.id=o.customer_user_id LEFT JOIN users d ON d.id=o.assigned_driver_user_id LEFT JOIN driver_profiles dp ON dp.user_id=o.assigned_driver_user_id WHERE o.business_id=? ORDER BY o.created_at DESC LIMIT 200`,[b.id]);const enriched=rows.map(o=>{const foodSub=Math.max(0,Math.round((Number(o.totalPrice||0)-Number(o.deliveryFee||0))>0?(Number(o.totalPrice||0)-Number(o.deliveryFee||0)):Number(o.codAmount||0)));return {...o,foodSubtotal:foodSub,shopCommissionPercent,shopPayoutAmount:Math.round(foodSub*keepRatio)};});const [[summary]]=await db.execute("SELECT COUNT(*) AS orderCount,COALESCE(SUM(delivery_fee),0) AS totalDeliveryCost FROM orders WHERE business_id=? AND status<>'cancelled'",[b.id]);res.json({orders:enriched,summary,shopCommissionPercent});}catch(e){next(e);}});

router.get('/:businessId/orders/:orderId', async (req, res, next) => {
  try {
    const b = await resolveBusiness(req, res);
    if (!b) return;
    const [[order]] = await db.execute(
      `SELECT o.id, o.order_code AS orderCode, o.status,
              COALESCE(o.current_status, o.status, 'pending_assignment') AS currentStatus,
              CAST(o.delivery_fee AS DOUBLE) AS deliveryFee,
              CAST(COALESCE(o.total_price, o.delivery_fee, 0) AS DOUBLE) AS totalPrice,
              o.package_description AS packageDescription,
              o.pickup_address AS pickupAddress,
              o.delivery_address AS deliveryAddress,
              o.delivery_contact_name AS deliveryContactName,
              COALESCE(NULLIF(o.delivery_contact_phone,''), cu.phone) AS deliveryContactPhone,
              CAST(o.pickup_latitude AS DOUBLE) AS pickupLatitude,
              CAST(o.pickup_longitude AS DOUBLE) AS pickupLongitude,
              CAST(o.delivery_latitude AS DOUBLE) AS deliveryLatitude,
              CAST(o.delivery_longitude AS DOUBLE) AS deliveryLongitude,
              d.full_name AS driverName, d.phone AS driverPhone,
              dp.vehicle_plate AS driverPlate,
              CAST(dp.current_latitude AS DOUBLE) AS driverLatitude,
              CAST(dp.current_longitude AS DOUBLE) AS driverLongitude,
              o.created_at AS createdAt
       FROM orders o
       LEFT JOIN users cu ON cu.id = o.customer_user_id
       LEFT JOIN users d ON d.id = o.assigned_driver_user_id
       LEFT JOIN driver_profiles dp ON dp.user_id = o.assigned_driver_user_id
       WHERE o.id = ? AND o.business_id = ?
       LIMIT 1`,
      [req.params.orderId, b.id],
    );
    if (!order) return res.status(404).json({ message: 'Không tìm thấy đơn hàng của cửa hàng.' });
    return res.json({ order });
  } catch (e) {
    return next(e);
  }
});
module.exports=router;

