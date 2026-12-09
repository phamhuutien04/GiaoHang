const express = require('express');

const router = express.Router();
const { requireAuth } = require('./middleware/require-auth');
const apiBase = 'https://provinces.open-api.vn/api/v2';
const cacheTtlMs = 12 * 60 * 60 * 1000;
let provincesCache;
const wardsCache = new Map();

async function fetchJson(url) {
  const response = await fetch(url, {
    headers: { Accept: 'application/json' },
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) throw new Error(`Address provider returned ${response.status}`);
  return response.json();
}

router.get('/provinces', async (_req, res) => {
  try {
    if (!provincesCache || provincesCache.expiresAt < Date.now()) {
      const data = await fetchJson(`${apiBase}/p/`);
      provincesCache = { data, expiresAt: Date.now() + cacheTtlMs };
    }
    return res.json(provincesCache.data);
  } catch (error) {
    console.error('Could not load provinces:', error.message);
    return res.status(503).json({ message: 'Chưa tải được danh sách tỉnh/thành. Vui lòng thử lại.' });
  }
});

router.get('/provinces/:provinceCode/wards', async (req, res) => {
  const provinceCode = req.params.provinceCode;
  if (!/^\d{1,5}$/.test(provinceCode) || Number(provinceCode) < 1) {
    return res.status(400).json({ message: 'Mã tỉnh/thành không hợp lệ.' });
  }

  try {
    const cached = wardsCache.get(provinceCode);
    if (cached && cached.expiresAt >= Date.now()) return res.json(cached.data);

    const url = new URL(`${apiBase}/w/`);
    url.searchParams.set('province', provinceCode);
    const data = await fetchJson(url);
    wardsCache.set(provinceCode, { data, expiresAt: Date.now() + cacheTtlMs });
    return res.json(data);
  } catch (error) {
    console.error('Could not load wards:', error.message);
    return res.status(503).json({ message: 'Chưa tải được danh sách phường/xã. Vui lòng thử lại.' });
  }
});

const fold = value => String(value ?? '').normalize('NFD')
  .replace(/\p{M}/gu, '').toLowerCase().replace(/đ/g, 'd')
  .replace(/[^a-z0-9]+/g, ' ').trim();

router.post('/geocode', requireAuth, async (req, res) => {
  const address = typeof req.body?.address === 'string' ? req.body.address.trim() : '';
  const addressParts = address.split(',').map(part => part.trim()).filter(Boolean);
  const streetLine = addressParts[0] ?? '';
  const district = fold(addressParts.at(-2));
  const houseAndStreet = streetLine.match(/^(\d+[\p{L}]?(?:[/-]\d+[\p{L}]?)*)\s+(.+)$/u);
  if (!houseAndStreet || addressParts.length < 3 || address.length > 320) {
    return res.status(400).json({ message: 'Hãy nhập đủ số nhà, tên đường và khu vực.' });
  }
  try {
    const url = new URL(process.env.GEOCODER_URL || 'https://photon.komoot.io/api/');
    url.searchParams.set('q', address);
    url.searchParams.set('limit', '5');
    const data = await fetchJson(url);
    const [, houseNumber, street] = houseAndStreet;
    const points = new Map();
    for (const feature of data.features ?? []) {
      const properties = feature.properties ?? {};
      const [longitude, latitude] = feature.geometry?.coordinates ?? [];
      const areas = [properties.district, properties.city, properties.county,
        properties.locality, properties.state].map(fold);
      if (String(properties.countrycode).toUpperCase() !== 'VN' ||
          !areas.some(area => ` ${area} `.includes(` ${district} `)) ||
          fold(properties.housenumber) !== fold(houseNumber) ||
          fold(properties.street).replace(/^duong /, '') !== fold(street).replace(/^duong /, '') ||
          !Number.isFinite(latitude) || Math.abs(latitude) > 90 ||
          !Number.isFinite(longitude) || Math.abs(longitude) > 180) continue;
      points.set(`${latitude.toFixed(5)},${longitude.toFixed(5)}`, { latitude, longitude });
    }
    if (points.size !== 1) {
      return res.status(422).json({ message: 'Chưa xác định được đúng địa chỉ. Kiểm tra số nhà, tên đường hoặc dán tọa độ từ bản đồ.' });
    }
    return res.json(points.values().next().value);
  } catch {
    return res.status(503).json({ message: 'Dịch vụ tìm địa chỉ đang gián đoạn. Hãy thử lại hoặc dán tọa độ từ bản đồ.' });
  }
});

module.exports = router;
