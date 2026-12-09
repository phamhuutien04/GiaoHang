const db = require('../db');

const EARN_VND_PER_COIN = 10000; // 10.000 đ = 1 xu
const REDEEM_VND_PER_COIN = 1000; // 1 xu = 1.000 đ quy đổi sang ví

let coinsReady = false;
async function ensureCoinTables() {
  if (coinsReady) return;
  await db.execute(`
    CREATE TABLE IF NOT EXISTS user_coins (
      id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
      user_id BIGINT UNSIGNED NOT NULL UNIQUE,
      balance INT NOT NULL DEFAULT 0,
      updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);
  await db.execute(`
    CREATE TABLE IF NOT EXISTS coin_transactions (
      id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
      user_id BIGINT UNSIGNED NOT NULL,
      type ENUM('earn', 'redeem') NOT NULL,
      coins INT NOT NULL,
      balance_after INT NOT NULL,
      description VARCHAR(255) NOT NULL,
      reference_type VARCHAR(40) NULL,
      reference_id BIGINT UNSIGNED NULL,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_coin_txns_user (user_id, created_at),
      UNIQUE KEY uq_coin_order_earn (user_id, type, reference_type, reference_id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);
  coinsReady = true;
}

async function awardCoinsForOrder(conn, { customerUserId, orderId, orderCode, totalAmount }) {
  const coins = Math.floor(Number(totalAmount || 0) / EARN_VND_PER_COIN);
  if (!customerUserId || !orderId || coins <= 0) return 0;
  await ensureCoinTables();
  const executor = conn || db;
  const [[existing]] = await executor.execute(
    "SELECT id FROM coin_transactions WHERE user_id = ? AND type = 'earn' AND reference_type = 'order' AND reference_id = ? LIMIT 1",
    [customerUserId, orderId],
  );
  if (existing) return 0;
  await executor.execute(
    'INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)',
    [customerUserId],
  );
  const [[row]] = await executor.execute(
    'SELECT id, balance FROM user_coins WHERE user_id = ? FOR UPDATE',
    [customerUserId],
  );
  const nextBalance = Number(row?.balance || 0) + coins;
  await executor.execute('UPDATE user_coins SET balance = ? WHERE user_id = ?', [nextBalance, customerUserId]);
  await executor.execute(
    `INSERT INTO coin_transactions (user_id, type, coins, balance_after, description, reference_type, reference_id)
     VALUES (?, 'earn', ?, ?, ?, 'order', ?)`,
    [customerUserId, coins, nextBalance, `Hoàn xu hoàn thành ${orderCode || '#' + orderId}`, orderId],
  );
  return coins;
}

async function getCoinSummary(userId) {
  await ensureCoinTables();
  await db.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [userId]);
  const [[row]] = await db.execute('SELECT balance FROM user_coins WHERE user_id = ? LIMIT 1', [userId]);
  const [txns] = await db.execute(
    `SELECT id, type, coins, balance_after AS balanceAfter, description, created_at AS createdAt
     FROM coin_transactions
     WHERE user_id = ?
     ORDER BY created_at DESC, id DESC
     LIMIT 20`,
    [userId],
  );
  return {
    coins: Number(row?.balance || 0),
    earnRateVnd: EARN_VND_PER_COIN,
    vndPerCoin: REDEEM_VND_PER_COIN,
    transactions: txns,
  };
}

async function redeemCoinsToWallet(userId, coinsToRedeem) {
  await ensureCoinTables();
  const amountCoins = Math.floor(Number(coinsToRedeem));
  if (!Number.isFinite(amountCoins) || amountCoins < 1) {
    throw Object.assign(new Error('Số xu quy đổi phải từ 1 xu trở lên.'), { status: 400 });
  }
  let conn;
  try {
    conn = await db.getConnection();
    await conn.beginTransaction();
    await conn.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [userId]);
    const [[coinRow]] = await conn.execute(
      'SELECT id, balance FROM user_coins WHERE user_id = ? FOR UPDATE',
      [userId],
    );
    const currentCoins = Number(coinRow?.balance || 0);
    if (currentCoins < amountCoins) {
      await conn.rollback();
      throw Object.assign(new Error(`Bạn chỉ còn ${currentCoins} xu, không đủ để quy đổi ${amountCoins} xu.`), { status: 400 });
    }
    const nextCoins = currentCoins - amountCoins;
    const vndReceived = amountCoins * REDEEM_VND_PER_COIN;

    await conn.execute('UPDATE user_coins SET balance = ? WHERE user_id = ?', [nextCoins, userId]);
    const [coinTxn] = await conn.execute(
      `INSERT INTO coin_transactions (user_id, type, coins, balance_after, description, reference_type)
       VALUES (?, 'redeem', ?, ?, ?, 'wallet')`,
      [userId, amountCoins, nextCoins, `Quy đổi ${amountCoins} xu sang ví (+${vndReceived.toLocaleString('vi-VN')} đ)`],
    );

    await conn.execute(
      "INSERT IGNORE INTO wallets (user_id, balance, status) VALUES (?, 0.00, 'active')",
      [userId],
    );
    const [[wallet]] = await conn.execute(
      'SELECT id, balance FROM wallets WHERE user_id = ? FOR UPDATE',
      [userId],
    );
    const before = Number(wallet.balance || 0);
    const after = before + vndReceived;
    await conn.execute('UPDATE wallets SET balance = ? WHERE id = ?', [after, wallet.id]);
    await conn.execute(
      `INSERT INTO wallet_transactions
        (wallet_id, transaction_type, amount, balance_before, balance_after, description, reference_type, reference_id, status)
       VALUES (?, 'deposit', ?, ?, ?, ?, 'coin_redeem', ?, 'completed')`,
      [wallet.id, vndReceived, before, after, `Quy đổi ${amountCoins} xu thưởng`, coinTxn.insertId],
    );

    await conn.commit();
    return {
      coins: nextCoins,
      redeemedCoins: amountCoins,
      vndReceived,
      walletBalance: after,
      message: `Đã quy đổi ${amountCoins} xu thành ${vndReceived.toLocaleString('vi-VN')} đ vào ví!`,
    };
  } catch (err) {
    if (conn) await conn.rollback();
    throw err;
  } finally {
    if (conn) conn.release();
  }
}

