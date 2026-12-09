const express = require('express');
const router = express.Router();
const crypto = require('crypto');
const querystring = require('querystring');
const { requireAuth } = require('./middleware/require-auth');
const db = require('./db');
const { ensureWithdrawalTables } = require('./services/withdrawals');
const { getCoinSummary, redeemCoinsToWallet } = require('./services/coins');
const { createNotification } = require('./services/notifications');

// ══════════════════════════════════════════════════════════════════════════════
// VNPAY CONFIG
// ══════════════════════════════════════════════════════════════════════════════
const VNPAY_TMN_CODE = process.env.VNPAY_TMN_CODE || 'NCXQSKDA';
const VNPAY_HASH_SECRET = process.env.VNPAY_HASH_SECRET || '3JZUEQJSDQTNQE1I0S2XUKH4WHWNE8L8';
const VNPAY_BASE_URL = process.env.VNPAY_BASE_URL || 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html';
const VNPAY_RETURN_URL = process.env.VNPAY_RETURN_URL || 'http://127.0.0.1:3000/api/wallet/vnpay-callback';

const PAYOS_CLIENT_ID = (process.env.PAYOS_CLIENT_ID || '').trim();
const PAYOS_API_KEY = (process.env.PAYOS_API_KEY || '').trim();
const PAYOS_CHECKSUM_KEY = (process.env.PAYOS_CHECKSUM_KEY || '').trim();
const PAYOS_API_URL = process.env.PAYOS_API_URL || 'https://api-merchant.payos.vn/v2/payment-requests';

function createPayOSSignature({ amount, cancelUrl, description, orderCode, returnUrl }) {
  const raw = `amount=${amount}&cancelUrl=${cancelUrl}&description=${description}&orderCode=${orderCode}&returnUrl=${returnUrl}`;
  return crypto.createHmac('sha256', PAYOS_CHECKSUM_KEY).update(raw).digest('hex');
}

