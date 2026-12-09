const express = require('express');
const crypto = require('crypto');
const db = require('./db');
const { packageFees } = require('./services/package-fees');
const { requireAuth } = require('./middleware/require-auth');
const { requireAdmin, authorize } = require('./middleware/authorize');
const router = express.Router();
const serviceTypes = new Set(['standard','express','overnight']);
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
const hasCoverage = service =>
  validCoordinate(service.center_latitude, service.center_longitude) &&
  positive(service.coverage_radius_km) && positive(service.max_distance_km);
const distanceFromCenter = (service, address) => haversineKm(
  Number(service.center_latitude), Number(service.center_longitude),
  Number(address.latitude), Number(address.longitude),
);
router.use(requireAuth);

router.post('/estimate', authorize('customer'), async (req, res, next) => {
  const { city, serviceType, weightKg, dimensions = [] } = req.body || {};
  if (typeof city !== 'string' || !city.trim() || city.length > 100 ||
      !serviceTypes.has(serviceType) || !positive(weightKg) || Number(weightKg) > 2000 ||
      !Array.isArray(dimensions) || ![0, 3].includes(dimensions.length) ||
      dimensions.some(side => !positive(side) || Number(side) > 2000)) {
    return res.status(400).json({ message: 'Khu vực, khối lượng hoặc kích thước không hợp lệ.' });
  }
  try {
    const [options] = await db.execute(
      'SELECT * FROM service_pricing WHERE is_active=1 AND LOWER(city)=LOWER(?) AND service_type=? AND ? BETWEEN min_weight_kg AND max_weight_kg ORDER BY id',
      [city.trim(), serviceType, Number(weightKg)],
    );
    if (!options.length) {
      return res.status(409).json({ message: `Chưa có bảng giá tại ${city.trim()} cho dịch vụ và khối lượng đã chọn.` });
    }
    const amounts = options.map(service => {
      const { baseFee, weightFee, serviceSurcharge, bulkySurcharge } =
        packageFees(service, Number(weightKg), dimensions.map(Number));
      return baseFee + weightFee + serviceSurcharge + bulkySurcharge;
    });
    return res.json({ minimum: Math.min(...amounts), maximum: Math.max(...amounts) });
  } catch (error) {
    return next(error);
  }
});

router.get('/', authorize('customer'), async (req,res,next)=>{
  const city=typeof req.query.city==='string'?req.query.city.trim():'';
  const weight=Number(req.query.weightKg||0);
  if(!city||city.length>100||!finite(weight)||weight<0)return res.status(400).json({message:'Tỉnh/thành hoặc khối lượng không hợp lệ.'});
  try{
    const [services]=await db.execute("SELECT id,service_type AS serviceType,city,min_weight_kg AS minWeightKg,max_weight_kg AS maxWeightKg,base_fee AS baseFee,per_km_fee AS perKmFee,included_distance_km AS includedDistanceKm,included_weight_kg AS includedWeightKg,fee_per_kg AS feePerKg,service_surcharge AS serviceSurcharge,bulky_surcharge AS bulkySurcharge,max_dimension_cm AS maxDimensionCm,volume_divisor AS volumeDivisor,coverage_radius_km AS coverageRadiusKm,max_distance_km AS maxDistanceKm,estimated_hours AS estimatedHours,price_version AS priceVersion FROM service_pricing WHERE is_active=1 AND LOWER(city)=LOWER(?) AND ? BETWEEN min_weight_kg AND max_weight_kg ORDER BY base_fee ASC",[city,weight]);
    res.json({services});
  }catch(e){next(e);}
});

