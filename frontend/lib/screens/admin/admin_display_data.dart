part of 'admin_workspace.dart';

const _sections = {
  'overview': 'Tổng quan',
  'orders': 'Đơn hàng hệ thống',
  'users': 'Tài khoản',
  'payments': 'Thanh toán',
  'wallets': 'Ví điện tử',
  'transactions': 'Giao dịch ví',
  'reviews': 'Đánh giá',
  'support': 'Tin nhắn CSKH',
  'management': 'Quản lý và xét duyệt',
  'security': 'Cài đặt bảo mật',
};
const _navigation = {
  'Cài đặt': {'security': Icons.shield_outlined},
  'Vận hành': {
    'overview': Icons.space_dashboard_outlined,
    'orders': Icons.local_shipping_outlined,
    'users': Icons.group_outlined,
    'management': Icons.fact_check_outlined,
    'support': Icons.support_agent_rounded,
    'reviews': Icons.star_border_rounded,
  },
  'Tài chính': {
    'payments': Icons.credit_card_outlined,
    'wallets': Icons.account_balance_wallet_outlined,
    'transactions': Icons.swap_horiz_rounded,
  },
};

const _descriptions = {
  'security': 'Quản lý xác thực hai bước cho tài khoản quản trị.',
  'overview': 'Theo dõi tình hình giao hàng, tài khoản và dòng tiền.',
  'orders': 'Tìm đơn hàng và kiểm tra trạng thái, địa chỉ, lịch sử giao nhận.',
  'users': 'Tra cứu thông tin và trạng thái tài khoản.',
  'management': 'Xét duyệt hồ sơ tài xế, phương tiện và xử lý tài khoản.',
  'support': 'Nhận và phản hồi tin nhắn hỗ trợ từ Khách hàng, Người bán và Shipper.',
  'reviews': 'Tra cứu điểm và nhận xét sau giao hàng.',
  'payments': 'Duyệt yêu cầu rút tiền bằng mã QR và xác nhận trạng thái đã thanh toán.',
  'wallets': 'Tra cứu số dư và trạng thái ví của người dùng.',
  'transactions': 'Đối chiếu các giao dịch làm thay đổi số dư ví.',
  'vnpay': 'Tra cứu giao dịch qua cổng thanh toán VNPay.',
};

const _fields = {
  'code': 'Mã đơn',
  'fullName': 'Họ tên',
  'customer': 'Khách hàng',
  'driver': 'Tài xế',
  'status': 'Trạng thái',
  'fee': 'Cước giao',
  'cod': 'Thu hộ',
  'amount': 'Số tiền',
  'phone': 'Điện thoại',
  'email': 'Email',
  'role': 'Vai trò',
  'balance': 'Số dư',
  'balanceBefore': 'Số dư trước',
  'balanceAfter': 'Số dư sau',
  'reference': 'Mã giao dịch',
  'method': 'Hình thức',
  'bank': 'Ngân hàng',
  'createdAt': 'Ngày tạo',
  'paidAt': 'Ngày thanh toán',
  'reviewed': 'Người được đánh giá',
  'rating': 'Điểm',
  'comment': 'Nhận xét',
  'pickupName': 'Người gửi',
  'pickupPhone': 'Điện thoại gửi',
  'pickupAddress': 'Địa chỉ lấy hàng',
  'deliveryName': 'Người nhận',
  'deliveryPhone': 'Điện thoại nhận',
  'deliveryAddress': 'Địa chỉ giao',
  'description': 'Mô tả',
  'weight': 'Khối lượng (kg)',
  'notes': 'Ghi chú',
  'deliveredAt': 'Ngày giao xong',
  'quantity': 'Số lượng',
  'label': 'Nhãn',
  'contactName': 'Người liên hệ',
  'contactPhone': 'Điện thoại',
  'addressLine': 'Địa chỉ',
  'ward': 'Phường/xã',
  'district': 'Quận/huyện',
  'city': 'Tỉnh/thành phố',
  'oldStatus': 'Trạng thái cũ',
  'newStatus': 'Trạng thái mới',
  'reason': 'Lý do',
};
const _values = {
  'pending': 'Đang chờ',
  'pending_assignment': 'Chờ phân công',
  'matching': 'Đang tìm tài xế',
  'searching_driver': 'Đang tìm tài xế',
  'driver_proposed': 'Đã đề xuất tài xế',
  'assigned': 'Đã phân công',
  'driver_accepted': 'Tài xế đã nhận',
  'pickup_in_progress': 'Đang đến lấy hàng',
  'picked_up': 'Đã lấy hàng',
  'in_transit': 'Đang giao',
  'delivery_in_progress': 'Đang giao',
  'delivered': 'Đã giao',
  'failed': 'Thất bại',
  'cancelled': 'Đã hủy',
  'completed': 'Hoàn tất',
  'success': 'Thành công',
  'active': 'Hoạt động',
  'locked': 'Đã khóa',
  'disabled': 'Đã khóa',
  'admin': 'Quản trị viên',
  'customer': 'Khách hàng',
  'driver': 'Tài xế',
  'business': 'Doanh nghiệp',
  'employee': 'Nhân viên',
};
const _tableColumns = {
  'orders': ['code', 'customer', 'driver', 'status', 'fee', 'createdAt'],
  'users': ['fullName', 'email', 'role', 'status'],
  'wallets': ['fullName', 'email', 'balance', 'status'],
  'payments': ['code', 'reference', 'amount', 'method', 'status'],
  'transactions': ['fullName', 'method', 'amount', 'balanceAfter', 'status'],
  'vnpay': ['reference', 'fullName', 'bank', 'amount', 'status'],
  'reviews': ['code', 'customer', 'reviewed', 'rating', 'comment'],
};

const _metrics = {
  'orders': 'Tổng đơn hàng',
  'users': 'Tài khoản',
  'availableDrivers': 'Tài xế sẵn sàng',
  'businesses': 'Doanh nghiệp',
  'applications': 'Hồ sơ chờ duyệt',
  'vehicles': 'Xe chờ duyệt',
  'allApplications': 'Tổng hồ sơ tài xế',
  'allVehicles': 'Tổng phương tiện',
  'payments': 'Thanh toán đơn',
  'wallets': 'Ví điện tử',
  'transactions': 'Giao dịch ví',
  'vnpay': 'Giao dịch VNPay',
  'reviews': 'Đánh giá',
  'services': 'Cấu hình giá',
  'discounts': 'Mã giảm giá',
  'prohibitedGoods': 'Hàng hạn chế',
};

List<Map<String, dynamic>> _rows(Object? data) =>
    data is List ? data.whereType<Map<String, dynamic>>().toList() : [];

String _format(Object? value, [String key = '']) {
  if (value == null) return '—';
  if (key.endsWith('At')) {
    final date = DateTime.tryParse('$value')?.toLocal();
    if (date != null) return '${date.day}/${date.month}/${date.year}';
  }

  if (const ['fee', 'cod', 'amount', 'balance', 'balanceBefore', 'balanceAfter']
      .contains(key)) {
    final n = num.tryParse('$value');
    if (n != null) {
      final digits = n.round().toString().replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (_) => '.',
          );
      return '$digits ₫';
    }
  }
  return _values[value] ?? '$value';
}
