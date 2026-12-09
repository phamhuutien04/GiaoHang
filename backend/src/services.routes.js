const express = require('express');
const crypto = require('crypto');
const db = require('./db');
const { deliveryDiscount } = require('./services/delivery-discount');
const { packageFees } = require('./services/package-fees');
const { sharedRates, missingRateMessage } = require('./services/shared-rates');
const { getPricingSettings } = require('./services/system-settings');
const { geocodeAddress } = require('./services/geocode');
const { requireAuth } = require('./middleware/require-auth');
const { requireAdmin, authorize } = require('./middleware/authorize');
const router = express.Router();
const serviceTypes = new Set(['standard','express','overnight']);
const publicRateFields = [
  'id', 'service_type', 'city', 'min_weight_kg', 'max_weight_kg', 'base_fee',
  'per_km_fee', 'included_distance_km', 'included_weight_kg', 'fee_per_kg',
  'service_surcharge', 'bulky_surcharge', 'coverage_radius_km', 'max_distance_km',
  'estimated_hours', 'price_version',
];
const money = value => Math.round(Number(value) || 0);
const finite = value => Number.isFinite(Number(value));
const positive = value => finite(value) && Number(value) > 0;
const isCoordinateNumber = value =>
  (typeof value === 'number' || (typeof value === 'string' && value.trim() !== '')) &&
  finite(value);
const validCoordinate = (lat,lon) => isCoordinateNumber(lat)&&isCoordinateNumber(lon)&&Number(lat)>=-90&&Number(lat)<=90&&Number(lon)>=-180&&Number(lon)<=180;
const haversineKm = (lat1,lon1,lat2,lon2) => {
  const radians = d => d * Math.PI / 180;
  const dLat=radians(lat2-lat1), dLon=radians(lon2-lon1);
  const a=Math.sin(dLat/2)**2+Math.cos(radians(lat1))*Math.cos(radians(lat2))*Math.sin(dLon/2)**2;
  return 6371.0088*2*Math.atan2(Math.sqrt(a),Math.sqrt(1-a));
};
router.use(requireAuth);

router.post('/estimate', authorize('customer'), async (req, res, next) => {
  const { serviceType, weightKg, dimensions = [], discountCode } = req.body || {};
  if (!serviceTypes.has(serviceType) || !positive(weightKg) || Number(weightKg) > 2000 ||
      !Array.isArray(dimensions) || ![0, 3].includes(dimensions.length) ||
      dimensions.some(side => !positive(side) || Number(side) > 2000)) {
    return res.status(400).json({ message: 'Dịch vụ, khối lượng hoặc kích thước không hợp lệ.' });
  }
  try {
    const [service] = await sharedRates(Number(weightKg), serviceType);
    if (!service) return res.status(409).json({ message: missingRateMessage });
    const pricingSettings = await getPricingSettings();
    const { baseFee, weightFee, serviceSurcharge, bulkySurcharge } =
      packageFees(service, Number(weightKg), dimensions.map(Number), pricingSettings);
    const amount = baseFee + weightFee + serviceSurcharge + bulkySurcharge;
    const voucher = await deliveryDiscount(discountCode, amount);
    if (voucher.error) return res.status(422).json({ message: voucher.error });
    const total = amount - voucher.discount;
    return res.json({ minimum: total, maximum: total, discount: voucher.discount });
  } catch (error) {
    return next(error);
  }
});

router.get('/', authorize('customer'), async (req, res, next) => {
  const weight = Number(req.query.weightKg || 0);
  if (!finite(weight) || weight < 0) return res.status(400).json({ message: 'Khối lượng không hợp lệ.' });
  try {
    const rates = await sharedRates(weight);
    const unique = new Map();
    for (const rate of rates) {
      if (!unique.has(rate.service_type)) {
        unique.set(rate.service_type, Object.fromEntries(
          publicRateFields.map(key => [key.replace(/_([a-z])/g, (_, letter) => letter.toUpperCase()), rate[key]]),
        ));
      }
    }
    return res.json({ services: [...unique.values()] });
  } catch (error) {
    return next(error);
  }
});

