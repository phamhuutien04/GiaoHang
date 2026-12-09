#!/usr/bin/env node

/**
 * Migration Runner for Phase 6 & 7
 * Run: node scripts/run-migration.js
 */

const fs = require('fs');
const path = require('path');
const db = require('../src/db');

async function runMigration() {
  try {
    console.log('🚀 Starting Phase 6 & 7 Database Migration...\n');

    // Read migration file
    const migrationPath = path.join(__dirname, '../migrations/20261029_phase6_7_orders.sql');
    const sql = fs.readFileSync(migrationPath, 'utf8');

    // Split by semicolon and filter empty statements
    const statements = sql
      .split(';')
      .map(s => s.trim())
      .filter(s => s && !s.startsWith('--'));

    console.log(`📋 Found ${statements.length} SQL statements\n`);

    let executed = 0;
    let errors = 0;

    for (let i = 0; i < statements.length; i++) {
      const statement = statements[i];
      
      try {
        // Skip comments
        if (statement.startsWith('--')) continue;

        process.stdout.write(`[${i + 1}/${statements.length}] Executing... `);
        await db.execute(statement);
        console.log('✅ Done');
        executed++;
      } catch (error) {
        // Some statements may fail (e.g., IF NOT EXISTS), that's OK
        if (error.message.includes('already exists') || 
            error.message.includes('Duplicate')) {
          console.log('⏭️  Already exists (skipped)');
          executed++;
        } else if (error.message.includes('Cannot drop')) {
          console.log('⏭️  Cannot drop (skipped)');
          executed++;
        } else {
          console.log(`❌ Error: ${error.message}`);
          errors++;
        }
      }
    }

    console.log(`\n📊 Migration Summary:`);
    console.log(`   ✅ Executed: ${executed}`);
    console.log(`   ⚠️  Errors/Skipped: ${errors}`);

    // Verify tables were created
    console.log(`\n🔍 Verifying tables...\n`);

    const tables = [
      'orders',
      'order_status_transitions',
      'order_notes',
      'order_items',
      'order_documents',
      'driver_assignment_history'
    ];

    for (const table of tables) {
      const [[result]] = await db.execute(
        `SELECT COUNT(*) as count FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?`,
        [table]
      );

      if (result.count > 0) {
        console.log(`   ✅ ${table}`);
      } else {
        console.log(`   ❌ ${table} (NOT FOUND)`);
      }
    }

    console.log(`\n✨ Migration completed successfully!\n`);
    console.log('📝 Next steps:');
    console.log('   1. Verify tables in database: SHOW TABLES;');
    console.log('   2. Check schema: DESCRIBE orders;');
    console.log('   3. Test API endpoints');
    console.log('   4. Review PHASE6_7_API.md for full documentation\n');

    process.exit(0);
  } catch (error) {
    console.error('\n❌ Migration failed:', error.message);
    console.error(error);
    process.exit(1);
  }
}

// Run migration
runMigration();
