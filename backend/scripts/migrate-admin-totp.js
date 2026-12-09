require('dotenv').config();
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const db = require('../src/db');

async function migrate() {
  const sql = readFileSync(join(__dirname, '../migrations/20261209_admin_totp.sql'), 'utf8').replace(/^\uFEFF/, '');
  await db.query(sql);
  console.log('Admin Authenticator table is ready.');
}

migrate()
  .catch(error => {
    console.error(error.code || error.name, error.message);
    process.exitCode = 1;
  })
  .finally(() => db.end());
