import { useState } from 'react';
import { api } from './api';

export default function ChangePassword({ enabled, onChanged }) {
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    const { currentPassword, newPassword, confirmation, otpCode } =
      Object.fromEntries(new FormData(event.currentTarget));
    setError('');
    if ([...newPassword].length < 8 || new TextEncoder().encode(newPassword).length > 72) {
      setError('Mật khẩu mới cần ít nhất 8 ký tự và tối đa 72 byte.');
      return;
    }
    if (newPassword !== confirmation) {
      setError('Mật khẩu nhập lại chưa khớp.');
      return;
    }
    setBusy(true);
    try {
      const result = await api('/auth/change-password', {
        method: 'POST', body: { currentPassword, newPassword, otpCode },
      });
      setOpen(false);
      setNotice(result.message);
      onChanged();
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  return <>
    {notice && <p className="alert alert-success" role="status">{notice}</p>}
    {!open ? <button type="button" className="btn btn-outline-primary" onClick={() => {
      setNotice('');
      setOpen(true);
    }}>Đổi mật khẩu</button> : <form onSubmit={submit}>
      <h2 className="h5">Đổi mật khẩu</h2>
      <fieldset disabled={busy}>
        <label className="d-block my-3">Mật khẩu hiện tại
          <input className="form-control mt-1" name="currentPassword" type="password"
            autoComplete="current-password" required />
        </label>
        <label className="d-block my-3">Mật khẩu mới
          <input className="form-control mt-1" name="newPassword" type="password"
            autoComplete="new-password" aria-describedby="new-password-rules" required />
          <span id="new-password-rules" className="form-text">
            8–72 ký tự, gồm chữ hoa, chữ thường, số và ký tự trong @$!%*?&amp;.
          </span>
        </label>
        <label className="d-block my-3">Nhập lại mật khẩu mới
          <input className="form-control mt-1" name="confirmation" type="password"
            autoComplete="new-password" required />
        </label>
        {enabled && <label className="d-block my-3">Mã 6 số từ Authenticator
          <input className="form-control mt-1" name="otpCode" inputMode="numeric"
            autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} required />
        </label>}
        {error && <p className="alert alert-danger" role="alert">{error}</p>}
        <button className="btn btn-primary">{busy ? 'Đang lưu…' : 'Lưu mật khẩu'}</button>
        <button type="button" className="btn btn-link ms-2" onClick={() => {
          setOpen(false);
          setError('');
        }}>Hủy</button>
      </fieldset>
    </form>}
  </>;
}
