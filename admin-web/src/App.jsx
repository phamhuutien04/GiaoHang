import { useCallback, useEffect, useState } from 'react';
import { api, clearToken, getToken, login, setToken, verifyLogin } from './api';
import { Dashboard, RecordDetail, ReportRecords, reportNav } from './Reports';
import AuthenticatorSettings from './AuthenticatorSettings';

const money = value => new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND', maximumFractionDigits: 0 }).format(Number(value || 0));
const date = value => value ? new Date(value).toLocaleDateString('vi-VN') : '—';
const nav = [
  { id: 'overview', label: 'Tổng quan', icon: 'bi-grid-1x2-fill' },
  { id: 'support', label: 'Tin nhắn CSKH', icon: 'bi-headset' },
  ...reportNav.filter(item => ['orders', 'reviews'].includes(item.id)),
  { id: 'users', label: 'Tài khoản', icon: 'bi-people-fill' },
  { id: 'drivers', label: 'Hồ sơ tài xế', icon: 'bi-person-vcard-fill' },
  { id: 'vehicles', label: 'Phương tiện', icon: 'bi-truck-front-fill' },
  { id: 'withdrawals', label: 'Yêu cầu rút tiền', icon: 'bi-bank' },
  { id: 'businesses', label: 'Doanh nghiệp', icon: 'bi-buildings-fill' },
  { id: 'services', label: 'Dịch vụ & giá', icon: 'bi-cash-coin' },
  ...reportNav.filter(item => !['orders', 'reviews'].includes(item.id)),
  { id: 'security', label: 'Cài đặt bảo mật', icon: 'bi-shield-lock' },
  { id: 'rules', label: 'Hàng cấm & ưu đãi', icon: 'bi-shield-check' },
];
const labels = { customer: 'Khách hàng', business: 'Doanh nghiệp', employee: 'Nhân viên', driver: 'Tài xế', admin: 'Quản trị viên', active: 'Hoạt động', disabled: 'Đã khóa', pending: 'Chờ duyệt', approved: 'Đã duyệt', rejected: 'Từ chối', standard: 'Tiêu chuẩn', express: 'Hỏa tốc', overnight: 'Qua đêm' };
const display = value => labels[value] || value || '—';
const readArray = (payload, key) => payload?.[key] || [];

