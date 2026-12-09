const geocodeCache = new Map();

const VN_PROVINCE_CENTROIDS = [
  ['tân thủy', 10.014998, 106.597772], ['ba tri', 10.0439, 106.5906],
  ['hồ chí minh', 10.7769, 106.7009], ['hcm', 10.7769, 106.7009], ['sài gòn', 10.7769, 106.7009],
  ['hà nội', 21.0285, 105.8542], ['đà nẵng', 16.0544, 108.2022], ['cần thơ', 10.0452, 105.7469],
  ['hải phòng', 20.8449, 106.6881], ['bình dương', 11.1730, 106.6520], ['đồng nai', 10.9453, 106.8243],
  ['vĩnh long', 10.2537, 105.9722], ['bến tre', 10.2433, 106.3756], ['trà vinh', 9.9347, 106.3453],
  ['tiền giang', 10.4493, 106.3421], ['long an', 10.5359, 106.4051], ['đồng tháp', 10.4938, 105.6882],
  ['an giang', 10.5216, 105.1259], ['kiên giang', 10.0125, 105.0809], ['hậu giang', 9.7579, 105.6413],
  ['sóc trăng', 9.6025, 105.9739], ['bạc liêu', 9.2940, 105.7216], ['cà mau', 9.1768, 105.1524],
  ['tây ninh', 11.3352, 106.1099], ['bình phước', 11.7512, 106.7235], ['bà rịa', 10.4114, 107.1362],
  ['vũng tàu', 10.4114, 107.1362], ['khánh hòa', 12.2388, 109.1967], ['lâm đồng', 11.9404, 108.4583],
  ['đắk lắk', 12.6667, 108.0500], ['gia lai', 13.9833, 108.0000], ['bình định', 13.7820, 109.2197],
  ['phú yên', 13.0882, 109.0929], ['quảng nam', 15.5394, 108.0191], ['quảng ngãi', 15.1214, 108.8044],
  ['thừa thiên huế', 16.4637, 107.5909], ['huế', 16.4637, 107.5909], ['nghệ an', 18.6796, 105.6813],
  ['thanh hóa', 19.8067, 105.7852], ['quảng ninh', 20.9599, 107.0425], ['bắc ninh', 21.1861, 106.0763],
  ['bắc giang', 21.2731, 106.1946], ['hưng yên', 20.6464, 106.0511], ['hải dương', 20.9373, 106.3146],
  ['nam định', 20.4388, 106.1621], ['thái bình', 20.4463, 106.3366], ['ninh bình', 20.2506, 105.9745],
  ['thái nguyên', 21.5942, 105.8482], ['phú thọ', 21.3227, 105.4020], ['vĩnh phúc', 21.3089, 105.6049],
  ['lào cai', 22.4856, 103.9707],
];

function fallbackVietnamCentroid(address) {
  const lower = String(address || '').toLocaleLowerCase('vi');
  for (const [keyword, latitude, longitude] of VN_PROVINCE_CENTROIDS) {
    if (lower.includes(keyword)) {
      return { latitude, longitude };
    }
  }
  return null;
}

async function queryNominatim(query) {
  const url = new URL('https://nominatim.openstreetmap.org/search');
  url.searchParams.set('q', query);
  url.searchParams.set('format', 'json');
  url.searchParams.set('countrycodes', 'vn');
  url.searchParams.set('limit', '1');
  const response = await fetch(url, {
    headers: {
      Accept: 'application/json',
      'User-Agent': 'ShipMatch-GiaoHang/1.0',
    },
    signal: AbortSignal.timeout(2500),
  });
  if (!response.ok) return null;
  const rows = await response.json();
  const first = Array.isArray(rows) ? rows[0] : null;
  if (!first) return null;
  const latitude = Number(first.lat);
  const longitude = Number(first.lon);
  if (Number.isFinite(latitude) && Math.abs(latitude) <= 90 &&
      Number.isFinite(longitude) && Math.abs(longitude) <= 180) {
    return { latitude, longitude };
  }
  return null;
}

function stripAdminPrefix(part) {
  return String(part || '')
    .replace(/^\s*(?:xã|phường|thị trấn|thị xã|huyện|quận|thành phố|tỉnh|tp\.?)\s+/iu, '')
    .trim();
}

