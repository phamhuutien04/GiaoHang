const maxTiles = 256;
const maxPending = 24;
const weekSeconds = 7 * 24 * 60 * 60;
const maxTileBytes = 256 * 1024;
const cache = new Map();
const pending = new Map();
const pngSignature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

function cacheLifetime(headers) {
  const control = headers.get('cache-control') || '';
  if (/(?:^|,)\s*(?:no-store|no-cache|private)(?:\s*(?:=|,|$))/i.test(control)) return 0;
  const maxAge = control.match(/(?:^|,)\s*max-age=(\d+)/i);
  if (maxAge) return Math.max(0, Number(maxAge[1]) - (Number(headers.get('age')) || 0));
  const expires = Date.parse(headers.get('expires'));
  return Number.isFinite(expires) ? Math.max(0, Math.floor((expires - Date.now()) / 1000)) : weekSeconds;
}

const defaultTileBases = [
  'https://a.tile.openstreetmap.fr/osmfr',
  'https://tile.openstreetmap.de',
  'https://a.tile.openstreetmap.fr/hot',
  'https://tile.openstreetmap.org',
];

function tileBases() {
  const configured = (process.env.OSM_TILE_BASE_URL || '')
    .split(',')
    .map(value => value.trim().replace(/\/+$/, ''))
    .filter(Boolean);
  return [...new Set([...configured, ...defaultTileBases])];
}

async function fetchTileFromBase(base, key) {
  const headers = {
    Accept: 'image/png',
    'User-Agent': process.env.OSM_TILE_USER_AGENT || 'ShipMatch-GiaoHang/1.0',
  };
  const response = await fetch(`${base}/${key}.png`, {
    headers,
    signal: AbortSignal.timeout(4500),
    redirect: 'error',
  });
  if (!response.ok || !response.headers.get('content-type')?.toLowerCase().startsWith('image/png') ||
      Number(response.headers.get('content-length')) > maxTileBytes) {
    await response.body?.cancel();
    throw new Error(`Tile provider ${base} did not return a PNG (${response.status}).`);
  }

  const data = Buffer.from(await response.arrayBuffer());
  if (data.length > maxTileBytes || !data.subarray(0, 8).equals(pngSignature)) {
    throw new Error(`Invalid tile image from ${base}.`);
  }
  const lifetime = cacheLifetime(response.headers);
  return { data, lifetime };
}

async function downloadTile(key) {
  let lastError;
  for (const base of tileBases()) {
    try {
      const { data, lifetime } = await fetchTileFromBase(base, key);
      const tile = { data, expiresAt: Date.now() + lifetime * 1000 };
      if (lifetime > 0) {
        if (cache.size >= maxTiles) cache.delete(cache.keys().next().value);
        cache.set(key, tile);
      }
      return tile;
    } catch (error) {
      lastError = error;
    }
  }
  throw lastError || new Error('All tile providers failed.');
}

async function getMapTile(key, referer) {
  const cached = cache.get(key);
  if (cached) {
    cache.delete(key);
    if (cached.expiresAt > Date.now()) {
      cache.set(key, cached);
      return cached;
    }
  }

  const request = pending.get(key);
  if (request) return request;
  if (pending.size >= maxPending) throw new Error('Tile server is busy.');

  const download = downloadTile(key, referer).finally(() => pending.delete(key));
  pending.set(key, download);
  return download;
}

module.exports = { getMapTile };
