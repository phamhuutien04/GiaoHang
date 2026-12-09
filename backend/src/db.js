const mysql = require('mysql2/promise');

const pool = mysql.createPool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  waitForConnections: true,
  connectionLimit: 10,
  maxIdle: 5,
  idleTimeout: 60000,
  connectTimeout: 10000,
  enableKeepAlive: true,
  keepAliveInitialDelay: 10000,
  charset: 'utf8mb4',
});

const RETRYABLE_DB_ERRORS = new Set([
  'PROTOCOL_CONNECTION_LOST',
  'ECONNRESET',
  'EPIPE',
  'ETIMEDOUT',
  'ER_CLIENT_INTERACTION_TIMEOUT',
]);

const rawExecute = pool.execute.bind(pool);
const rawQuery = pool.query.bind(pool);

pool.execute = async function executeWithRetry(sql, values) {
  try {
    return await rawExecute(sql, values);
  } catch (err) {
    if (err && RETRYABLE_DB_ERRORS.has(err.code)) {
      return rawExecute(sql, values);
    }
    throw err;
  }
};

pool.query = async function queryWithRetry(sql, values) {
  try {
    return await rawQuery(sql, values);
  } catch (err) {
    if (err && RETRYABLE_DB_ERRORS.has(err.code)) {
      return rawQuery(sql, values);
    }
    throw err;
  }
};

module.exports = pool;
