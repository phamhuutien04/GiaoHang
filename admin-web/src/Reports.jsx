import { useEffect, useState } from 'react';
import { api } from './api';

const number = new Intl.NumberFormat('vi-VN');
const money = new Intl.NumberFormat('vi-VN', { style: 'currency', currency: 'VND' });
const date = new Intl.DateTimeFormat('vi-VN', { dateStyle: 'short', timeStyle: 'short', timeZone: 'Asia/Ho_Chi_Minh' });
const colors = ['#2764e7', '#12947d', '#7a53d0', '#ca7909', '#d04c68', '#3c829a'];
const labels = {
  pending: 'Chờ xử lý', matching: 'Đang tìm tài xế', pending_assignment: 'Chờ phân công',
  searching_driver: 'Đang tìm tài xế', driver_proposed: 'Đã đề xuất tài xế',
  driver_accepted: 'Tài xế đã nhận', assigned: 'Đã phân công', pickup_in_progress: 'Đang đến lấy',
  picked_up: 'Đã lấy hàng', in_transit: 'Đang giao', delivery_in_progress: 'Đang giao',
  delivered: 'Đã giao', cancelled: 'Đã hủy', failed: 'Thất bại', delivery_failed: 'Giao thất bại',
  returned: 'Đã hoàn hàng', completed: 'Hoàn tất', refunded: 'Đã hoàn tiền', success: 'Thành công',
  active: 'Hoạt động', disabled: 'Đã khóa', locked: 'Đã khóa', suspended: 'Tạm ngưng',
  customer: 'Khách hàng', driver: 'Tài xế', admin: 'Quản trị viên', business: 'Doanh nghiệp', employee: 'Nhân viên',
  card: 'Thẻ', wallet: 'Ví điện tử', cash: 'Tiền mặt', bank_transfer: 'Chuyển khoản', cod: 'COD',
  order_create: 'Tạo đơn', order_manage: 'Quản lý đơn', business_admin: 'Quản trị doanh nghiệp',
  deposit: 'Nạp tiền', withdraw: 'Rút tiền', payment: 'Thanh toán', refund: 'Hoàn tiền', bonus: 'Thưởng',
};
const fields = {
  id: 'ID', code: 'Mã đơn', customer: 'Khách hàng', driver: 'Tài xế', fullName: 'Họ tên',
  email: 'Email', phone: 'Số điện thoại', role: 'Vai trò', status: 'Trạng thái', fee: 'Cước giao',
  cod: 'Tiền thu hộ', createdAt: 'Ngày tạo', reference: 'Mã giao dịch', amount: 'Số tiền',
  method: 'Hình thức', paidAt: 'Ngày thanh toán', balance: 'Số dư', balanceBefore: 'Số dư trước',
  balanceAfter: 'Số dư sau', reviewed: 'Người được đánh giá', rating: 'Điểm', comment: 'Nhận xét',
  description: 'Mô tả', bank: 'Ngân hàng', pickupName: 'Người gửi', pickupPhone: 'Điện thoại người gửi',
  pickupAddress: 'Địa chỉ lấy hàng', deliveryName: 'Người nhận', deliveryPhone: 'Điện thoại người nhận',
  deliveryAddress: 'Địa chỉ giao hàng', weight: 'Khối lượng', notes: 'Ghi chú', deliveredAt: 'Ngày giao xong',
  quantity: 'Số lượng', label: 'Nhãn', contactName: 'Người liên hệ', contactPhone: 'Số điện thoại',
  addressLine: 'Địa chỉ', ward: 'Phường/xã', district: 'Quận/huyện', city: 'Tỉnh/thành phố',
  isDefault: 'Mặc định', oldStatus: 'Trạng thái cũ', newStatus: 'Trạng thái mới', reason: 'Lý do',
  licenseNumber: 'Số giấy phép', vehiclePlate: 'Biển số', vehicleType: 'Loại xe',
  vehicleBrand: 'Hãng xe', vehicleModel: 'Mẫu xe', applicantNote: 'Ghi chú hồ sơ',
  reviewNote: 'Ghi chú xét duyệt', reviewStatus: 'Trạng thái xét duyệt', driverName: 'Tài xế',
  plateNumber: 'Biển số', brand: 'Hãng xe', model: 'Mẫu xe', year: 'Năm sản xuất',
  registrationNumber: 'Số đăng ký', maxWeightKg: 'Tải trọng (kg)', insuranceExpiryDate: 'Hạn bảo hiểm',
  lastInspectionDate: 'Ngày kiểm định', isActive: 'Đang hoạt động', businessName: 'Doanh nghiệp',
  permissionLevel: 'Quyền', taxCode: 'Mã số thuế', ownerName: 'Chủ doanh nghiệp', ownerEmail: 'Email chủ doanh nghiệp',
};
const tableFields = {
  orders: ['code', 'customer', 'driver', 'status', 'fee', 'createdAt'],
  users: ['fullName', 'email', 'phone', 'role', 'status', 'createdAt'],
  payments: ['code', 'reference', 'amount', 'method', 'status', 'createdAt'],
  wallets: ['fullName', 'email', 'balance', 'status', 'createdAt'],
  transactions: ['fullName', 'method', 'amount', 'balanceAfter', 'status', 'createdAt'],
  vnpay: ['fullName', 'reference', 'bank', 'amount', 'status', 'createdAt'],
  reviews: ['code', 'customer', 'reviewed', 'rating', 'comment', 'createdAt'],
};
export const reportNav = [
  { id: 'orders', label: 'Đơn hàng', icon: 'bi-box-seam' },
  { id: 'payments', label: 'Thanh toán', icon: 'bi-credit-card' },
  { id: 'wallets', label: 'Ví điện tử', icon: 'bi-wallet2' },
  { id: 'transactions', label: 'Giao dịch ví', icon: 'bi-arrow-left-right' },
  { id: 'vnpay', label: 'Giao dịch VNPay', icon: 'bi-bank' },
  { id: 'reviews', label: 'Đánh giá', icon: 'bi-star' },
];

