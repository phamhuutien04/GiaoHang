# Hướng Dẫn: Ví Điện Tử + VNPay + Google OAuth

## 📋 Tổng Quan

Hệ thống bao gồm:
- ✅ **Ví điện tử** cho mỗi user
- ✅ **Nạp tiền qua VNPay** (sandbox)
- ✅ **Đăng nhập Google OAuth**
- ✅ **Lịch sử giao dịch** chi tiết

## 🗄️ Database Setup

### 1. Chạy Migration
```bash
cd backend
mysql -u root -p ghdnt < migrations/20261207_wallet_vnpay.sql
```

### 2. Kiểm Tra Tables
```sql
USE ghdnt;
SHOW TABLES;
-- Phải có: wallets, wallet_transactions, vnpay_transactions, google_auth
```

## 🔧 Backend Setup

### 1. Cài Dependencies
```bash
cd backend
npm install google-auth-library
```

### 2. Cập Nhật .env
```bash
# VNPay Sandbox
VNPAY_TMN_CODE=NCXQSKDA
VNPAY_HASH_SECRET=3JZUEQJSDQTNQE1I0S2XUKH4WHWNE8L8
VNPAY_BASE_URL=https://sandbox.vnpayment.vn/paymentv2/vpcpay.html
VNPAY_RETURN_URL=http://localhost:5000/api/wallet/vnpay-callback

# Google OAuth
GOOGLE_CLIENT_ID=943744961943-b4o5h6e0dqfn6fm7c1e7t5h3hpsqd0ni.apps.googleusercontent.com
GOOGLE_CLIENT_SECRET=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
GOOGLE_CALLBACK_URL=http://localhost:5000/api/auth/google/callback

# Frontend URL (for redirects)
FRONTEND_URL=http://localhost:57009
```

### 3. Khởi Động Server
```bash
npm start
```

## 📡 API Endpoints

### Wallet APIs

#### GET /api/wallet
Lấy thông tin ví và 10 giao dịch gần nhất
```bash
curl -H "Authorization: Bearer YOUR_TOKEN" http://localhost:5000/api/wallet
```

**Response:**
```json
{
  "walletId": 1,
  "balance": 100000.00,
  "status": "active",
  "transactions": [
    {
      "id": 1,
      "type": "deposit",
      "amount": 100000,
      "balanceBefore": 0,
      "balanceAfter": 100000,
      "description": "Nạp tiền qua VNPay",
      "status": "completed",
      "createdAt": "2026-12-07T10:30:00.000Z"
    }
  ]
}
```

#### POST /api/wallet/deposit
Tạo link nạp tiền VNPay
```bash
curl -X POST -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"amount": 50000}' \
  http://localhost:5000/api/wallet/deposit
```

**Response:**
```json
{
  "paymentUrl": "https://sandbox.vnpayment.vn/paymentv2/vpcpay.html?...",
  "txnRef": "SM1733569800000123",
  "amount": 50000
}
```

#### GET /api/wallet/transactions?page=1&limit=20
Lịch sử giao dịch phân trang

### Google OAuth APIs

#### POST /api/auth/google
Đăng nhập bằng Google ID Token
```bash
curl -X POST -H "Content-Type: application/json" \
  -d '{"idToken": "GOOGLE_ID_TOKEN"}' \
  http://localhost:5000/api/auth/google
```

**Response:**
```json
{
  "token": "eyJhbGc...",
  "tokenType": "Bearer",
  "expiresIn": "7d",
  "user": {
    "id": 1,
    "fullName": "Nguyễn Văn A",
    "email": "user@gmail.com",
    "role": "customer"
  }
}
```

#### GET /api/auth/google/url
Lấy Google OAuth URL (alternative flow)

#### GET /api/auth/google/callback
Callback từ Google (alternative flow)

## 🎯 Luồng Hoạt Động

### 1. Đăng Ký/Đăng Nhập Google
```
User click "Login with Google"
  ↓
Frontend gọi Google Sign-In
  ↓
Nhận được ID Token từ Google
  ↓
POST /api/auth/google với {idToken}
  ↓
Backend verify token với Google
  ↓
- Nếu user mới: Tạo user + wallet tự động
- Nếu user cũ: Trả về JWT token
  ↓
Frontend lưu token và redirect về dashboard
```