// ══════════════════════════════════════════════════════════════════════════════
// HELPER: Create VNPay Secure Hash
// ══════════════════════════════════════════════════════════════════════════════
function createVNPaySecureHash(params) {
  const sortedParams = Object.keys(params)
    .filter(key => params[key] !== '' && params[key] !== undefined && params[key] !== null)
    .sort()
    .reduce((obj, key) => {
      obj[key] = params[key];
      return obj;
    }, {});

  const signData = querystring.stringify(sortedParams, { encode: false });
  const hmac = crypto.createHmac('sha512', VNPAY_HASH_SECRET);
  return hmac.update(Buffer.from(signData, 'utf-8')).digest('hex');
}

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/wallet - Lấy thông tin ví
// ══════════════════════════════════════════════════════════════════════════════
router.get('/', requireAuth, async (req, res) => {
  try {
    const userId = req.auth.sub;
    const [wallets] = await db.query(
      'SELECT id, user_id, balance, status, created_at FROM wallets WHERE user_id = ?',
      [userId]
    );

    if (wallets.length === 0) {
      // Tạo ví mới nếu chưa có
      await db.query('INSERT INTO wallets (user_id, balance, status) VALUES (?, 0.00, "active")', [userId]);
      return res.json({ balance: 0, status: 'active', transactions: [] });
    }

    const wallet = wallets[0];

    // Lấy 10 giao dịch gần nhất
    const [transactions] = await db.query(
      `SELECT id, transaction_type, amount, balance_before, balance_after, description, 
              reference_type, reference_id, status, created_at
       FROM wallet_transactions 
       WHERE wallet_id = ? 
       ORDER BY created_at DESC 
       LIMIT 10`,
      [wallet.id]
    );

    res.json({
      walletId: wallet.id,
      balance: parseFloat(wallet.balance),
      status: wallet.status,
      transactions: transactions.map(t => ({
        id: t.id,
        type: t.transaction_type,
        amount: parseFloat(t.amount),
        balanceBefore: parseFloat(t.balance_before),
        balanceAfter: parseFloat(t.balance_after),
        description: t.description,
        referenceType: t.reference_type,
        referenceId: t.reference_id,
        status: t.status,
        createdAt: t.created_at,
      })),
    });
  } catch (err) {
    console.error('Get wallet error:', err);
    res.status(500).json({ error: 'Lỗi khi lấy thông tin ví' });
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// POST /api/wallet/deposit - Tạo link nạp tiền PayOS / VNPay
// ══════════════════════════════════════════════════════════════════════════════
router.post('/deposit', requireAuth, async (req, res) => {
  try {
    const userId = req.auth.sub;
    const amount = Math.round(Number(req.body?.amount));
    const provider = String(req.body?.provider || 'payos').trim().toLowerCase() === 'vnpay'
      ? 'vnpay'
      : 'payos';

    if (!Number.isFinite(amount) || amount < 10000 || amount > 500000000) {
      return res.status(400).json({ message: 'Số tiền không hợp lệ (10,000đ - 500,000,000đ)' });
    }

    // Đảm bảo có ví
    await db.query(
      "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
      [userId]
    );
    const [wallets] = await db.query('SELECT id FROM wallets WHERE user_id = ?', [userId]);
    if (wallets.length === 0) {
      return res.status(404).json({ message: 'Không tìm thấy ví' });
    }

    const orderCode = Number(`${Date.now().toString().slice(-9)}${String(userId).slice(-2).padStart(2, '0')}`);
    const txnRef = provider === 'payos' ? `POS${orderCode}` : `SM${Date.now()}${userId}`;
    const createDate = new Date().toISOString().replace(/[-:TZ.]/g, '').slice(0, 14);
    const labelProvider = provider === 'payos' ? 'PayOS' : 'VNPay';

    await db.query(
      `INSERT INTO vnpay_transactions 
       (user_id, txn_ref, amount, order_info, status) 
       VALUES (?, ?, ?, ?, 'pending')`,
      [userId, txnRef, amount, `Nạp tiền vào ví ShipMatch qua ${labelProvider} - ${amount.toLocaleString('vi-VN')}đ`]
    );

    // Sinh link VNPay (luôn sẵn sàng làm link thanh toán / fallback sandbox)
    const vnpParams = {
      vnp_Version: '2.1.0',
      vnp_Command: 'pay',
      vnp_TmnCode: VNPAY_TMN_CODE,
      vnp_Amount: amount * 100,
      vnp_CreateDate: createDate,
      vnp_CurrCode: 'VND',
      vnp_IpAddr: req.ip || '127.0.0.1',
      vnp_Locale: 'vn',
      vnp_OrderInfo: `Nap tien vi ShipMatch ${amount}`,
      vnp_OrderType: 'other',
      vnp_ReturnUrl: VNPAY_RETURN_URL,
      vnp_TxnRef: txnRef,
    };
    vnpParams.vnp_SecureHash = createVNPaySecureHash(vnpParams);
    const vnpayUrl = `${VNPAY_BASE_URL}?${querystring.stringify(vnpParams)}`;

    let paymentUrl = vnpayUrl;
    let qrCode = null;
    let vietQrImageUrl = null;
    let qrImageBase64 = null;
    let bankInfo = null;
    let mode = provider === 'vnpay' ? 'vnpay' : 'payos_vnpay_link';

    if (provider === 'payos' && PAYOS_CLIENT_ID && PAYOS_API_KEY && PAYOS_CHECKSUM_KEY) {
      try {
        const returnUrl = process.env.PAYOS_RETURN_URL || 'http://127.0.0.1:3000/api/wallet/payos-return';
        const cancelUrl = process.env.PAYOS_CANCEL_URL || 'http://127.0.0.1:3000/api/wallet/payos-cancel';
        const description = `Nap vi SM ${orderCode}`.slice(0, 25);
        const signature = createPayOSSignature({ amount, cancelUrl, description, orderCode, returnUrl });
        const payosRes = await fetch(PAYOS_API_URL, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-client-id': PAYOS_CLIENT_ID,
            'x-api-key': PAYOS_API_KEY,
          },
          body: JSON.stringify({
            orderCode,
            amount,
            description,
            returnUrl,
            cancelUrl,
            signature,
          }),
          signal: AbortSignal.timeout(8000),
        });
        const payosData = await payosRes.json().catch(() => ({}));
        if (payosRes.ok && payosData?.data?.checkoutUrl) {
          const d = payosData.data;
          paymentUrl = d.checkoutUrl;
          qrCode = d.qrCode || null;
          mode = 'payos_live';
          if (d.bin && d.accountNumber) {
            const addInfo = d.description || description;
            const accName = d.accountName || '';
            const qs = new URLSearchParams({
              amount: String(d.amount || amount),
              addInfo,
              ...(accName ? { accountName: accName } : {}),
            });
            vietQrImageUrl = `https://img.vietqr.io/image/${encodeURIComponent(d.bin)}-${encodeURIComponent(d.accountNumber)}-compact2.png?${qs.toString()}`;
            bankInfo = {
              bin: d.bin,
              accountNumber: d.accountNumber,
              accountName: accName,
              transferContent: addInfo,
            };
            // Fetch real PNG/JPG/WEBP QR image server-side (skip SVG which Flutter Image.memory cannot decode)
            const isRasterImage = buf =>
              buf.length > 200 && (
                (buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4E && buf[3] === 0x47) || // PNG
                (buf[0] === 0xFF && buf[1] === 0xD8 && buf[2] === 0xFF) || // JPEG
                (buf[0] === 0x52 && buf[1] === 0x49 && buf[2] === 0x46 && buf[3] === 0x46) // WEBP
              );
            const candidateUrls = [
              ...(qrCode ? [
                `https://api.qrserver.com/v1/create-qr-code/?format=png&size=320x320&margin=12&data=${encodeURIComponent(qrCode)}`,
                `https://quickchart.io/qr?format=png&size=320&margin=2&text=${encodeURIComponent(qrCode)}`,
              ] : []),
              vietQrImageUrl,
            ];
            for (const imgUrl of candidateUrls) {
              try {
                const imgRes = await fetch(imgUrl, { signal: AbortSignal.timeout(7000) });
                if (imgRes.ok) {
                  const buf = Buffer.from(await imgRes.arrayBuffer());
                  if (isRasterImage(buf)) {
                    qrImageBase64 = buf.toString('base64');
                    break;
                  }
                }
              } catch (_) {
                // Try fallback PNG QR generator
              }
            }
          }
        }
      } catch (err) {
        console.warn('PayOS live call failed, falling back to VNPay link:', err.message);
      }
    }

    return res.json({
      provider,
      mode,
      paymentUrl,
      vnpayUrl,
      qrCode,
      vietQrImageUrl,
      qrImageBase64,
      bankInfo,
      txnRef,
      orderCode,
      amount,
    });
  } catch (err) {
    console.error('Create deposit error:', err);
    return res.status(500).json({ message: 'Lỗi khi tạo yêu cầu nạp tiền' });
  }
});

async function verifyPayOSOrderPaid(orderCode) {
  if (!PAYOS_CLIENT_ID || !PAYOS_API_KEY) {
    return { configured: false, paid: false, status: 'UNCONFIGURED' };
  }
  const url = `${PAYOS_API_URL.replace(/\/$/, '')}/${encodeURIComponent(orderCode)}`;
  const res = await fetch(url, {
    method: 'GET',
    headers: {
      'x-client-id': PAYOS_CLIENT_ID,
      'x-api-key': PAYOS_API_KEY,
    },
    signal: AbortSignal.timeout(8000),
  });
  const payload = await res.json().catch(() => ({}));
  const data = payload?.data;
  const status = String(data?.status || '').toUpperCase();
  const amountPaid = Number(data?.amountPaid || 0);
  const amount = Number(data?.amount || 0);
  return {
    configured: true,
    ok: res.ok && payload?.code === '00',
    paid: status === 'PAID' && amountPaid >= amount && amount > 0,
    status: status || 'UNKNOWN',
    amountPaid,
    amount,
    raw: payload,
  };
}

async function creditPendingDepositTxn(txnRef, providerLabel, rawResponse = null) {
  let conn;
  try {
    conn = await db.getConnection();
    await conn.beginTransaction();
    const [[txn]] = await conn.execute(
      'SELECT id, user_id, amount, status FROM vnpay_transactions WHERE txn_ref = ? FOR UPDATE',
      [txnRef]
    );
    if (!txn) {
      await conn.rollback();
      return { notFound: true };
    }
    const amount = Number(txn.amount || 0);
    await conn.execute(
      "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
      [txn.user_id]
    );
    const [[wallet]] = await conn.execute(
      'SELECT id, balance FROM wallets WHERE user_id = ? FOR UPDATE',
      [txn.user_id]
    );
    if (txn.status === 'success') {
      await conn.commit();
      return {
        alreadyConfirmed: true,
        amount,
        balance: Number(wallet?.balance || 0),
        userId: txn.user_id,
      };
    }
    const balanceBefore = Number(wallet.balance || 0);
    const balanceAfter = balanceBefore + amount;
    const [wtResult] = await conn.execute(
      `INSERT INTO wallet_transactions
        (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
       VALUES (?, 'deposit', ?, ?, ?, ?, 'vnpay', ?, 'completed')`,
      [wallet.id, amount, balanceBefore, balanceAfter, `Nạp tiền vào ví - ${txnRef}`, txn.id]
    );
    await conn.execute('UPDATE wallets SET balance = ? WHERE id = ?', [balanceAfter, wallet.id]);
    await conn.execute(
      `UPDATE vnpay_transactions
       SET wallet_transaction_id = ?, response_code = '00', transaction_status = '00', status = 'success', raw_response = COALESCE(?, raw_response)
       WHERE id = ?`,
      [wtResult.insertId, rawResponse ? JSON.stringify(rawResponse) : null, txn.id]
    );
    await conn.commit();
    await createNotification({
      userId: txn.user_id,
      type: 'wallet',
      title: `Nạp thành công ${Number(amount).toLocaleString('vi-VN')} đ`,
      body: `Số dư ví hiện tại: ${Number(balanceAfter).toLocaleString('vi-VN')} đ.`,
    });
    return {
      credited: true,
      amount,
      balance: balanceAfter,
      userId: txn.user_id,
    };
  } catch (err) {
    if (conn) await conn.rollback();
    throw err;
  } finally {
    if (conn) conn.release();
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// POST /api/wallet/deposit/confirm - Kiểm tra trạng thái từ PayOS API & cộng tiền
// ══════════════════════════════════════════════════════════════════════════════
router.post('/deposit/confirm', requireAuth, async (req, res) => {
  const userId = req.auth.sub;
  const txnRef = typeof req.body?.txnRef === 'string' ? req.body.txnRef.trim() : '';
  const provider = String(req.body?.provider || 'payos').trim().toLowerCase() === 'vnpay'
    ? 'VNPay'
    : 'PayOS';
  if (!txnRef) {
    return res.status(400).json({ message: 'Thiếu mã giao dịch nạp tiền.' });
  }
  try {
    const [[ownTxn]] = await db.execute(
      'SELECT id, user_id, amount, status FROM vnpay_transactions WHERE txn_ref = ? AND user_id = ? LIMIT 1',
      [txnRef, userId]
    );
    if (!ownTxn) {
      return res.status(404).json({ message: 'Không tìm thấy giao dịch nạp tiền.' });
    }
    if (ownTxn.status === 'success') {
      const [[w]] = await db.execute('SELECT balance FROM wallets WHERE user_id = ? LIMIT 1', [userId]);
      return res.json({
        paid: true,
        alreadyConfirmed: true,
        amount: Number(ownTxn.amount || 0),
        balance: Number(w?.balance || 0),
        message: 'Giao dịch này đã được cộng vào ví.',
      });
    }

    // Nếu là giao dịch PayOS và đã cấu hình PayOS API -> gọi thẳng PayOS API để xác thực đã thanh toán
    if (txnRef.startsWith('POS') && PAYOS_CLIENT_ID && PAYOS_API_KEY) {
      const orderCode = txnRef.slice(3);
      const check = await verifyPayOSOrderPaid(orderCode);
      if (!check.paid) {
        const statusMsg = check.status === 'CANCELLED'
          ? 'Giao dịch nạp tiền đã bị hủy.'
          : 'Hệ thống chưa ghi nhận chuyển khoản. Vui lòng hoàn tất chuyển khoản rồi thử lại.';
        return res.json({
          paid: false,
          status: check.status,
          message: statusMsg,
        });
      }
      const result = await creditPendingDepositTxn(txnRef, 'VietQR', check.raw);
      return res.json({
        paid: true,
        amount: result.amount,
        balance: result.balance,
        message: `Nạp tiền thành công! Đã cộng ${result.amount.toLocaleString('vi-VN')} đ vào ví.`,
      });
    }

    // Fallback khi chưa cấu hình PayOS key (sandbox / VNPay test)
    const result = await creditPendingDepositTxn(txnRef, provider);
    return res.json({
      paid: true,
      amount: result.amount,
      balance: result.balance,
      message: `Nạp tiền thành công! Đã cộng ${result.amount.toLocaleString('vi-VN')} đ vào ví.`,
    });
  } catch (err) {
    console.error('Confirm deposit error:', err);
    return res.status(500).json({ message: 'Không thể kiểm tra trạng thái thanh toán lúc này.' });
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/wallet/payos-return & /payos-cancel & POST /payos-webhook
// ══════════════════════════════════════════════════════════════════════════════
router.get('/payos-return', async (req, res) => {
  const orderCode = String(req.query.orderCode || '').trim();
  let creditedMsg = 'Bạn có thể quay lại ứng dụng ShipMatch AI để kiểm tra số dư ví.';
  try {
    if (/^\d+$/.test(orderCode) && PAYOS_CLIENT_ID && PAYOS_API_KEY) {
      const check = await verifyPayOSOrderPaid(orderCode);
      if (check.paid) {
        const result = await creditPendingDepositTxn(`POS${orderCode}`, 'PayOS', check.raw);
        if (result.amount) {
          creditedMsg = `Đã cộng ${result.amount.toLocaleString('vi-VN')} đ vào ví ShipMatch AI! Bạn có thể đóng tab này và quay lại ứng dụng.`;
        }
      }
    }
  } catch (err) {
    console.error('PayOS return verify error:', err.message);
  }
  return res.type('html').send(`<!doctype html><html lang="vi"><head><meta charset="utf-8"><title>Thanh toán PayOS</title><style>body{font-family:system-ui,sans-serif;background:#0D1B2E;color:#F0F6FF;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:20px}.card{background:#142035;border:1px solid #1E3A5F;border-radius:18px;padding:28px;max-width:420px;text-align:center}h2{color:#00E087;margin-top:0}</style></head><body><div class="card"><h2>Thanh toán thành công</h2><p>${creditedMsg}</p></div></body></html>`);
});

router.get('/payos-cancel', (_req, res) => {
  return res.type('html').send(`<!doctype html><html lang="vi"><head><meta charset="utf-8"><title>Đã hủy thanh toán</title><style>body{font-family:system-ui,sans-serif;background:#0D1B2E;color:#F0F6FF;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:20px}.card{background:#142035;border:1px solid #1E3A5F;border-radius:18px;padding:28px;max-width:420px;text-align:center}h2{color:#FF4F6B;margin-top:0}</style></head><body><div class="card"><h2>Đã hủy thanh toán PayOS</h2><p>Bạn có thể đóng tab này và quay lại ứng dụng ShipMatch AI.</p></div></body></html>`);
});

router.post('/payos-webhook', async (req, res) => {
  try {
    const data = req.body?.data;
    const orderCode = data?.orderCode;
    if (orderCode && (req.body?.code === '00' || req.body?.success === true)) {
      const check = await verifyPayOSOrderPaid(orderCode);
      if (check.paid) {
        await creditPendingDepositTxn(`POS${orderCode}`, 'PayOS', req.body);
      }
    }
    return res.json({ success: true });
  } catch (err) {
    console.error('PayOS webhook error:', err.message);
    return res.status(200).json({ success: false });
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/wallet/vnpay-callback - Callback từ VNPay
// ══════════════════════════════════════════════════════════════════════════════
router.get('/vnpay-callback', async (req, res) => {
  try {
    const vnpParams = req.query;
    const secureHash = vnpParams.vnp_SecureHash;

    // Xóa hash và signature để verify
    delete vnpParams.vnp_SecureHash;
    delete vnpParams.vnp_SecureHashType;

    // Verify signature
    const checkHash = createVNPaySecureHash(vnpParams);

    if (secureHash !== checkHash) {
      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=error&message=Invalid signature`);
    }

    const txnRef = vnpParams.vnp_TxnRef;
    const responseCode = vnpParams.vnp_ResponseCode;
    const amount = parseInt(vnpParams.vnp_Amount) / 100;

    // Lấy VNPay transaction
    const [vnpayTxns] = await db.query(
      'SELECT id, user_id, wallet_transaction_id, status FROM vnpay_transactions WHERE txn_ref = ?',
      [txnRef]
    );

    if (vnpayTxns.length === 0) {
      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=error&message=Transaction not found`);
    }

    const vnpayTxn = vnpayTxns[0];

    if (vnpayTxn.status !== 'pending') {
      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=success`);
    }

    // Check response code
    if (responseCode === '00') {
      // Success - Cập nhật ví
      const [wallets] = await db.query('SELECT id, balance FROM wallets WHERE user_id = ?', [vnpayTxn.user_id]);
      
      if (wallets.length > 0) {
        const wallet = wallets[0];
        const balanceBefore = parseFloat(wallet.balance);
        const balanceAfter = balanceBefore + amount;

        // Tạo wallet transaction
        const [wtResult] = await db.query(
          `INSERT INTO wallet_transactions 
           (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
           VALUES (?, 'deposit', ?, ?, ?, ?, 'vnpay', ?, 'completed')`,
          [wallet.id, amount, balanceBefore, balanceAfter, `Nạp tiền qua VNPay - ${txnRef}`, vnpayTxn.id]
        );

        // Update wallet balance
        await db.query('UPDATE wallets SET balance = ? WHERE id = ?', [balanceAfter, wallet.id]);

        // Update VNPay transaction
        await db.query(
          `UPDATE vnpay_transactions 
           SET wallet_transaction_id = ?, transaction_no = ?, bank_tran_no = ?, pay_date = ?, 
               response_code = ?, transaction_status = ?, status = 'success', raw_response = ?
           WHERE id = ?`,
          [
            wtResult.insertId,
            vnpParams.vnp_TransactionNo || null,
            vnpParams.vnp_BankTranNo || null,
            vnpParams.vnp_PayDate || null,
            responseCode,
            vnpParams.vnp_TransactionStatus || null,
            JSON.stringify(vnpParams),
            vnpayTxn.id,
          ]
        );
      }

      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=success&amount=${amount}`);
    } else {
      // Failed
      await db.query(
        `UPDATE vnpay_transactions 
         SET response_code = ?, status = 'failed', raw_response = ?
         WHERE id = ?`,
        [responseCode, JSON.stringify(vnpParams), vnpayTxn.id]
      );

      return res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=failed&code=${responseCode}`);
    }
  } catch (err) {
    console.error('VNPay callback error:', err);
    res.redirect(`${process.env.FRONTEND_URL || 'http://localhost:57009'}/wallet?status=error`);
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/wallet/transactions - Lịch sử giao dịch
// ══════════════════════════════════════════════════════════════════════════════
router.get('/transactions', requireAuth, async (req, res) => {
  try {
    const userId = req.auth.sub;
    const { page = 1, limit = 20 } = req.query;
    const offset = (page - 1) * limit;

    const [wallets] = await db.query('SELECT id FROM wallets WHERE user_id = ?', [userId]);
    if (wallets.length === 0) {
      return res.json({ transactions: [], total: 0, page: 1, totalPages: 0 });
    }

    const walletId = wallets[0].id;

    const [transactions] = await db.query(
      `SELECT id, transaction_type, amount, balance_before, balance_after, description, 
              reference_type, reference_id, status, created_at
       FROM wallet_transactions 
       WHERE wallet_id = ? 
       ORDER BY created_at DESC 
       LIMIT ? OFFSET ?`,
      [walletId, parseInt(limit), offset]
    );

    const [[{ total }]] = await db.query(
      'SELECT COUNT(*) as total FROM wallet_transactions WHERE wallet_id = ?',
      [walletId]
    );

    res.json({
      transactions: transactions.map(t => ({
        id: t.id,
        type: t.transaction_type,
        amount: parseFloat(t.amount),
        balanceBefore: parseFloat(t.balance_before),
        balanceAfter: parseFloat(t.balance_after),
        description: t.description,
        referenceType: t.reference_type,
        referenceId: t.reference_id,
        status: t.status,
        createdAt: t.created_at,
      })),
      total,
      page: parseInt(page),
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    console.error('Get transactions error:', err);
    res.status(500).json({ error: 'Lỗi khi lấy lịch sử giao dịch' });
  }
});

router.get('/bank-accounts', requireAuth, async (req, res, next) => {
  try {
    await ensureWithdrawalTables();
    const [accounts] = await db.execute(
      `SELECT id, bank_name AS bankName, account_number AS accountNumber,
              account_holder AS accountHolder, is_default AS isDefault,
              created_at AS createdAt
       FROM driver_bank_accounts
       WHERE user_id = ?
       ORDER BY is_default DESC, id DESC`,
      [req.auth.sub],
    );
    return res.json({ accounts });
  } catch (err) {
    return next(err);
  }
});

router.post('/bank-accounts', requireAuth, async (req, res, next) => {
  const bankName = typeof req.body?.bankName === 'string' ? req.body.bankName.trim() : '';
  const accountNumber = typeof req.body?.accountNumber === 'string'
    ? req.body.accountNumber.replace(/\s+/g, '')
    : '';
  const accountHolder = typeof req.body?.accountHolder === 'string'
    ? req.body.accountHolder.trim().toUpperCase()
    : '';
  if (bankName.length < 2 || bankName.length > 100 ||
      !/^[0-9]{6,25}$/.test(accountNumber) ||
      accountHolder.length < 2 || accountHolder.length > 120 ||
      /^[0-9]+$/.test(accountHolder)) {
    return res.status(400).json({ message: 'Số tài khoản chỉ gồm chữ số (6–25 số) và tên chủ tài khoản phải là chữ.' });
  }
  try {
    await ensureWithdrawalTables();
    const [[existing]] = await db.execute(
      'SELECT COUNT(*) AS total FROM driver_bank_accounts WHERE user_id = ?',
      [req.auth.sub],
    );
    const isDefault = Number(existing?.total || 0) === 0 ? 1 : 0;
    const [result] = await db.execute(
      `INSERT INTO driver_bank_accounts (user_id, bank_name, account_number, account_holder, is_default)
       VALUES (?, ?, ?, ?, ?)`,
      [req.auth.sub, bankName, accountNumber, accountHolder, isDefault],
    );
    return res.status(201).json({
      id: result.insertId,
      message: 'Đã thêm tài khoản ngân hàng.',
    });
  } catch (err) {
    return next(err);
  }
});

router.delete('/bank-accounts/:id', requireAuth, async (req, res, next) => {
  try {
    await ensureWithdrawalTables();
    const [result] = await db.execute(
      'DELETE FROM driver_bank_accounts WHERE id = ? AND user_id = ?',
      [req.params.id, req.auth.sub],
    );
    if (!result.affectedRows) {
      return res.status(404).json({ message: 'Không tìm thấy tài khoản ngân hàng.' });
    }
    return res.json({ message: 'Đã xóa tài khoản ngân hàng.' });
  } catch (err) {
    return next(err);
  }
});

router.get('/withdrawals', requireAuth, async (req, res, next) => {
  try {
    await ensureWithdrawalTables();
    const [withdrawals] = await db.execute(
      `SELECT id, bank_name AS bankName, account_number AS accountNumber,
              account_holder AS accountHolder, CAST(amount AS DOUBLE) AS amount,
              status, admin_note AS adminNote, created_at AS createdAt,
              reviewed_at AS reviewedAt
       FROM withdrawal_requests
       WHERE user_id = ?
       ORDER BY created_at DESC LIMIT 50`,
      [req.auth.sub],
    );
    return res.json({ withdrawals });
  } catch (err) {
    return next(err);
  }
});

router.post('/withdrawals', requireAuth, async (req, res, next) => {
  const bankAccountId = Number(req.body?.bankAccountId);
  const amount = Math.round(Number(req.body?.amount));
  if (!Number.isInteger(bankAccountId) || bankAccountId <= 0 ||
      !Number.isFinite(amount) || amount < 10000 || amount > 500000000) {
    return res.status(400).json({ message: 'Số tiền rút tối thiểu là 10.000 đ và cần chọn tài khoản ngân hàng.' });
  }
  let c;
  try {
    await ensureWithdrawalTables();
    c = await db.getConnection();
    await c.beginTransaction();
    const [[bank]] = await c.execute(
      'SELECT bank_name, account_number, account_holder FROM driver_bank_accounts WHERE id = ? AND user_id = ?',
      [bankAccountId, req.auth.sub],
    );
    if (!bank) {
      await c.rollback();
      return res.status(404).json({ message: 'Không tìm thấy tài khoản ngân hàng đã chọn.' });
    }
    await c.execute(
      "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
      [req.auth.sub],
    );
    const [[wallet]] = await c.execute(
      'SELECT id, balance, status FROM wallets WHERE user_id = ? FOR UPDATE',
      [req.auth.sub],
    );
    if (!wallet || wallet.status !== 'active') {
      await c.rollback();
      return res.status(403).json({ message: 'Ví hiện không khả dụng để rút tiền.' });
    }
    const balanceBefore = Number(wallet.balance || 0);
    if (balanceBefore < amount) {
      await c.rollback();
      return res.status(400).json({ message: 'Số dư ví không đủ để thực hiện yêu cầu rút tiền.' });
    }
    const balanceAfter = balanceBefore - amount;
    await c.execute('UPDATE wallets SET balance = ? WHERE id = ?', [balanceAfter, wallet.id]);
    const [txnResult] = await c.execute(
      `INSERT INTO wallet_transactions
        (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, status)
       VALUES (?, 'withdraw', ?, ?, ?, ?, 'admin', 'pending')`,
      [
        wallet.id,
        amount,
        balanceBefore,
        balanceAfter,
        `Yêu cầu rút tiền về ${bank.bank_name} - ${bank.account_number}`,
      ],
    );
    const [reqResult] = await c.execute(
      `INSERT INTO withdrawal_requests
        (user_id, wallet_id, wallet_transaction_id, bank_name, account_number, account_holder, amount, status)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'pending')`,
      [
        req.auth.sub,
        wallet.id,
        txnResult.insertId,
        bank.bank_name,
        bank.account_number,
        bank.account_holder,
        amount,
      ],
    );
    await c.commit();
    await createNotification({
      userId: req.auth.sub,
      type: 'wallet',
      title: `Trừ ${Number(amount).toLocaleString('vi-VN')} đ — Yêu cầu rút tiền`,
      body: `Rút về ${bank.bank_name} (${bank.account_number}). Số dư còn lại: ${Number(balanceAfter).toLocaleString('vi-VN')} đ.`,
    });
    return res.status(201).json({
      id: reqResult.insertId,
      balance: balanceAfter,
      message: 'Đã gửi yêu cầu rút tiền. Quản trị viên sẽ kiểm tra và duyệt sớm.',
    });
  } catch (err) {
    if (c) await c.rollback();
    return next(err);
  } finally {
    if (c) c.release();
  }
});

// ══════════════════════════════════════════════════════════════════════════════
// GET /api/wallet/coins & POST /api/wallet/coins/redeem - Xu thưởng (10.000đ = 1 xu)
// ══════════════════════════════════════════════════════════════════════════════
router.get('/coins', requireAuth, async (req, res) => {
  try {
    const data = await getCoinSummary(req.auth.sub);
    return res.json(data);
  } catch (err) {
    console.error('Get coins error:', err);
    return res.status(500).json({ message: 'Không thể tải thông tin xu thưởng.' });
  }
});

router.post('/coins/redeem', requireAuth, async (req, res) => {
  try {
    const result = await redeemCoinsToWallet(req.auth.sub, req.body?.coins);
    return res.json(result);
  } catch (err) {
    if (err.status) return res.status(err.status).json({ message: err.message });
    console.error('Redeem coins error:', err);
    return res.status(500).json({ message: 'Không thể quy đổi xu lúc này.' });
  }
});

module.exports = router;