function format(key, value) {
  if (value == null || value === '') return '—';
  if (['fee', 'cod', 'amount', 'balance', 'balanceBefore', 'balanceAfter'].includes(key)) return money.format(value);
  if (key.endsWith('At')) {
    const timestamp = Date.parse(value);
    return Number.isNaN(timestamp) ? String(value) : date.format(timestamp);
  }
  if (['isActive', 'isDefault'].includes(key)) return Number(value) ? 'Có' : 'Không';
  if (key === 'rating') return `${value}/5`;
  return labels[value] || String(value);
}

function RecordsTable({ rows, columns, open, action }) {
  if (!rows.length) return <p className="report-empty">Không có bản ghi phù hợp.</p>;
  return <div className="table-responsive"><table className="table admin-table align-middle mb-0">
    <thead><tr>{columns.map(key => <th key={key} scope="col">{fields[key]}</th>)}{open && <th scope="col">Thao tác</th>}</tr></thead>
    <tbody>{rows.map(row => <tr key={row.id}>
      {columns.map(key => <td key={key}>{key === 'status'
        ? <span className="report-status" data-status={row.status}>{format(key, row[key])}</span>
        : format(key, row[key])}</td>)}
      {open && <td><div className="report-actions">
        <button className="link-button" onClick={() => open(row)}>Chi tiết</button>{action?.(row)}
      </div></td>}
    </tr>)}</tbody>
  </table></div>;
}

