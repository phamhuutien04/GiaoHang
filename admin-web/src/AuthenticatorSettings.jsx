import { useEffect, useState } from 'react';
import { api } from './api';
import ChangePassword from './ChangePassword';

export default function AuthenticatorSettings() {
  const [enabled, setEnabled] = useState(null);
  const [setup, setSetup] = useState(null);
  const [password, setPassword] = useState('');
  const [otpCode, setOtpCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  useEffect(() => {
    let active = true;
    api('/auth/2fa').then(result => { if (active) setEnabled(result.enabled); })
      .catch(err => { if (active) setError(err.message); });
    return () => { active = false; };
  }, []);

  async function submit(event) {
    event.preventDefault();
    setBusy(true);
    setError('');
    setNotice('');
    const action = enabled ? 'disable' : setup ? 'enable' : 'setup';
    const body = action === 'setup' ? { password } : action === 'enable' ? { otpCode } : { password, otpCode };
    try {
      const result = await api(`/auth/2fa/${action}`, { method: 'POST', body });
      if (action === 'setup') setSetup(result);
      else {
        setEnabled(result.enabled);
        setSetup(null);
        setNotice(result.enabled ? 'Đã bật xác thực hai bước.' : 'Đã tắt xác thực hai bước.');
      }
      setPassword('');
      setOtpCode('');
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  const cells = setup?.qr;
  return <div className="row g-3 align-items-start" style={{ maxWidth: 1150 }}>
    <div className="col-12 col-lg-6"><section className="data-card p-4">
    <h2 className="h5">Xác thực hai bước</h2>
    {notice && <p className="alert alert-success" role="status">{notice}</p>}
    {error && <p className="alert alert-danger" role="alert">{error}</p>}
    {enabled === null ? !error && <p role="status">Đang tải…</p> : <>
      <p>Trạng thái <strong>{enabled ? 'Đã bật' : 'Chưa bật'}</strong></p>
      <form onSubmit={submit}>
        {setup ? <>
          <p>Quét QR bằng Google Authenticator, Microsoft Authenticator hoặc ứng dụng TOTP.</p>
          {cells?.length > 0 && <svg viewBox={`-4 -4 ${cells.length + 8} ${cells.length + 8}`}
            width="222" height="222" role="img" aria-label="Mã QR thiết lập Authenticator"
            shapeRendering="crispEdges" style={{ display: 'block', background: '#fff', maxWidth: '100%' }}>
            <path fill="#000" d={cells.flatMap((row, y) => row.map((cell, x) => cell ? `M${x} ${y}h1v1h-1z` : '')).join('')} />
          </svg>}
          <details className="my-3"><summary>Nhập khóa thiết lập thủ công</summary>
            <code className="d-block mt-2 text-break">{setup.manualKey}</code>
            <p className="mb-0">Chọn loại dựa trên thời gian trong Authenticator. Thiết lập có hiệu lực trong 10 phút.</p>
          </details>
        </> : <label className="d-block my-3">Mật khẩu hiện tại
          <input className="form-control mt-1" type="password" autoComplete="current-password"
            value={password} onChange={event => setPassword(event.target.value)} required disabled={busy} />
        </label>}
        {(enabled || setup) && <label className="d-block my-3">Mã 6 số từ Authenticator
          <input className="form-control mt-1" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}"
            maxLength={6} value={otpCode} onChange={event => setOtpCode(event.target.value.replace(/\D/g, ''))}
            required disabled={busy} />
        </label>}
        <button className={enabled ? 'btn btn-outline-danger' : 'btn btn-primary'} disabled={busy}>
          {busy ? 'Đang xử lý…' : enabled ? 'Tắt xác thực hai bước' : setup ? 'Xác nhận và bật' : 'Thiết lập Authenticator'}
        </button>
        {setup && <button type="button" className="btn btn-link ms-2" disabled={busy}
          onClick={() => { setSetup(null); setOtpCode(''); setError(''); }}>Tạo lại mã QR</button>}
      </form>
    </>}
    </section></div>
    <div className="col-12 col-lg-6"><section className="data-card p-4">
      <h2 className="h5">Mật khẩu</h2>
      <p>Cập nhật mật khẩu đăng nhập của tài khoản quản trị.</p>
      {enabled !== null && <ChangePassword enabled={enabled} onChanged={() => {
        setSetup(null);
        setPassword('');
        setOtpCode('');
        setError('');
        setNotice('');
      }} />}
    </section></div>
  </div>;
}
