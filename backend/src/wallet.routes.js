const express = require('express');
const router = express.Router();
const crypto = require('crypto');
const querystring = require('querystring');
const { requireAuth } = require('./middleware/require-auth');
const db = require('./db');
const { ensureWithdrawalTables } = require('./services/withdrawals');

// ══════════════════════════════════════════════════════════════════════════════
// VNPAY CONFIG
// ══════════════════════════════════════════════════════════════════════════════
const VNPAY_TMN_CODE = process.env.VNPAY_TMN_CODE || 'NCXQSKDA';
const VNPAY_HASH_SECRET = process.env.VNPAY_HASH_SECRET || '3JZUEQJSDQTNQE1I0S2XUKH4WHWNE8L8';
const VNPAY_BASE_URL = process.env.VNPAY_BASE_URL || 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html';
const VNPAY_RETURN_URL = process.env.VNPAY_RETURN_URL || 'http://localhost:5000/api/wallet/vnpay-callback';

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
// POST /api/wallet/deposit - Tạo link nạp tiền VNPay
// ══════════════════════════════════════════════════════════════════════════════
router.post('/deposit', requireAuth, async (req, res) => {
  try {
    const userId = req.auth.sub;
    const { amount } = req.body;

    if (!amount || amount < 10000 || amount > 500000000) {
      return res.status(400).json({ error: 'Số tiền không hợp lệ (10,000đ - 500,000,000đ)' });
    }

    // Lấy wallet
    const [wallets] = await db.query('SELECT id FROM wallets WHERE user_id = ?', [userId]);
    if (wallets.length === 0) {
      return res.status(404).json({ error: 'Không tìm thấy ví' });
    }

    const walletId = wallets[0].id;

    // Tạo transaction ref
    const txnRef = `SM${Date.now()}${userId}`;
    const createDate = new Date().toISOString().replace(/[-:TZ.]/g, '').slice(0, 14);

    // Lưu VNPay transaction
    await db.query(
      `INSERT INTO vnpay_transactions 
       (user_id, txn_ref, amount, order_info, status) 
       VALUES (?, ?, ?, ?, 'pending')`,
      [userId, txnRef, amount, `Nạp tiền vào ví ShipMatch - ${amount.toLocaleString('vi-VN')}đ`]
    );

    // Tạo VNPay params
    const vnpParams = {
      vnp_Version: '2.1.0',
      vnp_Command: 'pay',
      vnp_TmnCode: VNPAY_TMN_CODE,
      vnp_Amount: amount * 100, // VNPay yêu cầu số tiền * 100
      vnp_CreateDate: createDate,
      vnp_CurrCode: 'VND',
      vnp_IpAddr: req.ip || '127.0.0.1',
      vnp_Locale: 'vn',
      vnp_OrderInfo: `Nap tien vi ShipMatch ${amount}`,
      vnp_OrderType: 'other',
      vnp_ReturnUrl: VNPAY_RETURN_URL,
      vnp_TxnRef: txnRef,
    };

    // Tạo secure hash
    vnpParams.vnp_SecureHash = createVNPaySecureHash(vnpParams);

    // Tạo payment URL
    const paymentUrl = `${VNPAY_BASE_URL}?${querystring.stringify(vnpParams)}`;

    res.json({
      paymentUrl,
      txnRef,
      amount,
    });
  } catch (err) {
    console.error('Create deposit error:', err);
    res.status(500).json({ error: 'Lỗi khi tạo yêu cầu nạp tiền' });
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
      !/^[0-9A-Za-z-]{6,30}$/.test(accountNumber) ||
      accountHolder.length < 2 || accountHolder.length > 120) {
    return res.status(400).json({ message: 'Vui lòng nhập đầy đủ tên ngân hàng, số tài khoản (6-30 ký tự) và tên chủ tài khoản.' });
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

module.exports = router;
