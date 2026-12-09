-- ShipMatch AI - Database Setup Script
-- Chạy: source setup-db.sql; trong MySQL console

-- 1. Tạo/chọn database Laragon dùng trong backend/.env
CREATE DATABASE IF NOT EXISTS ghdnt CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ghdnt;

-- 2. Import schema (thay đổi đường dẫn nếu cần)
source schema.sql;

-- 3. Xác nhận setup thành công
SELECT '✅ Database setup complete!' AS status;

-- 4. Hiển thị số lượng bảng
SELECT COUNT(*) AS table_count FROM information_schema.tables WHERE table_schema = 'ghdnt';

-- 5. Hiển thị số lượng users test
SELECT COUNT(*) AS test_users FROM users WHERE email LIKE '%@shipmatch.local';

-- 6. Liệt kê các tài khoản test
SELECT '--- TEST ACCOUNTS ---' AS info;
SELECT email, role, status FROM users WHERE email LIKE '%@shipmatch.local';

-- 7. Hiển thị tất cả bảng
SELECT '--- ALL TABLES ---' AS info;
SHOW TABLES;
