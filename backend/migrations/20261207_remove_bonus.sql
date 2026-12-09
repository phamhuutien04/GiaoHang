-- Remove bonus transactions and reset wallet balances to 0
USE ghdnt;

-- Xóa giao dịch bonus
DELETE FROM wallet_transactions WHERE transaction_type = 'bonus';

-- Reset tất cả ví về 0đ
UPDATE wallets SET balance = 0.00;

-- Xóa phần INSERT bonus trong migration cũ (comment)
-- Từ giờ ví mới tạo sẽ bắt đầu = 0đ
-- User phải nạp tiền qua VNPay để có số dư