export function RecordDetail({ kind, row, close }) {
  const path = ['orders', 'users', 'businesses'].includes(kind) ? `/admin/${kind}/${row.id}` : null;
  const [result, setResult] = useState(null);
  const [error, setError] = useState('');
  useEffect(() => {
    let active = true;
    function escape(event) { if (event.key === 'Escape') close(); }
    document.addEventListener('keydown', escape);
    if (path) api(path).then(data => { if (active) setResult(data); })
      .catch(err => { if (active) setError(err.message); });
    return () => { active = false; document.removeEventListener('keydown', escape); };
  }, [path, close]);
  const detail = { ...row, ...(result?.order ?? result?.user) };
  const groups = [
    ['Lịch sử đơn hàng', result?.history, ['createdAt', 'status', 'description']],
    ['Các mặt hàng', result?.items, ['description', 'quantity', 'weight', 'amount']],
    ['Sổ địa chỉ', result?.addresses, ['label', 'contactName', 'contactPhone', 'addressLine', 'ward', 'city', 'isDefault']],
    ['Nhân viên doanh nghiệp', result?.employees, ['fullName', 'email', 'permissionLevel', 'status', 'createdAt']],
    ['Lịch sử tài khoản', result?.statusHistory, ['createdAt', 'oldStatus', 'newStatus', 'reason']],
  ];
  return <div className="modal-backdrop-custom" onMouseDown={event => { if (event.target === event.currentTarget) close(); }}>
    <div className="modal-card report-detail" role="dialog" aria-modal="true" aria-labelledby="record-title">
      <div className="modal-head"><h2 id="record-title">Chi tiết {row.code || row.fullName || row.businessName || row.plateNumber || `#${row.id}`}</h2>
        <button className="icon-btn" autoFocus onClick={close} aria-label="Đóng"><i className="bi bi-x-lg" /></button></div>
      <div className="modal-body">
        {error && <div className="alert alert-danger" role="alert">{error}</div>}
        {path && !result && !error && <p role="status">Đang tải chi tiết…</p>}
        <dl className="detail-grid">{Object.entries(detail).filter(([key]) => fields[key]).map(([key, value]) =>
          <div key={key}><dt>{fields[key]}</dt><dd>{format(key, value)}</dd></div>)}</dl>
        {groups.map(([title, items, columns]) => items && <section key={title} className="detail-section">
          <h3>{title}</h3><RecordsTable rows={items} columns={columns} />
        </section>)}
      </div>
    </div>
  </div>;
}

export function ReportRecords({ kind, refreshKey, open, editUser }) {
  const [input, setInput] = useState('');
  const [query, setQuery] = useState('');
  const [status, setStatus] = useState('');
  const [page, setPage] = useState(1);
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);
  useEffect(() => {
    let active = true;
    setLoading(true);
    setError('');
    const params = new URLSearchParams({ page: String(page), q: query, status });
    api(`/admin/records/${kind}?${params}`).then(payload => {
      if (!active) return;
      const lastPage = Math.max(1, Math.ceil(payload.total / payload.size));
      if (page > lastPage) setPage(lastPage);
      else setData(payload);
    }).catch(err => { if (active) setError(err.message); })
      .finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, [kind, page, query, status, refreshKey]);
  const pages = data ? Math.max(1, Math.ceil(data.total / data.size)) : 1;
  return <div className="data-card report-list">
    <form className="report-toolbar" onSubmit={event => { event.preventDefault(); setPage(1); setQuery(input.trim()); }}>
      <input className="form-control" aria-label="Từ khóa tìm kiếm" placeholder="Tìm trong danh sách…" value={input} onChange={event => {
        setInput(event.target.value);
        if (!event.target.value) { setQuery(''); setPage(1); }
      }} />
      <button className="btn btn-primary" type="submit">Tìm kiếm</button>
      <select className="form-select" aria-label={kind === 'reviews' ? 'Điểm đánh giá' : 'Trạng thái'}
        value={status} onChange={event => { setPage(1); setStatus(event.target.value); }}>
        <option value="">{kind === 'reviews' ? 'Tất cả điểm' : 'Tất cả trạng thái'}</option>
        {data?.statuses.map(value => <option value={value} key={value}>{format(kind === 'reviews' ? 'rating' : 'status', value)}</option>)}
      </select>
    </form>
    {loading && <p className="report-empty" role="status">Đang tải dữ liệu…</p>}
    {error && <div className="alert alert-danger mx-3" role="alert">{error}</div>}
    {!loading && !error && data && <>
      <RecordsTable rows={data.records} columns={tableFields[kind]} open={open} action={editUser && (row =>
        <button className="link-button" onClick={() => editUser(row)}>{row.status === 'active' ? 'Khóa' : 'Kích hoạt'}</button>)} />
      <div className="report-pagination"><span>{number.format(data.total)} bản ghi · Trang {page}/{pages}</span>
        <div><button className="btn btn-light" disabled={page === 1} onClick={() => setPage(page - 1)}>Trước</button>
          <button className="btn btn-light" disabled={page >= pages} onClick={() => setPage(page + 1)}>Sau</button></div>
      </div>
    </>}
  </div>;
}

