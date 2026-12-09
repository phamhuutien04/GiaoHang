const geocodeCache = new Map();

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
  return [...new Set(candidates.filter(q => q.length >= 2))];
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
    signal: AbortSignal.timeout(5000),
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
  for (const query of buildQueries(address)) {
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