router.post('/quotes',authorize('customer'),async(req,res,next)=>{
  const {serviceId,serviceType,pickupAddressId,deliveryAddressId,pickup,delivery,city:requestedCity,package:pkg,discountCode}=req.body||{};
  const description=typeof pkg?.description==='string'?pkg.description.trim():'';
  const weight=Number(pkg?.weightKg);
  const length=pkg?.lengthCm==null?null:Number(pkg.lengthCm);
  const width=pkg?.widthCm==null?null:Number(pkg.widthCm);
  const height=pkg?.heightCm==null?null:Number(pkg.heightCm);
  
  // Validate input
  if(serviceId == null ? !serviceTypes.has(serviceType) :
      !Number.isSafeInteger(Number(serviceId))||Number(serviceId)<1){
    return res.status(400).json({message:'Service ID không hợp lệ'});
  }
  if(!pickupAddressId&&!validCoordinate(pickup?.latitude,pickup?.longitude)){
    return res.status(400).json({message:'Cần chọn hoặc nhập địa chỉ lấy hàng hợp lệ'});
  }
  if(!deliveryAddressId&&!validCoordinate(delivery?.latitude,delivery?.longitude)){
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
    if(pickupAddressId){
      [[pickupAddr]]=await db.execute(
        'SELECT id, city, latitude, longitude FROM addresses WHERE id=? AND user_id=? LIMIT 1',
        [pickupAddressId, req.auth.sub]
      );
      if(!pickupAddr)return res.status(400).json({message:'Địa chỉ lấy hàng không tồn tại'});
      // A manual edit can still arrive with the previously selected saved ID
      // from older web builds. Prefer the displayed form data when that saved
      // record has no coordinates or belongs to a different city.
      if(validCoordinate(pickup?.latitude,pickup?.longitude)&&(
        !validCoordinate(pickupAddr.latitude,pickupAddr.longitude)||
        (requestedCity&&String(pickupAddr.city).trim().toLocaleLowerCase('vi')!==String(requestedCity).trim().toLocaleLowerCase('vi'))
      )){
        pickupAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(pickup.latitude),longitude:Number(pickup.longitude)};
      }
    }else{
      pickupAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(pickup.latitude),longitude:Number(pickup.longitude)};
    }

    let deliveryAddr;
    if(deliveryAddressId){
      [[deliveryAddr]]=await db.execute(
        'SELECT id, city, latitude, longitude FROM addresses WHERE id=? LIMIT 1',
        [deliveryAddressId]
      );
      if(!deliveryAddr)return res.status(400).json({message:'Địa chỉ giao hàng không tồn tại'});
      if(validCoordinate(delivery?.latitude,delivery?.longitude)&&(
        !validCoordinate(deliveryAddr.latitude,deliveryAddr.longitude)||
        (requestedCity&&String(deliveryAddr.city).trim().toLocaleLowerCase('vi')!==String(requestedCity).trim().toLocaleLowerCase('vi'))
      )){
        deliveryAddr={id:null,city:String(requestedCity||'').trim(),latitude:Number(delivery.latitude),longitude:Number(delivery.longitude)};
      }
    }else{
      deliveryAddr={id:null,city:String(requestedCity||pickupAddr.city||'').trim(),latitude:Number(delivery.latitude),longitude:Number(delivery.longitude)};
    }

    const city=String(pickupAddr.city||requestedCity||'').trim();
    if(!city)return res.status(400).json({message:'Tỉnh/thành của địa chỉ lấy hàng không hợp lệ'});
    
    if (!validCoordinate(pickupAddr.latitude, pickupAddr.longitude) ||
        !validCoordinate(deliveryAddr.latitude, deliveryAddr.longitude)) {
      return res.status(400).json({ message: 'Điểm lấy hoặc điểm giao chưa có tọa độ hợp lệ.' });
    }
    const distanceKm=Number(haversineKm(Number(pickupAddr.latitude),Number(pickupAddr.longitude),Number(deliveryAddr.latitude),Number(deliveryAddr.longitude)).toFixed(3));
    let service;
    if (serviceId != null) {
      [[service]] = await db.execute('SELECT * FROM service_pricing WHERE id=? LIMIT 1', [serviceId]);
      if (!service || !service.is_active) {
        return res.status(409).json({ message: 'Dịch vụ không tồn tại hoặc đã ngừng hoạt động.' });
      }
      if (service.city.toLocaleLowerCase('vi') !== city.toLocaleLowerCase('vi')) {
        return res.status(422).json({ message: 'Điểm lấy hàng nằm ngoài khu vực phục vụ của dịch vụ đã chọn.' });
      }
    } else {
      const [options] = await db.execute(
        'SELECT * FROM service_pricing WHERE is_active=1 AND LOWER(city)=LOWER(?) AND service_type=? AND ? BETWEEN min_weight_kg AND max_weight_kg ORDER BY base_fee, id',
        [city, serviceType, weight],
      );
      if (!options.length) {
        return res.status(409).json({ message: `Chưa có bảng giá đang hoạt động tại ${city} cho dịch vụ đã chọn và kiện hàng ${weight} kg.` });
      }
      const configured = options.filter(hasCoverage);
      service = configured.find(option =>
        distanceFromCenter(option, pickupAddr) <= Number(option.coverage_radius_km) &&
        distanceFromCenter(option, deliveryAddr) <= Number(option.coverage_radius_km) &&
        distanceKm <= Number(option.max_distance_km),
      ) ?? configured[0];
    }
    if (!service || !hasCoverage(service)) {
      return res.status(409).json({ message: 'Dịch vụ chưa được cấu hình vùng phục vụ hợp lệ.' });
    }
    const pickupFromCenter = distanceFromCenter(service, pickupAddr);
    const deliveryFromCenter = distanceFromCenter(service, deliveryAddr);
    const coverageRadius = Number(service.coverage_radius_km);
    const outsideCoverage = [
      ['Điểm lấy hàng', pickupFromCenter],
      ['Điểm giao hàng', deliveryFromCenter],
    ].filter(([, distance]) => distance > coverageRadius);
    if (outsideCoverage.length) {
      const points = outsideCoverage.map(([label, distance]) =>
        `${label} cách tâm vùng ${distance.toFixed(1)} km`).join(', ');
      return res.status(422).json({
        message: `${points}. Bán kính phục vụ tại ${service.city} là ${coverageRadius} km.`,
      });
    }
    if(weight<Number(service.min_weight_kg)||weight>Number(service.max_weight_kg))return res.status(422).json({message:`Khối lượng phải nằm trong khoảng ${service.min_weight_kg}–${service.max_weight_kg} kg.`});
    const [banned]=await db.execute('SELECT name,keyword FROM prohibited_goods WHERE is_active=1');
    const descriptionFolded=description.toLocaleLowerCase('vi');
    const matched=banned.find(item=>descriptionFolded.includes(String(item.keyword).toLocaleLowerCase('vi')));
    if(matched)return res.status(422).json({message:`Hàng hóa thuộc danh mục không nhận vận chuyển: ${matched.name}.`});
    if(distanceKm>Number(service.max_distance_km))return res.status(422).json({message:`Tuyến dài ${distanceKm} km, vượt giới hạn ${service.max_distance_km} km của dịch vụ.`});
    const {
      chargeableWeight, baseFee: base, weightFee, serviceSurcharge: serviceFee,
      bulkySurcharge: bulky,
    } = packageFees(service, weight, length === null ? [] : [length, width, height]);
    const distance=money(Math.max(0,distanceKm-Number(service.included_distance_km))*Number(service.per_km_fee));
    const beforeDiscount=base+distance+weightFee+serviceFee+bulky;
    let discount=0; let appliedDiscount=null;
    if(discountCode!==undefined&&discountCode!==null&&String(discountCode).trim()){
      const code=String(discountCode).trim().toUpperCase();
      const [[coupon]]=await db.execute("SELECT code,discount_type,discount_value,max_discount,min_order_amount FROM discount_codes WHERE code=? AND is_active=1 AND (starts_at IS NULL OR starts_at<=NOW()) AND (expires_at IS NULL OR expires_at>NOW()) LIMIT 1",[code]);
      if(!coupon)return res.status(422).json({message:'Mã giảm giá không hợp lệ hoặc đã hết hạn.'});
      if(beforeDiscount<Number(coupon.min_order_amount))return res.status(422).json({message:'Đơn hàng chưa đạt mức tối thiểu để sử dụng mã giảm giá.'});
      discount=coupon.discount_type==='percent'?money(beforeDiscount*Number(coupon.discount_value)/100):money(coupon.discount_value);
      if(coupon.max_discount!==null)discount=Math.min(discount,money(coupon.max_discount));
      discount=Math.min(beforeDiscount,discount);appliedDiscount=coupon.code;
    }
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
function validateService(b){return serviceTypes.has(b.serviceType)&&typeof b.city==='string'&&b.city.trim().length>0&&b.city.trim().length<=100&&['minWeightKg','maxWeightKg','baseFee','perKmFee','includedDistanceKm','includedWeightKg','feePerKg','serviceSurcharge','bulkySurcharge','coverageRadiusKm','maxDistanceKm','estimatedHours'].every(k=>finite(b[k])&&Number(b[k])>=0)&&Number(b.maxWeightKg)>=Number(b.minWeightKg)&&Number(b.maxDistanceKm)>0&&Number(b.estimatedHours)>0&&validCoordinate(b.centerLatitude,b.centerLongitude)&&positive(b.coverageRadiusKm)&&(b.maxDimensionCm==null||positive(b.maxDimensionCm))&&(b.volumeDivisor==null||positive(b.volumeDivisor))&&(b.isActive===undefined||typeof b.isActive==='boolean');}
function serviceValues(b){return[b.serviceType,b.city.trim(),b.minWeightKg,b.maxWeightKg,b.baseFee,b.perKmFee,b.includedDistanceKm,b.includedWeightKg,b.feePerKg,b.serviceSurcharge,b.bulkySurcharge,b.maxDimensionCm||null,b.volumeDivisor||null,b.centerLatitude,b.centerLongitude,b.coverageRadiusKm,b.maxDistanceKm,b.estimatedHours,b.isActive===false?0:1];}
const serviceColumns=['service_type','city','min_weight_kg','max_weight_kg','base_fee','per_km_fee','included_distance_km','included_weight_kg','fee_per_kg','service_surcharge','bulky_surcharge','max_dimension_cm','volume_divisor','center_latitude','center_longitude','coverage_radius_km','max_distance_km','estimated_hours','is_active'];
router.post('/admin/services',requireAdmin,async(req,res,next)=>{if(!validateService(req.body))return res.status(400).json({message:'Cấu hình dịch vụ hoặc mức phí không hợp lệ.'});try{const [r]=await db.execute(`INSERT INTO service_pricing (${serviceColumns.join(',')}) VALUES (${serviceColumns.map(()=>'?').join(',')})`,serviceValues(req.body));res.status(201).json({id:r.insertId,message:'Đã tạo dịch vụ.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Cấu hình dịch vụ này đã tồn tại.'});next(e);}});
router.patch('/admin/services/:id',requireAdmin,async(req,res,next)=>{if(!validateService(req.body))return res.status(400).json({message:'Cấu hình dịch vụ hoặc mức phí không hợp lệ.'});try{const vals=serviceValues(req.body);const sets=serviceColumns.map(c=>`${c}=?`).join(',');const [r]=await db.execute(`UPDATE service_pricing SET ${sets},price_version=price_version+1 WHERE id=?`,[...vals,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy dịch vụ.'});res.json({message:'Đã cập nhật giá và phiên bản dịch vụ.'});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Cấu hình dịch vụ này đã tồn tại.'});next(e);}});
router.post('/admin/prohibited-goods',requireAdmin,async(req,res,next)=>{const name=typeof req.body.name==='string'?req.body.name.trim():'';const keyword=typeof req.body.keyword==='string'?req.body.keyword.trim().toLocaleLowerCase('vi'):'';if(!name||name.length>120||!keyword||keyword.length>100)return res.status(400).json({message:'Tên hoặc từ khóa hàng cấm không hợp lệ.'});try{const [r]=await db.execute('INSERT INTO prohibited_goods(name,keyword,is_active) VALUES(?,?,1)',[name,keyword]);res.status(201).json({id:r.insertId});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Từ khóa này đã có trong danh sách.'});next(e);}});
router.patch('/admin/prohibited-goods/:id',requireAdmin,async(req,res,next)=>{const active=req.body.isActive;if(typeof active!=='boolean')return res.status(400).json({message:'Trạng thái không hợp lệ.'});try{const [r]=await db.execute('UPDATE prohibited_goods SET is_active=? WHERE id=?',[active?1:0,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy quy tắc hàng cấm.'});res.json({message:'Đã cập nhật quy tắc.'});}catch(e){next(e);}});
router.post('/admin/discounts',requireAdmin,async(req,res,next)=>{const code=typeof req.body.code==='string'?req.body.code.trim().toUpperCase():'';const type=req.body.discountType;const value=Number(req.body.discountValue);const min=Number(req.body.minOrderAmount||0);const cap=req.body.maxDiscount==null?null:Number(req.body.maxDiscount);if(!code||code.length>40||!['fixed','percent'].includes(type)||!finite(value)||value<=0||(type==='percent'&&value>100)||!finite(min)||min<0||(cap!==null&&(!finite(cap)||cap<=0)))return res.status(400).json({message:'Cấu hình mã giảm giá không hợp lệ.'});try{const [r]=await db.execute("INSERT INTO discount_codes(code,discount_type,discount_value,max_discount,min_order_amount,starts_at,expires_at,is_active) VALUES(?,?,?,?,?,?,?,1)",[code,type,value,cap,min,req.body.startsAt||null,req.body.expiresAt||null]);res.status(201).json({id:r.insertId});}catch(e){if(e.code==='ER_DUP_ENTRY')return res.status(409).json({message:'Mã giảm giá đã tồn tại.'});next(e);}});
router.patch('/admin/discounts/:id',requireAdmin,async(req,res,next)=>{if(typeof req.body.isActive!=='boolean')return res.status(400).json({message:'Trạng thái không hợp lệ.'});try{const [r]=await db.execute('UPDATE discount_codes SET is_active=? WHERE id=?',[req.body.isActive?1:0,req.params.id]);if(!r.affectedRows)return res.status(404).json({message:'Không tìm thấy mã giảm giá.'});res.json({message:'Đã cập nhật mã giảm giá.'});}catch(e){next(e);}});
module.exports=router;