function Distribution({ title, rows }) {
  const total = rows.reduce((sum, row) => sum + Number(row.total), 0);
  let position = 0;
  const segments = rows.map((row, index) => {
    const start = position;
    position += Number(row.total) * 100 / total;
    return `${colors[index % colors.length]} ${start}% ${position}%`;
  });
  return <section className="report-chart"><h2>{title}</h2>{total ? <>
    <div className="report-ring" aria-hidden="true" style={{ background: `conic-gradient(${segments.join(',')})` }}>
      <span>{number.format(total)}</span>
    </div>
    <ul className="chart-legend">{rows.map(({ label, total: count }, index) => <li key={label}>
      <i style={{ backgroundColor: colors[index % colors.length] }} /><span>{format('status', label)}</span><strong>{number.format(count)} <small>{Math.round(Number(count) / total * 100)}%</small></strong>
    </li>)}</ul>
  </> : <p className="report-empty">Chưa có dữ liệu.</p>}</section>;
}

function Trends({ data, financial = false }) {
  const paidAmounts = new Map(data.paymentDays.map(row => [row.day, Number(row.total)]));
  const orderCounts = new Map(data.orderDays.map(row => [row.day, Number(row.total)]));
  const userCounts = new Map(data.userDays.map(row => [row.day, Number(row.total)]));
  const end = Date.parse(data.end);
  const step = data.days === 90 ? 7 : data.days === 30 ? 2 : 1;
  const points = Array.from({ length: Math.ceil(data.days / step) }, (_, index) => {
    const start = index * step;
    const days = Array.from({ length: Math.min(step, data.days - start) }, (_, i) =>
      new Date(end - (data.days - start - i - 1) * 86400000).toISOString().slice(0, 10));
    return {
      day: days[0], span: days.length === 1 ? days[0] : `${days[0]} – ${days.at(-1)}`,
      orders: days.reduce((sum, day) => sum + ((financial ? paidAmounts : orderCounts).get(day) || 0), 0),
      users: days.reduce((sum, day) => sum + (userCounts.get(day) || 0), 0),
    };
  });
  const peak = Math.max(1, ...points.map(point => financial ? point.orders : Math.max(point.orders, point.users)));
  const interval = Math.max(1, Math.ceil(peak / 4));
  return <section className="report-chart trend-chart">
    <div className="chart-heading"><div><h2>{financial ? 'Giá trị thanh toán đơn thành công' : 'Đơn hàng và tài khoản mới'}</h2><p>{financial ? 'Số tiền' : 'Số lượng'} theo {step === 1 ? 'ngày' : `nhóm ${step} ngày`}</p></div>
      {!financial && <ul className="chart-legend trend-legend"><li><i style={{ background: colors[0] }} />Đơn hàng</li>
        <li><i style={{ background: colors[1] }} />Tài khoản</li></ul>}</div>
    <div className="trend-grid">
      <div className="trend-scale" aria-hidden="true">{[4, 3, 2, 1, 0].map(value => <span key={value}>{number.format(value * interval)}{financial ? ' ₫' : ''}</span>)}</div>
      <div className="trend-bars" aria-hidden="true">{points.map((point, index) => <div className="trend-point" key={point.day}
        title={financial ? `${point.span} · ${money.format(point.orders)}` : `${point.span} · ${point.orders} đơn hàng · ${point.users} tài khoản`}>
        <div className="trend-pair"><i style={{ height: `${point.orders / (interval * 4) * 100}%` }} />
          {!financial && <i style={{ height: `${point.users / (interval * 4) * 100}%` }} />}</div>
        <span>{index % Math.ceil(points.length / 7) === 0 ? point.day.slice(5).split('-').reverse().join('/') : ''}</span>
      </div>)}</div>
    </div>
    <details className="chart-data"><summary>Xem số liệu biểu đồ</summary>
      <div className="table-responsive"><table className="table admin-table mb-0">
        <thead><tr><th>Khoảng thời gian</th><th>{financial ? 'Thanh toán thành công' : 'Đơn hàng'}</th>{!financial && <th>Tài khoản mới</th>}</tr></thead>
        <tbody>{points.map(point => <tr key={point.day}><td>{point.span}</td><td>{financial ? money.format(point.orders) : point.orders}</td>{!financial && <td>{point.users}</td>}</tr>)}</tbody>
      </table></div>
    </details>
  </section>;
}