function buildQueries(address) {
  const clean = String(address || '').trim();
  if (!clean) return [];
  const parts = clean.split(',').map(p => p.trim()).filter(Boolean);
  const candidates = [];
  if (parts.length >= 2) {
    const areaParts = parts.slice(-2);
    const cleanArea = areaParts.map(stripAdminPrefix).filter(Boolean).join(', ');
    if (cleanArea) candidates.push(cleanArea);
    candidates.push(areaParts.join(', '));
  }
  candidates.push(clean);
  if (parts.length >= 1) {
    const last = stripAdminPrefix(parts[parts.length - 1]);
    if (last) candidates.push(last);
  }
  const unique = [...new Set(candidates.filter(q => q.length >= 2))];
  return unique.slice(0, 2);
}

async function queryPhoton(query) {
  const url = new URL(process.env.GEOCODER_URL || 'https://photon.komoot.io/api/');
  url.searchParams.set('q', query);
  url.searchParams.set('limit', '5');
  const response = await fetch(url, {
    headers: {
      Accept: 'application/json',
      'User-Agent': 'ShipMatch-GiaoHang/1.0',
    },
    signal: AbortSignal.timeout(2500),
  });
  if (!response.ok) return null;
  const data = await response.json();
  for (const feature of data.features ?? []) {
    const props = feature.properties ?? {};
    const [longitude, latitude] = feature.geometry?.coordinates ?? [];
    if (String(props.countrycode || '').toUpperCase() !== 'VN') continue;
    if (Number.isFinite(latitude) && Math.abs(latitude) <= 90 &&
        Number.isFinite(longitude) && Math.abs(longitude) <= 180) {
      return { latitude, longitude };
    }
  }
  return null;
}

async function geocodeAddress(address) {
  const key = String(address || '').trim().toLowerCase();
  if (!key) return null;
  if (geocodeCache.has(key)) return geocodeCache.get(key);
  const queries = buildQueries(address);
  for (const query of queries) {
    try {
      const point = await queryPhoton(query);
      if (point) {
        if (geocodeCache.size >= 500) geocodeCache.delete(geocodeCache.keys().next().value);
        geocodeCache.set(key, point);
        return point;
      }
    } catch (_) {
      // Try next fallback query.
    }
  }
  if (queries.length > 0) {
    try {
      const point = await queryNominatim(queries[0]);
      if (point) {
        if (geocodeCache.size >= 500) geocodeCache.delete(geocodeCache.keys().next().value);
        geocodeCache.set(key, point);
        return point;
      }
    } catch (_) {
      // Try local centroid fallback.
    }
  }
  const centroid = fallbackVietnamCentroid(address);
  if (centroid) {
    if (geocodeCache.size >= 500) geocodeCache.delete(geocodeCache.keys().next().value);
    geocodeCache.set(key, centroid);
    return centroid;
  }
  return null;
}

async function searchPlaces(query, limit = 8) {
  const clean = String(query || '').trim();
  if (clean.length < 2) return [];
  const url = new URL(process.env.GEOCODER_URL || 'https://photon.komoot.io/api/');
  url.searchParams.set('q', clean);
  url.searchParams.set('limit', String(Math.min(Math.max(limit * 2, 10), 20)));
  const response = await fetch(url, {
    headers: {
      Accept: 'application/json',
      'User-Agent': 'ShipMatch-GiaoHang/1.0',
    },
    signal: AbortSignal.timeout(6000),
  });
  if (!response.ok) return [];
  const data = await response.json();
  const seen = new Set();
  const results = [];
  for (const feature of data.features ?? []) {
    const props = feature.properties ?? {};
    const [longitude, latitude] = feature.geometry?.coordinates ?? [];
    if (String(props.countrycode || '').toUpperCase() !== 'VN') continue;
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) continue;
    const streetPart = [props.housenumber, props.street].filter(Boolean).join(' ').trim();
    const parts = [
      props.name,
      streetPart && streetPart !== props.name ? streetPart : null,
      props.district || props.locality,
      props.city || props.county,
      props.state,
    ].filter(Boolean);
    const dedupParts = [];
    for (const part of parts) {
      const text = String(part).trim();
      if (!text) continue;
      if (!dedupParts.some(p => p.toLowerCase() === text.toLowerCase())) {
        dedupParts.push(text);
      }
    }
    const fullAddress = dedupParts.join(', ');
    if (!fullAddress) continue;
    const dedupKey = `${fullAddress.toLowerCase()}|${latitude.toFixed(4)}|${longitude.toFixed(4)}`;
    if (seen.has(dedupKey)) continue;
    seen.add(dedupKey);
    results.push({
      label: dedupParts[0] || fullAddress,
      subtitle: dedupParts.slice(1).join(', '),
      fullAddress,
      latitude,
      longitude,
    });
    if (results.length >= limit) break;
  }
  return results;
}

module.exports = { geocodeAddress, searchPlaces };