function App() {
  const [theme, setTheme] = useState(() =>
    localStorage.getItem('shipmatch-admin-theme') ??
    (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'));
  useEffect(() => {
    document.documentElement.dataset.bsTheme = theme;
    localStorage.setItem('shipmatch-admin-theme', theme);
  }, [theme]);
  const themeButton = <button type="button" className="icon-btn"
    aria-label={theme === 'dark' ? 'Chuyển sang giao diện sáng' : 'Chuyển sang giao diện tối'}
    title={theme === 'dark' ? 'Giao diện sáng' : 'Giao diện tối'}
    onClick={() => setTheme(current => current === 'dark' ? 'light' : 'dark')}>
    <i className={theme === 'dark' ? 'bi bi-sun' : 'bi bi-moon-stars'} />
  </button>;
  const [token, setAuthToken] = useState(getToken());
  const [user, setUser] = useState(null);
  const [page, setPage] = useState('overview');
  const [data, setData] = useState({});
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');
  const [search, setSearch] = useState('');
  const [modal, setModal] = useState(null);
  const [detail, setDetail] = useState(null);
  const [refreshKey, setRefreshKey] = useState(0);
  const [checkingSession, setCheckingSession] = useState(Boolean(token));
  const closeDetail = useCallback(() => setDetail(null), []);
  const reports = page === 'users' || reportNav.some(item => item.id === page);

  useEffect(() => {
    const savedToken = getToken();
    if (!savedToken) return;
    let active = true;
    api('/auth/me', { token: savedToken }).then(response => {
      if (!active) return;
      if (response.user?.role !== 'admin') throw new Error('Không có quyền quản trị viên.');
      setUser(response.user);
    }).catch(() => {
      if (active) { clearToken(); setAuthToken(null); }
    }).finally(() => {
      if (active) setCheckingSession(false);
    });
    return () => { active = false; };
  }, []);

  function go(nextPage) {
    setSearch('');
    setError('');
    setPage(nextPage);
  }

  const loadPage = useCallback(async (currentPage = page) => {
    const endpoints = {
      drivers: [['applications', '/admin/driver-applications']],
      vehicles: [['vehicles', '/admin/vehicles']],
      withdrawals: [['withdrawals', '/admin/withdrawals']],
      businesses: [['businesses', '/admin/businesses']],
      services: [['catalog', '/services/admin'], ['pricingSettings', '/admin/settings/pricing']], rules: [['catalog', '/services/admin']],
    }[currentPage] || [];
    if (!endpoints.length) return;
    setLoading(true); setError('');
    try {
      const pairs = await Promise.all(endpoints.map(async ([key, path]) => [key, await api(path)]));
      setData(previous => ({ ...previous, ...Object.fromEntries(pairs) }));
    } catch (e) { setError(e.message); }
    finally { setLoading(false); }
  }, [page]);

  useEffect(() => { if (token && user) loadPage(page); }, [token, user, page, loadPage]);
  useEffect(() => { if (!notice) return undefined; const timer = setTimeout(() => setNotice(''), 4000); return () => clearTimeout(timer); }, [notice]);

  function completeLogin(response) {
    if (response.user?.role !== 'admin') throw new Error('Tài khoản này không có quyền quản trị viên.');
    setToken(response.token);
    setAuthToken(response.token);
    setUser(response.user);
  }

  async function onLogin(email, password) {
    const response = await login(email, password);
    if (response.requiresOtp && typeof response.challenge === 'string') return response.challenge;
    completeLogin(response);
    return null;
  }

  async function onVerify(challenge, otpCode) {
    completeLogin(await verifyLogin(challenge, otpCode));
  }

  function refresh() {
    setRefreshKey(key => key + 1);
    return loadPage();
  }

  function logout() { clearToken(); setAuthToken(null); setUser(null); setData({}); setPage('overview'); }

  async function mutate(path, method, body, success) {
    try { await api(path, { method, body }); setNotice(success); setModal(null); await refresh(); }
    catch (e) { setError(e.message); }
  }

  if (checkingSession) return <p className="report-empty" role="status">Đang kiểm tra phiên đăng nhập…</p>;
  if (!token || !user) return <Login onLogin={onLogin} onVerify={onVerify} themeButton={themeButton} />;

  const activePage = nav.find(item => item.id === page) || nav[0];
  return <div className="admin-shell">
    <aside className="sidebar">
      <a className="brand" href="#home" onClick={event => { event.preventDefault(); go('overview'); }}><span className="brand-icon"><i className="bi bi-box-seam-fill" /></span><span>ShipMatch<span className="brand-ai">AI</span><small>ADMIN CONSOLE</small></span></a>
      <div className="nav-caption">KHÔNG GIAN QUẢN TRỊ</div>
      <nav className="side-nav">{nav.map(item => <button key={item.id} className={`nav-link ${page === item.id ? 'active' : ''}`} onClick={() => go(item.id)} title={item.label} aria-current={page === item.id ? 'page' : undefined}><i className={`bi ${item.icon}`} /><span>{item.label}</span>{item.id === 'drivers' && pendingCount(readArray(data.applications, 'applications')) > 0 && <b>{pendingCount(readArray(data.applications, 'applications'))}</b>}{item.id === 'withdrawals' && pendingCount(readArray(data.withdrawals, 'withdrawals')) > 0 && <b>{pendingCount(readArray(data.withdrawals, 'withdrawals'))}</b>}</button>)}</nav>
    </aside>
    <main className="main-area">
      <header className="topbar"><div className="breadcrumb-line"><span>ShipMatch AI</span><i className="bi bi-chevron-right" /><strong>{activePage.label}</strong></div><div className="top-actions">{themeButton}<div className="profile-menu"><div className="avatar">{(user.fullName || 'AD').split(' ').slice(-1)[0].slice(0, 2).toUpperCase()}</div><span><strong>{user.fullName}</strong><small>Quản trị viên</small></span><button className="icon-btn" title="Đăng xuất" onClick={logout}><i className="bi bi-box-arrow-right" /></button></div></div></header>
      <section className="page-content"><div className="page-heading"><div><h1>{activePage.label}</h1><p>{pageDescription(page)}</p></div>{['services', 'rules'].includes(page) && <button className="btn btn-primary action-button" onClick={() => setModal({ type: page === 'services' ? 'service' : 'rule' })}><i className="bi bi-plus-lg" /> {page === 'services' ? 'Tạo cấu hình giá' : 'Thêm quy tắc'}</button>}</div>
        {notice && <div className="alert alert-success alert-dismissible fade show"><i className="bi bi-check-circle-fill me-2" />{notice}<button className="btn-close" onClick={() => setNotice('')} /></div>}
        {error && <div className="alert alert-danger alert-dismissible fade show"><i className="bi bi-exclamation-triangle-fill me-2" />{error}<button className="btn-close" onClick={() => setError('')} /></div>}
        {loading && <div className="loading-bar"><span /></div>}
        {page === 'security' && <AuthenticatorSettings />}
        {page === 'overview' && <Dashboard go={go} refreshKey={refreshKey} openOrder={row => setDetail({ kind: 'orders', row })} />}
        {reports && <ReportRecords key={page} kind={page} refreshKey={refreshKey}
          open={row => setDetail({ kind: page, row })}
          editUser={page === 'users' ? row => setModal({ type: 'user-status', row }) : undefined} />}
        {page === 'drivers' && <Drivers inspect={row => setDetail({ kind: page, row })} data={data} search={search} setSearch={setSearch} review={(row, status) => setModal({ type: 'driver-review', row, status })} />}
        {page === 'vehicles' && <Vehicles inspect={row => setDetail({ kind: page, row })} data={data} search={search} setSearch={setSearch} review={(row, status) => setModal({ type: 'vehicle-review', row, status })} />}
        {page === 'withdrawals' && <Withdrawals data={data} search={search} setSearch={setSearch} review={(row, status) => setModal({ type: 'withdrawal-review', row, status })} />}
        {page === 'support' && <SupportInbox />}
        {page === 'businesses' && <Businesses inspect={row => setDetail({ kind: page, row })} data={data} search={search} setSearch={setSearch} update={(row, status) => mutate(`/admin/businesses/${row.id}/status`, 'PATCH', { status }, 'Đã cập nhật trạng thái doanh nghiệp.')} />}
        {page === 'services' && <Services data={data} open={setModal} savePricing={payload => mutate('/admin/settings/pricing', 'PATCH', payload, 'Đã lưu cài đặt chiết khấu & áp dụng khối lượng cho các dịch vụ.')} />}
        {page === 'rules' && <Rules data={data} open={setModal} toggle={(kind, row, isActive) => mutate(`/services/admin/${kind}/${row.id}`, 'PATCH', { isActive }, 'Đã cập nhật trạng thái.')} />}
      </section>
    </main>
    {detail && <RecordDetail {...detail} close={closeDetail} />}
    {modal && <Modal modal={modal} close={() => setModal(null)} submit={async form => {
      if (modal.type === 'user-status') await mutate(`/admin/users/${modal.row.id}/status`, 'PATCH', form, 'Đã cập nhật trạng thái tài khoản.');
      if (modal.type === 'driver-review') await mutate(`/admin/driver-applications/${modal.row.id}/review`, 'PATCH', form, form.status === 'approved' ? 'Đã duyệt hồ sơ tài xế.' : 'Đã từ chối hồ sơ tài xế.');
      if (modal.type === 'vehicle-review') await mutate(`/admin/vehicles/${modal.row.id}/review`, 'PATCH', form, 'Đã cập nhật kết quả duyệt phương tiện.');
      if (modal.type === 'withdrawal-review') await mutate(`/admin/withdrawals/${modal.row.id}/review`, 'PATCH', form, form.status === 'approved' ? 'Đã duyệt yêu cầu rút tiền.' : 'Đã từ chối và hoàn tiền về ví tài xế.');
      if (modal.type === 'service') await mutate(modal.row ? `/services/admin/services/${modal.row.id}` : '/services/admin/services', modal.row ? 'PATCH' : 'POST', form, 'Đã lưu cấu hình dịch vụ và giá.');
      if (modal.type === 'rule') await mutate(form.kind === 'good' ? '/services/admin/prohibited-goods' : '/services/admin/discounts', 'POST', form.body, 'Đã thêm quy tắc mới.');
    }} />}
  </div>;
}

function Login({ onLogin, onVerify, themeButton }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [show, setShow] = useState(false);
  const [challenge, setChallenge] = useState(null);
  const [otpCode, setOtpCode] = useState('');
  const [expired, setExpired] = useState(false);

  function backToLogin() {
    setChallenge(null);
    setOtpCode('');
    setExpired(false);
    setError('');
  }

  async function submit(event) {
    event.preventDefault();
    if (busy || expired) return;
    setBusy(true);
    setError('');
    try {
      if (challenge) {
        await onVerify(challenge, otpCode);
      } else {
        const nextChallenge = await onLogin(email, password);
        if (nextChallenge) {
          setPassword('');
          setChallenge(nextChallenge);
        }
      }
    } catch (error) {
      if (error.code === 'MFA_EXPIRED') setExpired(true);
      setError(error.message);
    } finally {
      setBusy(false);
    }
  }
  return <div className="login-page"><div className="login-art"><div className="login-orbit orbit-one" /><div className="login-orbit orbit-two" /><div className="login-brand"><span className="brand-icon"><i className="bi bi-box-seam-fill" /></span> ShipMatch<span className="brand-ai">AI</span></div><div className="art-copy"><div className="eyebrow">SHIPMATCH OPERATIONS</div><h1>Điều phối thông minh.<br /><span>Vận hành liền mạch.</span></h1><p>Nền tảng quản trị tập trung cho hệ thống giao hàng ShipMatch AI.</p><div className="art-stat"><span><i className="bi bi-shield-lock-fill" /></span><div><strong>Bảo mật theo vai trò</strong><small>Quyền quản trị được xác minh từ backend</small></div></div></div><div className="art-footer">© 2026 ShipMatch AI <span>•</span> ADMINISTRATION</div></div><div className="login-panel"><div className="login-theme">{themeButton}</div>{challenge ? <form key="authenticator" className="login-form" onSubmit={submit}>
      <div className="login-icon"><i className="bi bi-shield-lock" /></div>
      <h2>Xác thực hai bước</h2>
      <p>Mật khẩu đã được xác nhận. Mở Authenticator để lấy mã 6 số.</p>
      {error && <div className="alert alert-danger py-2" role="alert">{error}</div>}
      <label className="form-label" htmlFor="admin-otp">Mã Authenticator</label>
      <input id="admin-otp" className="form-control" inputMode="numeric" autoComplete="one-time-code"
        autoFocus maxLength={6} pattern="[0-9]{6}" required value={otpCode} disabled={busy || expired}
        onChange={event => setOtpCode(event.target.value.replace(/\D/g, ''))} />
      <button className="btn btn-primary login-submit" disabled={busy || expired}>
        {busy ? 'Đang kiểm tra…' : 'Xác minh và đăng nhập'}
      </button>
      <button type="button" className="btn btn-link mt-2" disabled={busy} onClick={backToLogin}>Quay lại đăng nhập</button>
    </form> : <form key="password" className="login-form" onSubmit={submit}>
      <div className="login-icon"><i className="bi bi-person-lock" /></div>
      <h2>Đăng nhập quản trị</h2>
      <p>Nhập email và mật khẩu tài khoản quản trị viên.</p>
      {error && <div className="alert alert-danger py-2" role="alert">{error}</div>}
      <label className="form-label" htmlFor="admin-email">Email</label>
      <div className="input-wrap"><i className="bi bi-envelope" /><input id="admin-email" type="email"
        autoComplete="username" value={email} disabled={busy} onChange={event => setEmail(event.target.value)} required /></div>
      <label className="form-label mt-3" htmlFor="admin-password">Mật khẩu</label>
      <div className="input-wrap"><i className="bi bi-lock" /><input id="admin-password"
        type={show ? 'text' : 'password'} autoComplete="current-password" value={password}
        disabled={busy} onChange={event => setPassword(event.target.value)} required />
        <button type="button" className="reveal" onClick={() => setShow(!show)}
          aria-label="Hiện hoặc ẩn mật khẩu"><i className={`bi ${show ? 'bi-eye-slash' : 'bi-eye'}`} /></button>
      </div>
      <button className="btn btn-primary login-submit" disabled={busy}>{busy ? 'Đang kiểm tra…' : 'Đăng nhập'}</button>
    </form>}<div className="login-help">Quên thông tin đăng nhập? Liên hệ quản trị hệ thống.</div></div></div>;
}

function Drivers({ inspect, data, search, setSearch, review }) { const rows = filter(readArray(data.applications, 'applications'), search, ['fullName', 'email', 'licenseNumber', 'vehiclePlate', 'status']); return <><Toolbar search={search} setSearch={setSearch} count={rows.length} noun="hồ sơ" /><div className="data-card"><Table rows={rows} columns={[['TÀI XẾ', r => <div className="identity"><div className="table-avatar teal">{(r.fullName || 'T').split(' ').slice(-1)[0][0]}</div><div><strong>{r.fullName}</strong><small>{r.email}</small></div></div>], ['GIẤY PHÉP', r => r.licenseNumber || '—'], ['PHƯƠNG TIỆN', r => <><strong>{r.vehiclePlate || '—'}</strong><small className="d-block text-muted">{display(r.vehicleType)} · {r.vehicleBrand || ''} {r.vehicleModel || ''}</small></>], ['NGÀY GỬI', r => date(r.createdAt)], ['TRẠNG THÁI', r => <Status value={r.status} />], ['THAO TÁC', r => r.status === 'pending' ? <div className="row-actions"><button className="btn btn-sm btn-success-soft" onClick={() => review(r, 'approved')}>Duyệt</button><button className="btn btn-sm btn-danger-soft" onClick={() => review(r, 'rejected')}>Từ chối</button></div> : <span className="text-muted">Đã xử lý</span>], ['CHI TIẾT', r => <button className="link-button" onClick={() => inspect(r)}>Chi tiết</button>]]} empty="Chưa có hồ sơ tài xế." /></div></>; }
function Vehicles({ inspect, data, search, setSearch, review }) { const rows = filter(readArray(data.vehicles, 'vehicles'), search, ['driverName', 'plateNumber', 'vehicleType', 'brand', 'model', 'reviewStatus']); return <><Toolbar search={search} setSearch={setSearch} count={rows.length} noun="phương tiện" /><div className="data-card"><Table rows={rows} columns={[['TÀI XẾ', r => <strong>{r.driverName}</strong>], ['BIỂN SỐ', r => <span className="plate-chip">{r.plateNumber}</span>], ['PHƯƠNG TIỆN', r => `${display(r.vehicleType)} · ${[r.brand, r.model].filter(Boolean).join(' ') || '—'}`], ['TẢI TRỌNG', r => r.maxWeightKg ? `${r.maxWeightKg} kg` : '—'], ['TRẠNG THÁI', r => <Status value={r.reviewStatus} />], ['THAO TÁC', r => r.reviewStatus === 'pending' ? <div className="row-actions"><button className="btn btn-sm btn-success-soft" onClick={() => review(r, 'approved')}>Duyệt</button><button className="btn btn-sm btn-danger-soft" onClick={() => review(r, 'rejected')}>Từ chối</button></div> : <span className="text-muted">Đã xử lý</span>], ['CHI TIẾT', r => <button className="link-button" onClick={() => inspect(r)}>Chi tiết</button>]]} empty="Chưa có phương tiện." /></div></>; }
function Withdrawals({ data, search, setSearch, review }) { const rows = filter(readArray(data.withdrawals, 'withdrawals'), search, ['driverName', 'driverEmail', 'bankName', 'accountNumber', 'accountHolder', 'status']); return <><Toolbar search={search} setSearch={setSearch} count={rows.length} noun="yêu cầu" /><div className="data-card"><Table rows={rows} columns={[['TÀI XẾ', r => <div className="identity"><div className="table-avatar teal">{(r.driverName || 'T').split(' ').slice(-1)[0][0]}</div><div><strong>{r.driverName}</strong><small>{r.driverEmail}</small></div></div>], ['NGÂN HÀNG', r => <><strong>{r.bankName}</strong><small className="d-block text-muted">{r.accountNumber} · {r.accountHolder}</small></>], ['SỐ TIỀN', r => <strong>{money(r.amount)}</strong>], ['NGÀY GỬI', r => date(r.createdAt)], ['TRẠNG THÁI', r => <Status value={r.status} />], ['GHI CHÚ', r => r.adminNote || '—'], ['THAO TÁC', r => r.status === 'pending' ? <div className="row-actions"><button className="btn btn-sm btn-success-soft" onClick={() => review(r, 'approved')}>Duyệt</button><button className="btn btn-sm btn-danger-soft" onClick={() => review(r, 'rejected')}>Từ chối</button></div> : <span className="text-muted">Đã xử lý</span>]]} empty="Chưa có yêu cầu rút tiền nào." /></div></>; }
function Businesses({ inspect, data, search, setSearch, update }) { const rows = filter(readArray(data.businesses, 'businesses'), search, ['businessName', 'taxCode', 'ownerName', 'ownerEmail', 'status']); return <><Toolbar search={search} setSearch={setSearch} count={rows.length} noun="doanh nghiệp" /><div className="data-card"><Table rows={rows} columns={[['DOANH NGHIỆP', r => <div><strong>{r.businessName}</strong><small className="d-block">MST: {r.taxCode || '—'}</small></div>], ['ĐẠI DIỆN', r => <div><strong>{r.ownerName}</strong><small className="d-block">{r.ownerEmail}</small></div>], ['ĐIỆN THOẠI', r => r.phone || '—'], ['NGÀY TẠO', r => date(r.createdAt)], ['TRẠNG THÁI', r => <select aria-label="Trạng thái doanh nghiệp" className="form-select form-select-sm status-select" value={r.status} onChange={e => update(r, e.target.value)}>{['pending', 'active', 'disabled'].map(x => <option value={x} key={x}>{display(x)}</option>)}</select>], ['CHI TIẾT', r => <button className="link-button" onClick={() => inspect(r)}>Chi tiết</button>]]} empty="Chưa có doanh nghiệp." /></div></>; }
function Services({ data, open, savePricing }) {
  const rows = readArray(data.catalog, 'services');
  const s = data.pricingSettings?.settings || { commissionPercent: 20, rideCommissionPercent: 20, shopCommissionPercent: 15, includedWeightKg: 2, feePerKg: 5000, volumeDivisor: 6000 };
  const rideCommissionPercent = s.rideCommissionPercent ?? 20;
  const shopCommissionPercent = s.shopCommissionPercent ?? 15;
  const [form, setForm] = useState({ commissionPercent: s.commissionPercent, rideCommissionPercent, shopCommissionPercent, includedWeightKg: s.includedWeightKg, feePerKg: s.feePerKg, volumeDivisor: s.volumeDivisor, applyToAllServices: true });
  const [saving, setSaving] = useState(false);
  useEffect(() => {
    setForm(prev => ({ ...prev, commissionPercent: s.commissionPercent, rideCommissionPercent, shopCommissionPercent, includedWeightKg: s.includedWeightKg, feePerKg: s.feePerKg, volumeDivisor: s.volumeDivisor }));
  }, [s.commissionPercent, rideCommissionPercent, shopCommissionPercent, s.includedWeightKg, s.feePerKg, s.volumeDivisor]);
  async function handleSave(e) {
    e.preventDefault();
    setSaving(true);
    try {
      await savePricing({
        commissionPercent: Number(form.commissionPercent),
        rideCommissionPercent: Number(form.rideCommissionPercent),
        shopCommissionPercent: Number(form.shopCommissionPercent),
        includedWeightKg: Number(form.includedWeightKg),
        feePerKg: Number(form.feePerKg),
        volumeDivisor: Number(form.volumeDivisor),
        applyToAllServices: Boolean(form.applyToAllServices),
      });
    } finally { setSaving(false); }
  }
  return <>
    <div className="data-card mb-3">
      <div className="card-heading">
        <div>
          <h3>Cài đặt chiết khấu & tính khối lượng hàng hóa</h3>
          <p>Áp dụng chung tỉ lệ chiết khấu tài xế và công thức tính cước khối lượng cho toàn bộ dịch vụ.</p>
        </div>
      </div>
      <form onSubmit={handleSave} className="p-3 pt-0">
        <div className="form-grid-two">
          <Field label="Chiết khấu giao hàng (%)" type="number" min="0" max="80" step="0.01" value={form.commissionPercent} onChange={v => setForm(p => ({ ...p, commissionPercent: v }))} required />
          <Field label="Chiết khấu chở khách (%)" type="number" min="0" max="80" step="0.01" value={form.rideCommissionPercent} onChange={v => setForm(p => ({ ...p, rideCommissionPercent: v }))} required />
          <Field label="Phí sàn cửa hàng mỗi món (%)" type="number" min="0" max="80" step="0.01" value={form.shopCommissionPercent} onChange={v => setForm(p => ({ ...p, shopCommissionPercent: v }))} required />
          <Field label="Khối lượng miễn phí mặc định (kg)" type="number" min="0" step="any" value={form.includedWeightKg} onChange={v => setForm(p => ({ ...p, includedWeightKg: v }))} required />
          <Field label="Phí vượt mỗi kg (₫)" type="number" min="0" step="any" value={form.feePerKg} onChange={v => setForm(p => ({ ...p, feePerKg: v }))} required />
          <Field label="Hệ số quy đổi thể tích (D×R×C / hệ số)" type="number" min="0" step="any" value={form.volumeDivisor} onChange={v => setForm(p => ({ ...p, volumeDivisor: v }))} required />
        </div>
        <div className="d-flex flex-wrap align-items-center justify-content-between gap-2 mt-2">
          <label className="switch-line m-0">
            <input type="checkbox" checked={Boolean(form.applyToAllServices)} onChange={e => setForm(p => ({ ...p, applyToAllServices: e.target.checked }))} />
            <span>Đồng bộ cách tính khối lượng vào tất cả bảng giá dịch vụ</span>
          </label>
          <button type="submit" className="btn btn-primary" disabled={saving}>{saving ? 'Đang lưu...' : 'Lưu & Áp dụng'}</button>
        </div>
      </form>
    </div>
    <div className="info-strip"><i className="bi bi-info-circle-fill" /><span>Giá cước do quản trị viên cấu hình theo khu vực, dịch vụ và khối lượng. Hệ thống không tự thêm mức phí khi chưa được khai báo.</span></div>
    <div className="service-grid">{rows.map(r => <article className="service-card" key={r.id}><div className="service-card-top"><span className={`service-symbol ${r.service_type === 'express' ? 'amber' : r.service_type === 'overnight' ? 'violet' : 'blue'}`}><i className={`bi ${r.service_type === 'express' ? 'bi-lightning-charge-fill' : r.service_type === 'overnight' ? 'bi-moon-stars-fill' : 'bi-box-seam-fill'}`} /></span><Status value={r.is_active ? 'active' : 'disabled'} /></div><div className="service-name">{display(r.service_type)} <span>· {r.city}</span></div><div className="service-price">{money(r.base_fee)}<small>giá cơ bản</small></div><div className="service-details"><span><i className="bi bi-geo-alt" /> Trong {r.max_distance_km} km</span><span><i className="bi bi-speedometer2" /> {r.estimated_hours} giờ dự kiến</span><span><i className="bi bi-box" /> Miễn phí {r.included_weight_kg} kg · +{money(r.fee_per_kg)}/kg</span></div><button className="btn btn-outline-primary w-100" onClick={() => open({ type: 'service', row: r })}><i className="bi bi-pencil me-2" />Chỉnh sửa cấu hình</button></article>)}</div>
    {rows.length === 0 && <Empty title="Chưa có cấu hình giá" detail="Tạo cấu hình đầu tiên để khách hàng có thể xem giá dịch vụ." action={<button className="btn btn-primary" onClick={() => open({ type: 'service' })}><i className="bi bi-plus-lg me-2" />Tạo cấu hình giá</button>} />}
  </>;
}
function Rules({ data, open, toggle }) { const goods = readArray(data.catalog, 'prohibitedGoods'); const discounts = readArray(data.catalog, 'discounts'); return <><div className="info-strip"><i className="bi bi-shield-lock-fill" /><span>Các quy tắc đang hoạt động được backend dùng khi khách hàng yêu cầu báo giá.</span></div><div className="rules-grid"><div className="data-card"><div className="card-heading"><div><h3>Hàng hóa không nhận</h3><p>Từ khóa được kiểm tra trong mô tả kiện hàng.</p></div><button className="btn btn-outline-primary btn-sm" onClick={() => open({ type: 'rule' })}><i className="bi bi-plus-lg me-1" />Thêm</button></div><div className="simple-list">{goods.map(g => <div className="simple-row" key={g.id}><span className="rule-icon red"><i className="bi bi-shield-x" /></span><div className="simple-copy"><strong>{g.name}</strong><small>Từ khóa: {g.keyword}</small></div><Status value={g.is_active ? 'active' : 'disabled'} /><button className="toggle-btn" aria-label="Bật tắt quy tắc" onClick={() => toggle('prohibited-goods', g, !Boolean(g.is_active))}><i className={`bi ${g.is_active ? 'bi-toggle-on on' : 'bi-toggle-off'}`} /></button></div>)}{!goods.length && <Empty title="Chưa có danh mục hàng cấm" detail="Thêm từ khóa thật theo quy định vận chuyển của bạn." />}</div></div><div className="data-card"><div className="card-heading"><div><h3>Mã giảm giá</h3><p>Ưu đãi khả dụng theo cấu hình của hệ thống.</p></div><button className="btn btn-outline-primary btn-sm" onClick={() => open({ type: 'rule' })}><i className="bi bi-plus-lg me-1" />Thêm</button></div><div className="simple-list">{discounts.map(c => <div className="simple-row" key={c.id}><span className="rule-icon green"><i className="bi bi-ticket-perforated" /></span><div className="simple-copy"><strong className="coupon-code">{c.code}</strong><small>{c.discountType === 'percent' ? `${c.discountValue}%` : money(c.discountValue)} · tối thiểu {money(c.minOrderAmount)}</small></div><Status value={c.isActive ? 'active' : 'disabled'} /><button className="toggle-btn" aria-label="Bật tắt mã giảm giá" onClick={() => toggle('discounts', c, !Boolean(c.isActive))}><i className={`bi ${c.isActive ? 'bi-toggle-on on' : 'bi-toggle-off'}`} /></button></div>)}{!discounts.length && <Empty title="Chưa có mã ưu đãi" detail="Thêm ưu đãi do hệ thống phê duyệt." />}</div></div></div></>; }
function Toolbar({ search, setSearch, count, noun }) { return <div className="toolbar"><div className="search-box"><i className="bi bi-search" /><input placeholder="Tìm kiếm..." value={search} onChange={e => setSearch(e.target.value)} /></div><span className="result-count">{count} {noun}</span></div>; }
function Table({ rows, columns, empty }) { return <><div className="table-responsive"><table className="table admin-table align-middle mb-0"><thead><tr>{columns.map(([name]) => <th key={name}>{name}</th>)}</tr></thead><tbody>{rows.map((row, index) => <tr key={row.id ?? index}>{columns.map(([name, render]) => <td key={name}>{render(row)}</td>)}</tr>)}</tbody></table></div>{!rows.length && <Empty title={empty} detail="Dữ liệu sẽ hiển thị tại đây khi có bản ghi." />}</>; }
function Status({ value }) { const kind = ['active', 'approved'].includes(String(value)) ? 'good' : ['pending'].includes(String(value)) ? 'waiting' : ['disabled', 'rejected'].includes(String(value)) ? 'bad' : 'neutral'; return <span className={`status-pill ${kind}`}><i />{display(value)}</span>; }
function Empty({ title, detail, action }) { return <div className="empty-state"><span><i className="bi bi-inbox" /></span><strong>{title}</strong><p>{detail}</p>{action}</div>; }
function Modal({ modal, close, submit }) {
  const [reason, setReason] = useState(''); const [form, setForm] = useState(() => modal.type === 'service' ? serviceDefaults(modal.row) : { kind: 'good' }); const [busy, setBusy] = useState(false);
  const patch = (key, value) => setForm(prev => ({ ...prev, [key]: value }));
  const title = modal.type === 'user-status' ? `Cập nhật tài khoản · ${modal.row.fullName}` : modal.type.endsWith('review') ? `${modal.status === 'approved' ? 'Duyệt' : 'Từ chối'} ${modal.type.startsWith('driver') ? 'hồ sơ tài xế' : modal.type.startsWith('withdrawal') ? 'yêu cầu rút tiền' : 'phương tiện'}` : modal.type === 'service' ? `${modal.row ? 'Chỉnh sửa' : 'Tạo'} cấu hình giá dịch vụ` : 'Thêm quy tắc hệ thống';
  async function save(e) { e.preventDefault(); setBusy(true); try {
    if (modal.type === 'user-status') await submit({ status: modal.row.status === 'active' ? 'disabled' : 'active', reason });
    else if (modal.type.endsWith('review')) await submit({ status: modal.status, reviewNote: reason || undefined });
    else if (modal.type === 'service') await submit(servicePayload(form));
    else if (form.kind === 'good') await submit({ kind: 'good', body: { name: form.name, keyword: form.keyword } });
    else await submit({ kind: 'discount', body: { code: form.code, discountType: form.discountType, discountValue: Number(form.discountValue), maxDiscount: form.maxDiscount ? Number(form.maxDiscount) : null, minOrderAmount: Number(form.minOrderAmount || 0), startsAt: form.startsAt || null, expiresAt: form.expiresAt || null } });
  } finally { setBusy(false); } }
  return <div className="modal-backdrop-custom" onMouseDown={e => { if (e.target === e.currentTarget) close(); }}><div className="modal-card"><div className="modal-head"><div><div className="eyebrow">SHIPMATCH ADMIN</div><h2>{title}</h2></div><button className="icon-btn" onClick={close}><i className="bi bi-x-lg" /></button></div><form onSubmit={save}><div className="modal-body">{modal.type === 'user-status' && <><p className="modal-note">Tài khoản hiện ở trạng thái <Status value={modal.row.status} />. Vui lòng nhập lý do để ghi lịch sử thay đổi.</p><Field label="Lý do cập nhật" value={reason} onChange={setReason} textarea required /></>}{modal.type.endsWith('review') && <><p className="modal-note">{modal.status === 'approved' ? 'Xác nhận hồ sơ đáp ứng điều kiện hoạt động?' : 'Nhập lý do từ chối để người đăng ký biết thông tin.'}</p>{modal.status === 'rejected' && <Field label="Lý do từ chối" value={reason} onChange={setReason} textarea required />}{modal.status === 'approved' && <Field label="Ghi chú (không bắt buộc)" value={reason} onChange={setReason} textarea />}</>}{modal.type === 'service' && <ServiceForm form={form} patch={patch} />}{modal.type === 'rule' && <RuleForm form={form} patch={patch} />}</div><div className="modal-footer"><button type="button" className="btn btn-light" onClick={close}>Hủy</button><button type="submit" className="btn btn-primary" disabled={busy}>{busy ? 'Đang lưu...' : 'Xác nhận'}</button></div></form></div></div>;
}
function Field({ label, value, onChange, type = 'text', required, textarea, min, max, step }) { return <label className="form-label admin-field">{label}{textarea ? <textarea className="form-control" rows="3" value={value || ''} onChange={e => onChange(e.target.value)} required={required} maxLength="500" /> : <input className="form-control" type={type} value={value ?? ''} onChange={e => onChange(type === 'number' ? e.target.value : e.target.value)} required={required} min={min} max={max} step={step} />}</label>; }
function ServiceForm({ form, patch }) {
  const fields = [['city', 'Tên bảng giá'], ['minWeightKg', 'Khối lượng tối thiểu (kg)'], ['maxWeightKg', 'Khối lượng tối đa (kg)'], ['baseFee', 'Giá cơ bản (₫)'], ['perKmFee', 'Phí mỗi km vượt mức (₫)'], ['includedDistanceKm', 'Km đã gồm trong giá'], ['includedWeightKg', 'Kg đã gồm trong giá'], ['feePerKg', 'Phí mỗi kg vượt mức (₫)'], ['serviceSurcharge', 'Phụ phí dịch vụ (₫)'], ['bulkySurcharge', 'Phụ phí cồng kềnh (₫)'], ['maxDimensionCm', 'Kích thước tối đa (cm, tùy chọn)'], ['volumeDivisor', 'Hệ số quy đổi thể tích (tùy chọn)'], ['maxDistanceKm', 'Khoảng cách tối đa (km)'], ['estimatedHours', 'Thời gian dự kiến (giờ)']];
  return <><div className="form-row"><label className="form-label admin-field">Loại dịch vụ<select className="form-select" value={form.serviceType} onChange={e => patch('serviceType', e.target.value)}>{['standard', 'express', 'overnight'].map(x => <option key={x} value={x}>{display(x)}</option>)}</select></label>{fields.slice(0, 1).map(([key, label]) => <Field key={key} label={label} value={form[key]} onChange={v => patch(key, v)} required />)}</div><div className="form-grid-two">{fields.slice(1).map(([key, label]) => <Field key={key} label={label} value={form[key]} type="number" min="0" step="any" onChange={v => patch(key, v)} required={!['maxDimensionCm', 'volumeDivisor'].includes(key)} />)}</div><div className="coverage-hint"><i className="bi bi-geo-alt-fill" /> Bảng giá Toàn quốc được ưu tiên cho mọi địa chỉ theo loại dịch vụ và khối lượng.</div><label className="switch-line"><input type="checkbox" checked={Boolean(form.isActive)} onChange={e => patch('isActive', e.target.checked)} /><span>Kích hoạt dịch vụ ngay sau khi lưu</span></label></>;
}
function RuleForm({ form, patch }) { return <><label className="form-label admin-field">Loại quy tắc<select className="form-select" value={form.kind} onChange={e => patch('kind', e.target.value)}><option value="good">Hàng hóa không nhận</option><option value="discount">Mã giảm giá</option></select></label>{form.kind === 'good' ? <><Field label="Tên loại hàng" value={form.name} onChange={v => patch('name', v)} required /><Field label="Từ khóa cần dò trong mô tả" value={form.keyword} onChange={v => patch('keyword', v)} required /></> : <><Field label="Mã ưu đãi" value={form.code} onChange={v => patch('code', v.toUpperCase())} required /><div className="form-row"><label className="form-label admin-field">Kiểu giảm<select className="form-select" value={form.discountType || 'percent'} onChange={e => patch('discountType', e.target.value)}><option value="percent">Phần trăm (%)</option><option value="fixed">Số tiền cố định (₫)</option></select></label><Field label="Mức giảm" value={form.discountValue} type="number" min="0.01" step="any" onChange={v => patch('discountValue', v)} required /></div><div className="form-row"><Field label="Giảm tối đa (₫, tùy chọn)" value={form.maxDiscount} type="number" min="0" onChange={v => patch('maxDiscount', v)} /><Field label="Đơn tối thiểu (₫)" value={form.minOrderAmount} type="number" min="0" onChange={v => patch('minOrderAmount', v)} /></div><div className="form-row"><Field label="Bắt đầu (tùy chọn)" value={form.startsAt} type="datetime-local" onChange={v => patch('startsAt', v)} /><Field label="Hết hạn (tùy chọn)" value={form.expiresAt} type="datetime-local" onChange={v => patch('expiresAt', v)} /></div></>}</>; }

function serviceDefaults(row) { return { serviceType: row?.service_type || 'standard', city: row?.city || 'Toàn quốc', minWeightKg: row?.min_weight_kg ?? 0, maxWeightKg: row?.max_weight_kg ?? 30, baseFee: row?.base_fee ?? 0, perKmFee: row?.per_km_fee ?? 0, includedDistanceKm: row?.included_distance_km ?? 0, includedWeightKg: row?.included_weight_kg ?? 0, feePerKg: row?.fee_per_kg ?? 0, serviceSurcharge: row?.service_surcharge ?? 0, bulkySurcharge: row?.bulky_surcharge ?? 0, maxDimensionCm: row?.max_dimension_cm ?? '', volumeDivisor: row?.volume_divisor ?? '', centerLatitude: row?.center_latitude ?? '', centerLongitude: row?.center_longitude ?? '', coverageRadiusKm: row?.coverage_radius_km ?? 0, maxDistanceKm: row?.max_distance_km ?? 1, estimatedHours: row?.estimated_hours ?? 1, isActive: Boolean(row?.is_active) }; }
function servicePayload(f) { return { serviceType: f.serviceType, city: f.city.trim(), ...Object.fromEntries(['minWeightKg', 'maxWeightKg', 'baseFee', 'perKmFee', 'includedDistanceKm', 'includedWeightKg', 'feePerKg', 'serviceSurcharge', 'bulkySurcharge', 'maxDistanceKm', 'estimatedHours'].map(k => [k, Number(f[k])])), maxDimensionCm: f.maxDimensionCm === '' ? null : Number(f.maxDimensionCm), volumeDivisor: f.volumeDivisor === '' ? null : Number(f.volumeDivisor), isActive: Boolean(f.isActive) }; }
function filter(rows, query, fields) { const q = query.trim().toLocaleLowerCase('vi'); return q ? rows.filter(row => fields.some(field => String(row[field] ?? '').toLocaleLowerCase('vi').includes(q))) : rows; }
function pendingCount(rows) { return (rows || []).filter(row => row.status === 'pending').length; }
function pageDescription(page) { return ({ support: 'Nhận và phản hồi tin nhắn CSKH từ Khách hàng, Người bán và Shipper.', security: 'Quản lý xác thực hai bước cho tài khoản quản trị.', overview: 'Theo dõi đơn hàng, người dùng và dòng tiền giao hàng.', orders: 'Tra cứu đơn hàng, người gửi, người nhận và lịch sử giao hàng.', payments: 'Theo dõi thanh toán cho các đơn hàng.', wallets: 'Tra cứu số dư và trạng thái ví của từng tài khoản.', transactions: 'Xem lịch sử tăng giảm số dư ví.', vnpay: 'Tra cứu kết quả giao dịch qua cổng VNPay.', reviews: 'Xem điểm và nhận xét sau khi giao hàng.', users: 'Tra cứu tài khoản và xử lý trạng thái truy cập.', drivers: 'Xem xét hồ sơ đăng ký hoạt động giao hàng.', vehicles: 'Xác minh phương tiện trước khi nhận đơn.', withdrawals: 'Kiểm tra và duyệt yêu cầu rút tiền về ngân hàng của tài xế.', businesses: 'Theo dõi thông tin và quyền hoạt động doanh nghiệp.', services: 'Thiết lập công khai dịch vụ và công thức tính cước.', rules: 'Quản lý hàng hóa hạn chế và chương trình ưu đãi.' })[page]; }

function SupportInbox() {
  const [threads, setThreads] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [selectedUser, setSelectedUser] = useState(null);
  const [messages, setMessages] = useState([]);
  const [reply, setReply] = useState('');
  const [sending, setSending] = useState(false);

  const loadThreads = useCallback(async () => {
    try {
      const res = await api('/support/admin/threads');
      setThreads(res.threads || []);
    } catch (_) {}
  }, []);

  const loadMessages = useCallback(async (uid) => {
    if (!uid) return;
    try {
      const res = await api(`/support/admin/threads/${uid}/messages`);
      setSelectedUser(res.user || null);
      setMessages(res.messages || []);
      loadThreads();
    } catch (_) {}
  }, [loadThreads]);

  useEffect(() => {
    loadThreads();
    const t = setInterval(() => {
      loadThreads();
      if (selectedId) loadMessages(selectedId);
    }, 5000);
    return () => clearInterval(t);
  }, [loadThreads, loadMessages, selectedId]);

  async function handleSend(e) {
    e.preventDefault();
    if (!selectedId || !reply.trim() || sending) return;
    setSending(true);
    try {
      await api(`/support/admin/threads/${selectedId}/messages`, {
        method: 'POST',
        body: { message: reply.trim() },
      });
      setReply('');
      await loadMessages(selectedId);
    } finally {
      setSending(false);
    }
  }

  return (
    <div className="row g-3">
      <div className="col-lg-4">
        <div className="data-card p-2" style={{ maxHeight: 560, overflowY: 'auto' }}>
          {threads.length === 0 && <Empty title="Chưa có tin nhắn CSKH" detail="Tin nhắn từ Khách hàng, Người bán và Shipper sẽ hiển thị tại đây." />}
          {threads.map(t => (
            <button
              key={t.userId}
              type="button"
              onClick={() => { setSelectedId(t.userId); loadMessages(t.userId); }}
              className={`w-100 text-start btn mb-1 p-2 border ${selectedId === t.userId ? 'btn-primary' : 'btn-light'}`}
            >
              <div className="d-flex justify-content-between align-items-center">
                <strong className="text-truncate">{t.fullName || t.email}</strong>
                {t.unreadCount > 0 && <span className="badge bg-danger">{t.unreadCount}</span>}
              </div>
              <div className="small opacity-75 text-truncate">{display(t.role)} · {t.lastMessage}</div>
            </button>
          ))}
        </div>
      </div>
      <div className="col-lg-8">
        <div className="data-card d-flex flex-column" style={{ height: 560 }}>
          {!selectedId ? (
            <div className="m-auto text-muted">Chọn một hội thoại bên trái để xem và phản hồi.</div>
          ) : (
            <>
              <div className="p-3 border-bottom">
                <strong>{selectedUser?.fullName || selectedUser?.email}</strong>
                <div className="small text-muted">{display(selectedUser?.role)} · {selectedUser?.email}{selectedUser?.phone ? ` · ${selectedUser.phone}` : ''}</div>
              </div>
              <div className="flex-grow-1 p-3" style={{ overflowY: 'auto' }}>
                {messages.map(m => {
                  const isAdmin = m.senderRole === 'admin';
                  return (
                    <div key={m.id} className={`d-flex mb-2 ${isAdmin ? 'justify-content-end' : 'justify-content-start'}`}>
                      <div className={`p-2 px-3 rounded-3 ${isAdmin ? 'bg-primary text-white' : 'bg-body-secondary'}`} style={{ maxWidth: '75%' }}>
                        <div>{m.message}</div>
                        <div className="small opacity-75 mt-1" style={{ fontSize: 11 }}>{new Date(m.createdAt).toLocaleString('vi-VN')}</div>
                      </div>
                    </div>
                  );
                })}
              </div>
              <form onSubmit={handleSend} className="p-2 border-top d-flex gap-2">
                <input className="form-control" placeholder="Nhập nội dung phản hồi cho người dùng..." value={reply} onChange={e => setReply(e.target.value)} />
                <button className="btn btn-primary px-4" disabled={sending}>{sending ? '...' : 'Gửi'}</button>
              </form>
            </>
          )}
        </div>
      </div>
    </div>
  );
}

export default App;