export function Dashboard({ go, refreshKey, openOrder }) {
  const [days, setDays] = useState(30);
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  useEffect(() => {
    let active = true;
    setError('');
    api(`/admin/overview?days=${days}`).then(payload => { if (active) setData(payload); })
      .catch(err => { if (active) setError(err.message); });
    return () => { active = false; };
  }, [days, refreshKey]);
  const cards = data && [
    ['Đơn hàng', 'orders', 'orders', 'bi-box-seam', 'blue'],
    ['Tài khoản', 'users', 'users', 'bi-people', 'violet'],
    ['Tài xế sẵn sàng nhận đơn', 'availableDrivers', null, 'bi-person-check', 'green'],
    ['Doanh nghiệp', 'businesses', 'businesses', 'bi-buildings', 'blue'],
    ['Hồ sơ tài xế chờ duyệt', 'applications', 'drivers', 'bi-person-vcard', 'amber'],
    ['Phương tiện chờ duyệt', 'vehicles', 'vehicles', 'bi-truck', 'amber'],
    ['Đánh giá', 'reviews', 'reviews', 'bi-star', 'violet'],
    ['Cấu hình giá', 'services', 'services', 'bi-tags', 'blue'],
    ['Giao dịch thanh toán đơn', 'payments', 'payments', 'bi-credit-card', 'green'],
    ['Tổng hồ sơ tài xế', 'allApplications', 'drivers', 'bi-person-vcard', 'blue'],
    ['Tổng phương tiện', 'allVehicles', 'vehicles', 'bi-truck', 'violet'],
    ['Hàng hóa bị hạn chế', 'prohibitedGoods', 'rules', 'bi-shield-check', 'amber'],
    ['Mã giảm giá', 'discounts', 'rules', 'bi-ticket-perforated', 'green'],
    ['Ví điện tử', 'wallets', 'wallets', 'bi-wallet2', 'blue'],
    ['Giao dịch ví', 'transactions', 'transactions', 'bi-arrow-left-right', 'violet'],
    ['Giao dịch VNPay', 'vnpay', 'vnpay', 'bi-bank', 'green'],
  ];
  function renderCard([label, key, page, icon, color]) {
    const content = <><span className={`stat-icon ${color}`}><i className={`bi ${icon}`} /></span>
      <span><strong>{data.totals[key] == null ? '—' : number.format(data.totals[key])}</strong><small>{label}</small></span></>;
    return page ? <button className="dashboard-stat" key={key} onClick={() => go(page)}>{content}</button>
      : <div className="dashboard-stat" key={key}>{content}</div>;
  }

  return <div className="dashboard">
    {error && <div className="alert alert-danger" role="alert">{error}</div>}
    {!data && !error && <p className="report-empty" role="status">Đang tải thống kê…</p>}
    {data && <>
      <div className="dashboard-label">Toàn hệ thống</div>
      <div className="stat-grid">{cards.slice(0, 4).map(renderCard)}</div>
      <div className="dashboard-period"><span className="dashboard-label">Theo thời gian</span>
        <select className="form-select" aria-label="Khoảng thời gian" value={days} onChange={event => setDays(Number(event.target.value))}>
          {[7, 30, 90].map(value => <option key={value} value={value}>{value} ngày gần nhất</option>)}
        </select>
      </div>
      {data.days !== days && !error && <p role="status">Đang cập nhật khoảng thời gian…</p>}
      {data.days === days && <>
        <div className="finance-grid">
          <div className="report-chart"><h2>Cước của đơn đã giao</h2><strong>{money.format(data.totals.deliveredFees)}</strong></div>
          <div className="report-chart"><h2>Thanh toán đơn thành công</h2><strong>{money.format(data.totals.completedPayments)}</strong></div>
        </div>
        <Trends data={data} />
        <Trends data={data} financial />
      </>}
      <div className="distribution-grid">
        {data.days === days && <Distribution title="Trạng thái của đơn tạo trong kỳ" rows={data.ordersByStatus} />}
        <Distribution title="Tài khoản theo vai trò" rows={data.roles} />
      </div>
      <div className="dashboard-label">Vận hành và đối soát</div>
      <div className="stat-grid">{cards.slice(4).map(renderCard)}</div>
      <section className="data-card">
        <div className="report-section-head"><h2>Đơn hàng mới nhất</h2><button className="link-button" onClick={() => go('orders')}>Tất cả đơn hàng <i className="bi bi-arrow-right" /></button></div>
        <RecordsTable rows={data.recent} columns={tableFields.orders} open={openOrder} />
      </section>
    </>}
  </div>;
}