async function spendCoinsForOrder(conn, { userId, orderId, orderCode, maxDiscountVnd }) {
  await ensureCoinTables();
  const executor = conn || db;
  await executor.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [userId]);
  const [[row]] = await executor.execute(
    'SELECT id, balance FROM user_coins WHERE user_id = ? FOR UPDATE',
    [userId],
  );
  const currentCoins = Number(row?.balance || 0);
  const maxCoinsByPrice = Math.floor(Math.max(0, Number(maxDiscountVnd || 0)) / REDEEM_VND_PER_COIN);
  const coinsUsed = Math.min(currentCoins, maxCoinsByPrice);
  if (coinsUsed <= 0) return { coinsUsed: 0, discountVnd: 0 };
  const nextCoins = currentCoins - coinsUsed;
  const discountVnd = coinsUsed * REDEEM_VND_PER_COIN;
  await executor.execute('UPDATE user_coins SET balance = ? WHERE user_id = ?', [nextCoins, userId]);
  await executor.execute(
    `INSERT INTO coin_transactions (user_id, type, coins, balance_after, description, reference_type, reference_id)
     VALUES (?, 'redeem', ?, ?, ?, 'order', ?)`,
    [userId, coinsUsed, nextCoins, `Dùng ${coinsUsed} xu giảm ${discountVnd.toLocaleString('vi-VN')}đ cho ${orderCode || '#' + orderId}`, orderId],
  );
  return { coinsUsed, discountVnd };
}

async function refundCoinsForOrder(conn, { userId, orderId, orderCode }) {
  await ensureCoinTables();
  const executor = conn || db;
  const [[spent]] = await executor.execute(
    "SELECT id, coins FROM coin_transactions WHERE user_id = ? AND type = 'redeem' AND reference_type = 'order' AND reference_id = ? LIMIT 1",
    [userId, orderId],
  );
  if (!spent || Number(spent.coins) <= 0) return 0;
  const [[alreadyRefunded]] = await executor.execute(
    "SELECT id FROM coin_transactions WHERE user_id = ? AND type = 'earn' AND reference_type = 'order_cancel_refund' AND reference_id = ? LIMIT 1",
    [userId, orderId],
  );
  if (alreadyRefunded) return 0;
  const refundCoins = Number(spent.coins);
  await executor.execute('INSERT IGNORE INTO user_coins (user_id, balance) VALUES (?, 0)', [userId]);
  const [[row]] = await executor.execute(
    'SELECT id, balance FROM user_coins WHERE user_id = ? FOR UPDATE',
    [userId],
  );
  const nextCoins = Number(row?.balance || 0) + refundCoins;
  await executor.execute('UPDATE user_coins SET balance = ? WHERE user_id = ?', [nextCoins, userId]);
  await executor.execute(
    `INSERT INTO coin_transactions (user_id, type, coins, balance_after, description, reference_type, reference_id)
     VALUES (?, 'earn', ?, ?, ?, 'order_cancel_refund', ?)`,
    [userId, refundCoins, nextCoins, `Hoàn lại ${refundCoins} xu do hủy ${orderCode || '#' + orderId}`, orderId],
  );
  return refundCoins;
}

module.exports = {
  EARN_VND_PER_COIN,
  REDEEM_VND_PER_COIN,
  ensureCoinTables,
  awardCoinsForOrder,
  spendCoinsForOrder,
  refundCoinsForOrder,
  getCoinSummary,
  redeemCoinsToWallet,
};
