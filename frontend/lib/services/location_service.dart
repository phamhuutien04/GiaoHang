import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class LocationOption {
  const LocationOption({required this.code, required this.name});

  final int code;
  final String name;

  factory LocationOption.fromJson(Map<String, dynamic> json) => LocationOption(
        code: json['code'] as int,
        name: json['name'] as String,
      );
}

class LocationService {
  Future<List<LocationOption>> provinces() => _load('/locations/provinces');

  Future<List<LocationOption>> wards(int provinceCode) =>
      _load('/locations/provinces/$provinceCode/wards');

  Future<List<LocationOption>> _load(String path) async {
    try {
      final response = await http
          .get(
            Uri.parse('${AuthService.apiBaseUrl}$path'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 15));
      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded is Map<String, dynamic>
            ? decoded['message'] as String?
            : null;
        throw AuthException(message ?? 'Không tải được dữ liệu địa chỉ.');
      }
      if (decoded is! List) {
        throw const AuthException('Dữ liệu địa chỉ từ máy chủ không hợp lệ.');
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(LocationOption.fromJson)
          .toList(growable: false);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không tải được danh sách địa chỉ. Vui lòng thử lại.');
    }
  }
}