router.post('/quotes',authorize('customer'),async(req,res,next)=>{
  const {
    serviceId, serviceType, pickupAddressId, deliveryAddressId,
    pickup, delivery, pickupAddress: pickupAddressText, deliveryAddress: deliveryAddressText,
    businessId, city: requestedCity, package: pkg, discountCode,
  } = req.body || {};
  const description=typeof pkg?.description==='string'?pkg.description.trim():'';
  const weight=Number(pkg?.weightKg);
  const length=pkg?.lengthCm==null?null:Number(pkg.lengthCm);
  const width=pkg?.widthCm==null?null:Number(pkg.widthCm);
  const height=pkg?.heightCm==null?null:Number(pkg.heightCm);
  const cleanPickupText = typeof pickupAddressText === 'string' ? pickupAddressText.trim() : '';
  const cleanDeliveryText = typeof deliveryAddressText === 'string' ? deliveryAddressText.trim() : '';
  
  // Validate input
  if(serviceId == null ? !serviceTypes.has(serviceType) :
      !Number.isSafeInteger(Number(serviceId))||Number(serviceId)<1){
    return res.status(400).json({message:'Service ID không hợp lệ'});
  }
  if(!pickupAddressId && !businessId && !cleanPickupText && !validCoordinate(pickup?.latitude,pickup?.longitude)){
    return res.status(400).json({message:'Cần chọn hoặc nhập địa chỉ lấy hàng hợp lệ'});
  }
  if(!deliveryAddressId && !cleanDeliveryText && !validCoordinate(delivery?.latitude,delivery?.longitude)){
    return res.status(400).json({message:'Cần chọn hoặc nhập địa chỉ giao hàng hợp lệ'});
  }
  if(description.length<2||description.length>500||!positive(weight)||weight>2000){
    return res.status(400).json({message:'Mô tả hàng, khối lượng không hợp lệ'});
  }
  if([length,width,height].some(x=>x!==null&&(!positive(x)||x>2000))||[length,width,height].some(x=>x!==null)!==[length,width,height].every(x=>x!==null)){
    return res.status(400).json({message:'Kích thước cần nhập đủ cả 3 chiều hoặc không nhập'});
  }
  try{
    // Saved addresses are optional: the create-order screen also supports
    // manually entered addresses and sends their coordinates directly.
    let pickupAddr;
    let shopAddressFallback = cleanPickupText;
    if(pickupAddressId){
      [[pickupAddr]]=await db.execute(
        'SELECT id, city, latitude, longitude FROM addresses WHERE id=? AND user_id=? LIMIT 1',
        [pickupAddressId, req.auth.sub]
      );
      if(!pickupAddr)return res.status(400).json({message:'Địa chỉ lấy hàng không tồn tại'});
      if(validCoordinate(pickup?.latitude,pickup?.longitude)&&(
        !validCoordinate(pickupAddr.latitude,pickupAddr.longitude)||
        (requestedCity&&String(pickupAddr.city).trim().toLocaleLowerCase('vi')!==String(requestedCity).trim().toLocaleLowerCase('vi'))
      )){
        pickupAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(pickup.latitude),longitude:Number(pickup.longitude)};
      }
    }else if(validCoordinate(pickup?.latitude,pickup?.longitude)){
      pickupAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(pickup.latitude),longitude:Number(pickup.longitude)};
    }else if(businessId && Number.isSafeInteger(Number(businessId)) && Number(businessId) > 0){
      const [[bizAddr]] = await db.execute(
        `SELECT a.city, a.latitude, a.longitude,
                CONCAT_WS(', ', NULLIF(a.address_line, ''), NULLIF(a.ward, ''), NULLIF(a.city, '')) AS fullAddress
         FROM businesses b
         LEFT JOIN addresses a ON a.user_id = b.owner_user_id
         WHERE b.id = ? AND b.status <> 'disabled'
         ORDER BY a.is_default DESC, a.id DESC LIMIT 1`,
        [Number(businessId)]
      );
      if (bizAddr?.fullAddress && !shopAddressFallback) {
        shopAddressFallback = bizAddr.fullAddress;
      }
      pickupAddr = {
        id: null,
        city: String(requestedCity || bizAddr?.city || '').trim(),
        latitude: bizAddr?.latitude != null ? Number(bizAddr.latitude) : null,
        longitude: bizAddr?.longitude != null ? Number(bizAddr.longitude) : null,
      };
    }else{
      pickupAddr={id:null,city:String(requestedCity||'').trim(),latitude:null,longitude:null};
    }

    let deliveryAddr;
    if(deliveryAddressId){
      [[deliveryAddr]]=await db.execute(
        'SELECT id, city, latitude, longitude FROM addresses WHERE id=? AND user_id=? LIMIT 1',
        [deliveryAddressId, req.auth.sub]
      );
      if(!deliveryAddr)return res.status(400).json({message:'Địa chỉ giao hàng không tồn tại'});
      if(validCoordinate(delivery?.latitude,delivery?.longitude)&&(
        !validCoordinate(deliveryAddr.latitude,deliveryAddr.longitude)||
        (requestedCity&&String(deliveryAddr.city).trim().toLocaleLowerCase('vi')!==String(requestedCity).trim().toLocaleLowerCase('vi'))
      )){
        deliveryAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(delivery.latitude),longitude:Number(delivery.longitude)};
      }
    }else if(validCoordinate(delivery?.latitude,delivery?.longitude)){
      deliveryAddr={id:null,city:String(requestedCity||pickupAddr.city||'').trim(),latitude:Number(delivery.latitude),longitude:Number(delivery.longitude)};
    }else{
      deliveryAddr={id:null,city:String(requestedCity||pickupAddr.city||'').trim(),latitude:null,longitude:null};
    }

    const [geoPickup, geoDelivery] = await Promise.all([
      !validCoordinate(pickupAddr.latitude, pickupAddr.longitude) && shopAddressFallback
        ? geocodeAddress(shopAddressFallback)
        : Promise.resolve(null),
      !validCoordinate(deliveryAddr.latitude, deliveryAddr.longitude) && cleanDeliveryText
        ? geocodeAddress(cleanDeliveryText)
        : Promise.resolve(null),
    ]);
    if (geoPickup) {
      pickupAddr.latitude = geoPickup.latitude;
      pickupAddr.longitude = geoPickup.longitude;
    }
    if (geoDelivery) {
      deliveryAddr.latitude = geoDelivery.latitude;
      deliveryAddr.longitude = geoDelivery.longitude;
    }

    if (!validCoordinate(pickupAddr.latitude, pickupAddr.longitude) ||
        !validCoordinate(deliveryAddr.latitude, deliveryAddr.longitude)) {
      return res.status(400).json({ message: 'Chưa xác định được tọa độ quán hoặc địa chỉ giao. Bạn hãy bấm Tìm hoặc Dùng GPS cho địa chỉ giao.' });
    }
    const distanceKm=Number(haversineKm(Number(pickupAddr.latitude),Number(pickupAddr.longitude),Number(deliveryAddr.latitude),Number(deliveryAddr.longitude)).toFixed(3));
    if (businessId && distanceKm > 30) {
      return res.status(422).json({ message: `Khoảng cách từ quán đến bạn là ${distanceKm.toFixed(1)} km, vượt giới hạn giao đồ ăn 30 km.` });
    }
    let service;
    if (serviceId != null) {
      [[service]] = await db.execute('SELECT * FROM service_pricing WHERE id=? LIMIT 1', [serviceId]);
      if (!service || !service.is_active) {
        return res.status(409).json({ message: 'Dịch vụ không tồn tại hoặc đã ngừng hoạt động.' });
      }
    } else {
      [service] = await sharedRates(weight, serviceType);
      if (!service) return res.status(409).json({ message: missingRateMessage });
    }
    if(weight<Number(service.min_weight_kg)||weight>Number(service.max_weight_kg))return res.status(422).json({message:`Khối lượng phải nằm trong khoảng ${service.min_weight_kg}–${service.max_weight_kg} kg.`});
    const [banned]=await db.execute('SELECT name,keyword FROM prohibited_goods WHERE is_active=1');
    const descriptionFolded=description.toLocaleLowerCase('vi');
    const matched=banned.find(item=>descriptionFolded.includes(String(item.keyword).toLocaleLowerCase('vi')));
    if(matched)return res.status(422).json({message:`Hàng hóa thuộc danh mục không nhận vận chuyển: ${matched.name}.`});
    if(distanceKm>Number(service.max_distance_km))return res.status(422).json({message:`Tuyến dài ${distanceKm} km, vượt giới hạn ${service.max_distance_km} km của dịch vụ.`});
    const pricingSettings = await getPricingSettings();
    const {
      chargeableWeight, baseFee: base, weightFee, serviceSurcharge: serviceFee,
      bulkySurcharge: bulky,
    } = packageFees(service, weight, length === null ? [] : [length, width, height], pricingSettings);
    const distance=money(Math.max(0,distanceKm-Number(service.included_distance_km))*Number(service.per_km_fee));
    const beforeDiscount=base+distance+weightFee+serviceFee+bulky;
    const voucher = await deliveryDiscount(discountCode, beforeDiscount);
    if (voucher.error) return res.status(422).json({ message: voucher.error });
    const { discount, code: appliedDiscount } = voucher;
    const total=Math.max(0,beforeDiscount-discount);
    const breakdown={baseFee:base,distanceFee:distance,weightFee,serviceSurcharge:serviceFee,bulkySurcharge:bulky,discount,total};
    const quoteCode=crypto.randomUUID();
    const expiresAt=new Date(Date.now()+15*60*1000);
    const pkgData={description,weightKg:weight,lengthCm:length,widthCm:width,heightCm:height,chargeableWeightKg:Number(chargeableWeight.toFixed(2))};
    await db.execute(`INSERT INTO delivery_quotes (quote_code,user_id,service_id,service_type,city,pickup_latitude,pickup_longitude,delivery_latitude,delivery_longitude,distance_km,chargeable_weight_kg,package_data,breakdown,quoted_amount,price_version,discount_code,expires_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,[quoteCode,req.auth.sub,service.id,service.service_type,service.city,pickupAddr.latitude,pickupAddr.longitude,deliveryAddr.latitude,deliveryAddr.longitude,distanceKm,chargeableWeight,JSON.stringify(pkgData),JSON.stringify(breakdown),total,service.price_version,appliedDiscount,expiresAt]);
    const usedSavedAddresses=pickupAddr.id!==null&&deliveryAddr.id!==null;
    return res.status(201).json({quoteId:quoteCode,service:{id:service.id,type:service.service_type,city:service.city,estimatedHours:Number(service.estimated_hours)},distanceKm,distanceBasis:usedSavedAddresses?'calculated_from_addresses':'calculated_from_coordinates',package:pkgData,breakdown,quotedAmount:total,currency:'VND',priceVersion:service.price_version,expiresAt,pickupAddress:{id:pickupAddr.id},deliveryAddress:{id:deliveryAddr.id},notice:usedSavedAddresses?'Khoảng cách tính từ địa chỉ được chọn':'Khoảng cách tính từ địa chỉ đã nhập'});
  }catch(e){next(e);}
});

router.get('/admin',requireAdmin,async(_req,res,next)=>{
  try{const [services]=await db.execute('SELECT * FROM service_pricing ORDER BY city,service_type,min_weight_kg');const [goods]=await db.execute('SELECT * FROM prohibited_goods ORDER BY name');const [discounts]=await db.execute('SELECT id,code,discount_type AS discountType,discount_value AS discountValue,max_discount AS maxDiscount,min_order_amount AS minOrderAmount,starts_at AS startsAt,expires_at AS expiresAt,is_active AS isActive FROM discount_codes ORDER BY created_at DESC');res.json({services,prohibitedGoods:goods,discounts});}catch(e){next(e);}
});
function validateService(b){return serviceTypes.has(b.serviceType)&&typeof b.city==='string'&&b.city.trim().length>0&&b.city.trim().length<=100&&['minWeightKg','maxWeightKg','baseFee','perKmFee','includedDistanceKm','includedWeightKg','feePerKg','serviceSurcharge','bulkySurcharge','maxDistanceKm','estimatedHours'].every(k=>finite(b[k])&&Number(b[k])>=0)&&Number(b.maxWeightKg)>=Number(b.minWeightKg)&&Number(b.maxDistanceKm)>0&&Number(b.estimatedHours)>0&&(b.maxDimensionCm==null||positive(b.maxDimensionCm))&&(b.volumeDivisor==null||positive(b.volumeDivisor))&&(b.isActive===undefined||typeof b.isActive==='boolean');}
function serviceValues(b){return[b.serviceType,b.city.trim(),b.minWeightKg,b.maxWeightKg,b.baseFee,b.perKmFee,b.includedDistanceKm,b.includedWeightKg,b.feePerKg,b.serviceSurcharge,b.bulkySurcharge,b.maxDimensionCm||null,b.volumeDivisor||null,b.maxDistanceKm,b.estimatedHours,b.isActive===false?0:1];}
const serviceColumns=['service_type','city','min_weight_kg','max_weight_kg','base_fee','per_km_fee','included_distance_km','included_weight_kg','fee_per_kg','service_surcharge','bulky_surcharge','max_dimension_cm','volume_divisor','max_distance_km','estimated_hours','is_active'];
router.post('/admin/services',requireAdmin,async(req,res,next)=>{if(!validateService(req.body))return res.status(400).json({message:'Cấu hình dịch vụ hoặc mức phí không hợp lệ.'});try{const [r]=await db.execute(`INSERT INTO service_pricing (${serviceColumns.join(',')}) VALUES (${serviceColumns.map(()=>'?').join(',')})`,serviceValues(req.body));res.status(201).json({id:r.insertId,message:'Đã tạo dịch vụ.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Cấu hình dịch vụ này đã tồn tại.'});next(e);}});
router.patch('/admin/services/:id',requireAdmin,async(req,res,next)=>{if(!validateService(req.body))return res.status(400).json({message:'Cấu hình dịch vụ hoặc mức phí không hợp lệ.'});try{const vals=serviceValues(req.body);const sets=serviceColumns.map(c=>`${c}=?`).join(',');const [r]=await db.execute(`UPDATE service_pricing SET ${sets},price_version=price_version+1 WHERE id=?`,[...vals,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy dịch vụ.'});res.json({message:'Đã cập nhật giá và phiên bản dịch vụ.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Cấu hình dịch vụ này đã tồn tại.'});next(e);}});
router.post('/admin/prohibited-goods',requireAdmin,async(req,res,next)=>{const name=typeof req.body.name==='string'?req.body.name.trim():'';const keyword=typeof req.body.keyword==='string'?req.body.keyword.trim().toLocaleLowerCase('vi'):'';if(!name||name.length>120||!keyword||keyword.length>100)return res.status(400).json({message:'Tên hoặc từ khóa hàng cấm không hợp lệ.'});try{const [r]=await db.execute('INSERT INTO prohibited_goods(name,keyword,is_active) VALUES(?,?,1)',[name,keyword]);res.status(201).json({id:r.insertId});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Từ khóa này đã có trong danh sách.'});next(e);}});
router.patch('/admin/prohibited-goods/:id',requireAdmin,async(req,res,next)=>{const active=req.body.isActive;if(typeof active!=='boolean')return res.status(400).json({message:'Trạng thái không hợp lệ.'});try{const [r]=await db.execute('UPDATE prohibited_goods SET is_active=? WHERE id=?',[active?1:0,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy quy tắc hàng cấm.'});res.json({message:'Đã cập nhật quy tắc.'});}catch(e){next(e);}});
router.post('/admin/discounts',requireAdmin,async(req,res,next)=>{const code=typeof req.body.code==='string'?req.body.code.trim().toUpperCase():'';const type=req.body.discountType;const value=Number(req.body.discountValue);const min=Number(req.body.minOrderAmount||0);const cap=req.body.maxDiscount==null?null:Number(req.body.maxDiscount);if(!code||code.length>40||!['fixed','percent'].includes(type)||!finite(value)||value<=0||(type==='percent'&&!validVoucherPercent(value))||!finite(min)||min<0||(cap!==null&&(!finite(cap)||cap<=0)))return res.status(400).json({message:'Cấu hình mã giảm giá không hợp lệ.'});try{const [r]=await db.execute("INSERT INTO discount_codes(code,discount_type,discount_value,max_discount,min_order_amount,starts_at,expires_at,is_active) VALUES(?,?,?,?,?,?,?,1)",[code,type,value,cap,min,req.body.startsAt||null,req.body.expiresAt||null]);res.status(201).json({id:r.insertId});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Mã giảm giá đã tồn tại.'});next(e);}});
function validVoucherPercent(value) {
  return Number.isFinite(value) && value >= 0.01 && value <= 100 &&
    Number(value.toFixed(2)) === value;
}

router.patch('/admin/discounts/:id', requireAdmin, async (req, res, next) => {
  const { isActive, discountValue } = req.body ?? {};
  if ((isActive === undefined && discountValue === undefined) ||
      (isActive !== undefined && typeof isActive !== 'boolean') ||
      (discountValue !== undefined && !validVoucherPercent(discountValue))) {
    return res.status(400).json({ message: 'Tỷ lệ giảm phải từ 0,01 đến 100%, tối đa hai chữ số thập phân.' });
  }
  const fields = [];
  const values = [];
  if (isActive !== undefined) {
    fields.push('is_active=?');
    values.push(isActive ? 1 : 0);
  }
  if (discountValue !== undefined) {
    fields.push('discount_value=?');
    values.push(discountValue);
  }
  const percentOnly = discountValue === undefined ? '' : " AND discount_type='percent'";
  try {
    const [result] = await db.execute(
      `UPDATE discount_codes SET ${fields.join(',')} WHERE id=?${percentOnly}`,
      [...values, req.params.id],
    );
    if (!result.affectedRows) return res.status(404).json({ message: 'Không tìm thấy voucher phù hợp.' });
    return res.json({ message: 'Đã cập nhật voucher.' });
  } catch (error) {
    return next(error);
  }
});

module.exports=router;
