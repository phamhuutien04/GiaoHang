const API_BASE = (import.meta.env.VITE_API_BASE_URL || 'http://localhost:3000/api').replace(/\/$/, '');
const TOKEN_KEY = 'shipmatch_admin_token';

export function getToken() { return sessionStorage.getItem(TOKEN_KEY); }
export function setToken(token) { sessionStorage.setItem(TOKEN_KEY, token); }
export function clearToken() { sessionStorage.removeItem(TOKEN_KEY); }

export async function api(path, { method = 'GET', body, token = getToken() } = {}) {
  const response = await fetch(`${API_BASE}${path}`, {
    method,
    headers: { ...(body ? { 'Content-Type': 'application/json' } : {}), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    if (response.status === 401) clearToken();
    const error = new Error(data.message || `Yêu cầu thất bại (${response.status})`);
    error.code = data.code;
    throw error;
  }
  return data;
}

export function login(email, password) {
  return api('/auth/login', { method: 'POST', body: { email, password }, token: null });
}
export function verifyLogin(challenge, otpCode) {
  return api('/auth/login/2fa', { method: 'POST', body: { challenge, otpCode }, token: null });
}