### 2. Nạp Tiền VNPay
```
User vào trang Wallet
  ↓
Nhập số tiền (10,000 - 500,000,000đ)
  ↓
POST /api/wallet/deposit
  ↓
Backend tạo VNPay transaction
  ↓
Trả về paymentUrl
  ↓
User redirect đến VNPay để thanh toán
  ↓
User hoàn tất thanh toán trên VNPay
  ↓
VNPay callback: GET /api/wallet/vnpay-callback
  ↓
Backend verify signature
  ↓
- Nếu success: Cập nhật wallet balance
- Nếu failed: Update status = failed
  ↓
Redirect user về /wallet với status
```

### 3. Xem Ví và Lịch Sử
```
GET /api/wallet
  ↓
Hiển thị:
- Số dư hiện tại
- 10 giao dịch gần nhất
  ↓
Nếu muốn xem thêm:
GET /api/wallet/transactions?page=2
```

## 🧪 Testing

### 1. Test Tạo Ví
```sql
-- Check wallet được tạo cho user
SELECT u.email, w.balance, w.status 
FROM users u 
JOIN wallets w ON u.id = w.user_id;
```

### 2. Test VNPay Sandbox
- Mở link payment URL nhận được từ POST /api/wallet/deposit
- Chọn ngân hàng: **NCB**
- Số thẻ: `9704198526191432198`
- Tên: `NGUYEN VAN A`
- Ngày phát hành: `07/15`
- Mật khẩu OTP: `123456`

### 3. Test Google OAuth
```javascript
// Frontend code example
const googleUser = await google.accounts.id.prompt();
const idToken = googleUser.credential;

const response = await fetch('http://localhost:5000/api/auth/google', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ idToken }),
});

const data = await response.json();
localStorage.setItem('token', data.token);
```

## 📊 Database Schema

### wallets
| Column | Type | Description |
|--------|------|-------------|
| id | BIGINT | Primary key |
| user_id | BIGINT | FK to users (UNIQUE) |
| balance | DECIMAL(12,2) | Số dư hiện tại |
| status | ENUM | active/locked/suspended |

### wallet_transactions
| Column | Type | Description |
|--------|------|-------------|
| id | BIGINT | Primary key |
| wallet_id | BIGINT | FK to wallets |
| transaction_type | ENUM | deposit/withdraw/payment/refund/bonus |
| amount | DECIMAL(12,2) | Số tiền giao dịch |
| balance_before | DECIMAL(12,2) | Số dư trước GD |
| balance_after | DECIMAL(12,2) | Số dư sau GD |
| description | VARCHAR(500) | Mô tả |
| status | ENUM | pending/completed/failed/cancelled |

### vnpay_transactions
| Column | Type | Description |
|--------|------|-------------|
| id | BIGINT | Primary key |
| user_id | BIGINT | FK to users |
| txn_ref | VARCHAR(100) | Mã giao dịch (UNIQUE) |
| amount | DECIMAL(12,2) | Số tiền |
| response_code | VARCHAR(10) | VNPay response code |
| status | ENUM | pending/success/failed/cancelled |

### google_auth
| Column | Type | Description |
|--------|------|-------------|
| id | BIGINT | Primary key |
| user_id | BIGINT | FK to users (UNIQUE) |
| google_id | VARCHAR(100) | Google user ID (UNIQUE) |
| email | VARCHAR(254) | Google email |
| name | VARCHAR(255) | Google name |
| picture | VARCHAR(500) | Avatar URL |

## 🔒 Security Notes

1. **VNPay Secure Hash**: Luôn verify signature từ VNPay callback
2. **Google ID Token**: Verify với Google servers trước khi tin tưởng
3. **JWT Token**: Lưu trong localStorage, gửi qua Authorization header
4. **Wallet Balance**: Check constraint đảm bảo không âm
5. **Transaction Atomicity**: Dùng transaction khi update balance

## ⚠️ Lưu Ý

- **VNPay Sandbox**: Chỉ dùng để test, không có tiền thật
- **Google OAuth**: Cần config OAuth consent screen nếu dùng production
- **Wallet Trigger**: Tự động tạo ví khi tạo user mới
- **Balance Check**: Luôn check balance trước khi trừ tiền

## 🚀 Next Steps

1. ✅ Tích hợp UI cho wallet trong Flutter
2. ✅ Thêm Google Sign-In button
3. ✅ Hiển thị lịch sử giao dịch
4. ⏳ Thêm thanh toán đơn hàng bằng ví
5. ⏳ Thêm rút tiền về ngân hàng
6. ⏳ Thêm khuyến mãi và bonus

## 📞 Support

Nếu gặp lỗi:
1. Check logs: `console.log` trong backend
2. Check database: `SELECT * FROM wallets WHERE user_id = ?`
3. Check VNPay response: `raw_response` column
4. Test VNPay với test cards của họ

---

**Happy Coding! 🎉**
