require('dotenv').config();
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const db = require('../src/db');

async function migrate() {
  const sql = readFileSync(join(__dirname, '../migrations/20261208_add_user_phone.sql'), 'utf8');
  try {
    await db.query(sql);
    console.log('Added users.phone.');
  } catch (error) {
    if (error.code !== 'ER_DUP_FIELDNAME') throw error;
    console.log('users.phone already exists.');
  }
}

migrate()
  .catch((error) => {
    console.error(error.code || error.name, error.message);
    process.exitCode = 1;
  })
  .finally(() => db.end());
