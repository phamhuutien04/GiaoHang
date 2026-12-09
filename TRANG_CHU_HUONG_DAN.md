# Hướng Dẫn Trang Chủ - ShipMatch AI

## 📱 Tổng Quan

Trang chủ ứng dụng ShipMatch AI đã được thiết kế với các mục lựa chọn dịch vụ chính:

### 🚀 Các Dịch Vụ Chính

| Dịch vụ | Mô tả | Trạng thái |
|---------|-------|------------|
| **Đặt xe** 🚗 | Xe máy • Ô tô 4-7 chỗ | ✅ Đã tích hợp |
| **Giao hàng** 📦 | Siêu tốc & Tiết kiệm | ✅ Đã tích hợp |
| **Đồ ăn** 🍔 | Nóng hổi tận cửa | ✅ Đã tích hợp |
| **Đi chợ** 🛒 | Thực phẩm tươi mỗi ngày | ✅ Đã tích hợp |

## 🎨 Giao Diện

### Trang Chủ Khách Hàng
```
┌─────────────────────────────────┐
│  👋 Xin chào, [Tên khách hàng]  │
│  [Tài khoản hoạt động]          │
├─────────────────────────────────┤
│                                 │
│  🎯 SHIPMATCH AI                │
│  Giao hàng thông minh           │
│  Tiện lợi mọi lúc              │
│                                 │
├─────────────────────────────────┤
│  DỊCH VỤ SHIPMATCH             │
│                                 │
│  ┌────────┐  ┌────────┐        │
│  │ Đặt xe │  │Giao hàng│        │
│  └────────┘  └────────┘        │
│  ┌────────┐  ┌────────┐        │
│  │ Đồ ăn  │  │ Đi chợ │        │
│  └────────┘  └────────┘        │
│                                 │
├─────────────────────────────────┤
│  KHÔNG GIAN CỦA BẠN            │
│                                 │
│  • Tạo đơn giao hàng           │
│  • Đơn hàng & Lộ trình         │
│  • Ước tính cước                │
│                                 │
└─────────────────────────────────┘
```

## 📂 Cấu Trúc File

```
frontend/lib/screens/
├── dashboard_screen.dart        # Màn hình chính với navigation
│   ├── _CustomerHome           # Trang chủ khách hàng (đã có Service Grid)
│   ├── _ServiceCategoryGrid    # Grid 4 dịch vụ: Đặt xe, Giao hàng, Đồ ăn, Đi chợ
│   ├── _GenericHome            # Trang chủ cho admin/business
│   └── _DriverHome             # Trang chủ tài xế
├── home_screen.dart             # Standalone home screen (tham khảo)
└── order_create_screen.dart     # Màn hình tạo đơn với initialCategory
```

## 🔧 Tính Năng

### 1. Service Category Grid
- **Layout:** Grid 4 ô (2x2 mobile, 4x1 desktop)
- **Màu sắc:** Gradient riêng cho mỗi dịch vụ
- **Badge:** Hiển thị trạng thái (Nhanh 3p, Phổ biến, Ưu đãi, Mới)
- **Animation:** Glow effect & shadow khi hover

### 2. Navigation
Khi nhấn vào mỗi dịch vụ:
```dart
Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => CreateOrderScreen(
      initialCategory: 'ride',    // Đặt xe
      // 'delivery' // Giao hàng
      // 'food'     // Đồ ăn
      // 'mart'     // Đi chợ
    ),
  ),
);
```

### 3. Responsive Design
- **Mobile (<700px):** Grid 2 cột
- **Tablet/Desktop (≥700px):** Grid 4 cột
- **Adaptive spacing:** 14px gap giữa các card

## 🎯 Service Data Structure

```dart
(
  id: 'ride',                    // ID dịch vụ
  title: 'Đặt xe',              // Tiêu đề
  subtitle: 'Xe máy • Ô tô',   // Mô tả ngắn
  badge: 'Nhanh 3p',            // Badge trạng thái
  icon: Icons.directions_car_filled_rounded,
  gradient: [Color(0xFF00D4FF), Color(0xFF0077FF)],
  glowColor: AppColors.accent,
)
```

