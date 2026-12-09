// Dữ liệu Quận/Huyện và Phường/Xã của Bình Dương
class BinhDuongData {
  static const Map<String, List<String>> districts = {
    'Thành phố Thủ Dầu Một': [
      'Phường Hiệp Thành',
      'Phường Phú Hòa',
      'Phường Phú Lợi',
      'Phường Phú Cường',
      'Phường Phú Thọ',
      'Phường Phú Tân',
      'Phường Chánh Nghĩa',
      'Phường Định Hoà',
      'Phường Hoà Phú',
      'Phường Phú Mỹ',
      'Phường Tân An',
      'Phường Hiệp An',
      'Phường Tương Bình Hiệp',
      'Phường Chánh Mỹ',
    ],
    'Thành phố Dĩ An': [
      'Phường Dĩ An',
      'Phường Tân Bình',
      'Phường Tân Đông Hiệp',
      'Phường Bình An',
      'Phường Bình Thắng',
      'Phường Đông Hòa',
      'Phường An Bình',
    ],
    'Thành phố Thuận An': [
      'Phường An Thạnh',
      'Phường Lái Thiêu',
      'Phường Bình Chuẩn',
      'Phường Thuận Giao',
      'Phường An Phú',
      'Phường Hưng Định',
      'Phường Vĩnh Phú',
      'Phường Bình Nhâm',
      'Phường Bình Hòa',
    ],
    'Thị xã Tân Uyên': [
      'Phường Uyên Hưng',
      'Phường Tân Phước Khánh',
      'Phường Vĩnh Tân',
      'Phường Hội Nghĩa',
      'Phường Tân Hiệp',
      'Phường Khánh Bình',
      'Phường Phú Chánh',
      'Phường Bạch Đằng',
      'Phường Tân Vĩnh Hiệp',
      'Phường Thạnh Phước',
      'Phường Thạnh Hội',
      'Xã Thường Tân',
    ],
    'Thị xã Bến Cát': [
      'Phường Mỹ Phước',
      'Phường Chánh Phú Hòa',
      'Phường Hòa Lợi',
      'Phường Tân Định',
      'Phường Phú An',
      'Xã An Điền',
      'Xã An Tây',
    ],
    'Huyện Bàu Bàng': [
      'Thị trấn Lai Uyên',
      'Xã Tân Hưng',
      'Xã Long Nguyên',
      'Xã Hưng Hòa',
      'Xã Lai Hưng',
      'Xã Trừ Văn Thố',
    ],
    'Huyện Dầu Tiếng': [
      'Thị trấn Dầu Tiếng',
      'Xã Minh Hoà',
      'Xã Minh Thạnh',
      'Xã Minh Tân',
      'Xã Định An',
      'Xã Long Hoà',
      'Xã Định Thành',
      'Xã Định Hiệp',
      'Xã An Lập',
      'Xã Long Tân',
    ],
    'Huyện Bắc Tân Uyên': [
      'Thị trấn Tân Bình',
      'Xã Tân Lập',
      'Xã Tân Định',
      'Xã Bình Mỹ',
      'Xã Tân Bình',
      'Xã Tân Thành',
      'Xã Đất Cuốc',
      'Xã Hiếu Liêm',
      'Xã Lạc An',
      'Xã Tân Mỹ',
    ],
    'Huyện Phú Giáo': [
      'Thị trấn Phước Vĩnh',
      'Xã An Linh',
      'Xã Phước Sang',
      'Xã An Thái',
      'Xã An Long',
      'Xã An Bình',
      'Xã Tân Hiệp',
      'Xã Tam Lập',
      'Xã Tân Long',
      'Xã Vĩnh Hòa',
    ],
  };

  static List<String> getDistrictNames() {
    return districts.keys.toList()..sort();
  }

  static List<String> getWards(String district) {
    return districts[district] ?? [];
  }

  static String formatAddress(String houseNumber, String ward, String district) {
    return '$houseNumber, $ward, $district, Bình Dương';
  }
}