## 🚀 Cách Sử Dụng

### Đăng Nhập
1. Mở ứng dụng
2. Đăng nhập với tài khoản khách hàng:
   - **Email:** `customer@shipmatch.local`
   - **Password:** `ShipMatch123!`

### Chọn Dịch Vụ
1. Sau khi đăng nhập, bạn sẽ thấy trang chủ
2. Phần "DỊCH VỤ SHIPMATCH" hiển thị 4 mục:
   - 🚗 **Đặt xe** - Màu xanh dương
   - 📦 **Giao hàng** - Màu tím
   - 🍔 **Đồ ăn** - Màu vàng cam
   - 🛒 **Đi chợ** - Màu xanh lá
3. Nhấn vào dịch vụ → Chuyển đến màn hình tạo đơn

### Tạo Đơn Hàng
1. Chọn dịch vụ "Giao hàng"
2. Nhập thông tin:
   - Địa chỉ lấy hàng
   - Địa chỉ giao hàng
   - Mô tả hàng hóa
   - Khối lượng
3. Xem giá dự kiến
4. Xác nhận đặt đơn

## 🎨 Theme & Colors

```dart
// Đặt xe - Xanh dương
gradient: [Color(0xFF00D4FF), Color(0xFF0077FF)]

// Giao hàng - Tím
gradient: [Color(0xFF7B2FFF), Color(0xFFB347FF)]

// Đồ ăn - Vàng cam
gradient: [Color(0xFFFFB800), Color(0xFFFF6B00)]

// Đi chợ - Xanh lá
gradient: [Color(0xFF00E087), Color(0xFF00A86B)]
```

## 📸 Screenshots

### Mobile View (2 cột)
```
┌──────┐  ┌──────┐
│ Đặt  │  │ Giao │
│  xe  │  │ hàng │
└──────┘  └──────┘
┌──────┐  ┌──────┐
│  Đồ  │  │  Đi  │
│  ăn  │  │ chợ  │
└──────┘  └──────┘
```

### Desktop View (4 cột)
```
┌──────┐  ┌──────┐  ┌──────┐  ┌──────┐
│ Đặt  │  │ Giao │  │  Đồ  │  │  Đi  │
│  xe  │  │ hàng │  │  ăn  │  │ chợ  │
└──────┘  └──────┘  └──────┘  └──────┘
```

## 🔄 Luồng Hoạt Động

```
Đăng nhập → Dashboard → Chọn dịch vụ → Tạo đơn → Xác nhận → Theo dõi
```

## 💡 Tips

1. **Badge động:** Mỗi dịch vụ có badge khác nhau (Nhanh 3p, Phổ biến, Ưu đãi, Mới)
2. **Glow effect:** Card sáng lên khi hover với màu gradient
3. **Icon lớn:** Mỗi dịch vụ có icon đặc trưng dễ nhận diện
4. **Responsive:** Tự động điều chỉnh số cột theo kích thước màn hình

## 🐛 Troubleshooting

### Lỗi: Out of Memory khi chạy Flutter
```bash
flutter clean
flutter pub get
flutter run -d chrome --release
```

### Dịch vụ không hiển thị
- Kiểm tra bạn đã đăng nhập với role `customer`
- Reload lại trang với Hot Reload (R trong terminal)

### Navigation không hoạt động
- Đảm bảo `CreateOrderScreen` có parameter `initialCategory`
- Kiểm tra import đúng file

## 📝 Changelog

### v1.0.0 - Đã hoàn thành
- ✅ Trang chủ với 4 dịch vụ chính
- ✅ Service Category Grid responsive
- ✅ Navigation đến màn hình tạo đơn
- ✅ Theme & gradient cho mỗi dịch vụ
- ✅ Badge & animation effects

---

**Lưu ý:** Tất cả các dịch vụ đều dẫn đến màn hình tạo đơn với `initialCategory` tương ứng. Bạn có thể mở rộng thêm màn hình riêng cho từng dịch vụ trong tương lai.
