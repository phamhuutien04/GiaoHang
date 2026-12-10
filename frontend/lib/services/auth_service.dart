import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthException implements Exception {
  const AuthException(this.message, {this.code});
  final String? code;
  final String message;
  @override
  String toString() => message;
}

class AuthService {
  // For Android emulator use 10.0.2.2. Flutter Web local uses 127.0.0.1.
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:3000/api',  // ✅ Fixed for Flutter Web on Chrome
  );
  static const _storage = FlutterSecureStorage();
  static String? _sessionTokenFallback;

  Future<Map<String, dynamic>> _post(
      String path, Map<String, dynamic> data) async {
    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$apiBaseUrl$path'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const AuthException('Không thể kết nối máy chủ. Vui lòng thử lại.');
    }
    final body = _decodeBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(body['message'] as String? ?? 'Yêu cầu thất bại.', code: body['code'] as String?);
    }
    final token = body['token'];
    if (token is String && token.isNotEmpty) {
      // A storage/plugin failure in Flutter Web must not cancel a valid login
      // before the caller can navigate to the dashboard.
      try {
        await _storage
            .write(key: 'access_token', value: token)
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        _sessionTokenFallback = token;
      }
    }
    return body;
  }

  Future<Map<String, dynamic>> beginLogin({
    required String email,
    required String password,
  }) => _post('/auth/login', {'email': email.trim(), 'password': password});

  Future<Map<String, dynamic>> verifyLogin({
    required String challenge,
    required String otpCode,
  }) async => (await _post('/auth/login/2fa', {
        'challenge': challenge,
        'otpCode': otpCode,
      }))['user'] as Map<String, dynamic>;

  Future<Map<String, dynamic>> authenticatorStatus() => _request('GET', '/auth/2fa');

  Future<Map<String, dynamic>> changeAuthenticator(String action, Map<String, String> data) =>
      _request('POST', '/auth/2fa/$action', data: data);

  Future<Map<String, dynamic>> changeAdminPassword({
    required String currentPassword,
    required String newPassword,
    String? otpCode,
  }) =>
      _request('POST', '/auth/change-password', data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        if (otpCode != null) 'otpCode': otpCode,
      });

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    String role = 'customer',
    String? businessName,
    String? taxCode,
    String? shopAddress,
    String? shopCategory,
  }) async =>
      (await _post('/auth/register', {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
        'phone': phone.trim(),
        'role': role,
        if (businessName != null && businessName.trim().isNotEmpty)
          'businessName': businessName.trim(),
        if (taxCode != null && taxCode.trim().isNotEmpty)
          'taxCode': taxCode.trim(),
        if (shopAddress != null && shopAddress.trim().isNotEmpty)
          'shopAddress': shopAddress.trim(),
        if (shopCategory != null && shopCategory.trim().isNotEmpty)
          'shopCategory': shopCategory.trim(),
      }))['user'] as Map<String, dynamic>;

  Future<Map<String, dynamic>> currentUser() async {
    final token = await readToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Phiên đăng nhập đã kết thúc.');
    }
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/auth/me'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token'
        },
      ).timeout(const Duration(seconds: 15));
      final body = _decodeBody(response.body);
      if (response.statusCode != 200) {
        await logout();
        throw AuthException(
            body['message'] as String? ?? 'Phiên đăng nhập hết hạn.');
      }
      return body['user'] as Map<String, dynamic>;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không thể tải thông tin tài khoản.');
    }
  }

  Future<Map<String, dynamic>> updateProfile({
    required String fullName,
    required String phone,
    required String addressLine,
    required String ward,
    required String city,
    required String note,
  }) async {
    final token = await readToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Phiên đăng nhập đã kết thúc.');
    }
    try {
      final response = await http
          .patch(
            Uri.parse('$apiBaseUrl/auth/profile'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'fullName': fullName.trim(),
              'phone': phone.trim(),
              'addressLine': addressLine.trim(),
              'ward': ward.trim(),
              'city': city.trim(),
              'note': note.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));
      final body = _decodeBody(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(
            body['message'] as String? ?? 'Không thể cập nhật hồ sơ.');
      }
      return body['user'] as Map<String, dynamic>;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không thể kết nối máy chủ để cập nhật hồ sơ.');
    }
  }

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, dynamic>? data}) async {
    final token = await readToken();
    if (token == null || token.isEmpty)
      throw const AuthException('Phiên đăng nhập đã kết thúc.');
    try {
      final uri = Uri.parse('$apiBaseUrl$path');
      final headers = {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token'
      };
      late http.Response response;
      if (method == 'GET')
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 25));
      else if (method == 'POST')
        response = await http
            .post(uri, headers: headers, body: jsonEncode(data ?? {}))
            .timeout(const Duration(seconds: 25));
      else if (method == 'PATCH')
        response = await http
            .patch(uri, headers: headers, body: jsonEncode(data ?? {}))
            .timeout(const Duration(seconds: 25));
      else
        response = await http
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 25));
      final body = _decodeBody(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300)
        throw AuthException(body['message'] as String? ?? 'Yêu cầu thất bại.');
      return body;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không thể kết nối máy chủ.');
    }
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    try {
      final response = await http
          .post(Uri.parse('$apiBaseUrl/auth/forgot-password'),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json'
              },
              body: jsonEncode({'email': email.trim()}))
          .timeout(const Duration(seconds: 15));
      final body = _decodeBody(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300)
        throw AuthException(
            body['message'] as String? ?? 'Không thể gửi yêu cầu.');
      return body;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không thể kết nối máy chủ.');
    }
  }

  Future<void> changePassword(
          String currentPassword, String newPassword) async =>
      _request('POST', '/auth/change-password', data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword
      });
  Future<void> resetPassword(String token, String newPassword) async {
    try {
      final response = await http
          .post(Uri.parse('$apiBaseUrl/auth/reset-password'),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json'
              },
              body: jsonEncode(
                  {'token': token.trim(), 'newPassword': newPassword}))
          .timeout(const Duration(seconds: 15));
      final body = _decodeBody(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300)
        throw AuthException(
            body['message'] as String? ?? 'Không thể đặt lại mật khẩu.');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('Không thể kết nối máy chủ.');
    }
  }

  Future<List<dynamic>> addresses() async =>
      (await _request('GET', '/addresses'))['addresses'] as List<dynamic>;
  Future<void> addAddress(Map<String, dynamic> address) async {
    await _request('POST', '/addresses', data: address);
  }

  Future<void> updateAddress(int id, Map<String, dynamic> address) async {
    await _request('PATCH', '/addresses/$id', data: address);
  }

  Future<void> deleteAddress(int id) async {
    await _request('DELETE', '/addresses/$id');
  }

  Future<void> setDefaultAddress(int id) async {
    await _request('PATCH', '/addresses/$id/default');
  }

  Future<void> applyAsDriver(Map<String, dynamic> application) async {
    await _request('POST', '/driver/applications', data: application);
  }

  Future<Map<String, dynamic>> myDriverApplication() async =>
      _request('GET', '/driver/application');
  Future<Map<String, dynamic>> driverProfile() async =>
      (await _request('GET', '/driver/profile'))['profile']
          as Map<String, dynamic>;
  Future<List<dynamic>> driverVehicles() async =>
      (await _request('GET', '/driver/vehicles'))['vehicles'] as List<dynamic>;
  Future<List<dynamic>> driverActivity() async =>
      (await _request('GET', '/driver/activity'))['orders'] as List<dynamic>;
  Future<void> registerVehicle(Map<String, dynamic> vehicle) async {
    await _request('POST', '/driver/vehicles', data: vehicle);
  }

  Future<void> updateVehicle(int id, Map<String, dynamic> vehicle) async {
    await _request('PATCH', '/driver/vehicles/$id', data: vehicle);
  }

  Future<void> setDriverAvailability(bool available) async {
    await _request('PATCH', '/driver/availability',
        data: {'available': available});
  }

  Future<void> updateDriverLocation(
      double latitude, double longitude, double accuracyMeters) async {
    await _request('PATCH', '/driver/location', data: {
      'latitude': latitude,
      'longitude': longitude,
      'accuracyMeters': accuracyMeters,
    });
  }

  Future<List<dynamic>> driverOffers() async =>
      (await _request('GET', '/driver/offers'))['offers'] as List<dynamic>;

  Future<void> acceptDriverOffer(int orderId) async {
    await _request('POST', '/driver/offers/$orderId/accept');
  }

  Future<void> rejectDriverOffer(int orderId, String reason) async {
    await _request('POST', '/driver/offers/$orderId/reject',
        data: {'reason': reason});
  }

  Future<void> cancelDriverOrder(int orderId, String reason) async {
    await _request('POST', '/driver/orders/$orderId/cancel',
        data: {'reason': reason});
  }

  Future<Map<String, dynamic>> submitOrderReview({
    required int orderId,
    required int rating,
    String? comment,
  }) async =>
      _request('POST', '/orders/$orderId/review', data: {
        'rating': rating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      });

  Future<void> cancelCustomerOrder(int orderId, String reason) async {
    await _request('PATCH', '/orders/$orderId/cancel',
        data: {'reason': reason});
  }

  static String? resolveMediaUrl(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final apiUri = Uri.parse(apiBaseUrl);
    final origin =
        '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}';
    if (trimmed.startsWith('/')) return '$origin$trimmed';
    return '$origin/$trimmed';
  }

  Future<Map<String, dynamic>> advanceDriverOrder(
    int orderId, {
    String? proofImageBase64,
    String? note,
  }) async {
    final payload = <String, dynamic>{};
    if (proofImageBase64 != null && proofImageBase64.isNotEmpty) {
      payload['proofImageBase64'] = proofImageBase64;
    }
    if (note != null && note.trim().isNotEmpty) {
      payload['note'] = note.trim();
    }
    return _request(
      'POST',
      '/driver/orders/$orderId/status',
      data: payload.isEmpty ? null : payload,
    );
  }

  Future<List<dynamic>> walletBankAccounts() async =>
      (await _request('GET', '/wallet/bank-accounts'))['accounts']
          as List<dynamic>;

  Future<Map<String, dynamic>> addWalletBankAccount({
    required String bankName,
    required String accountNumber,
    required String accountHolder,
  }) async =>
      _request('POST', '/wallet/bank-accounts', data: {
        'bankName': bankName.trim(),
        'accountNumber': accountNumber.trim(),
        'accountHolder': accountHolder.trim(),
      });

  Future<void> deleteWalletBankAccount(int id) async {
    await _request('DELETE', '/wallet/bank-accounts/$id');
  }

  Future<List<dynamic>> walletWithdrawals() async =>
      (await _request('GET', '/wallet/withdrawals'))['withdrawals']
          as List<dynamic>;

  Future<Map<String, dynamic>> requestWalletWithdrawal({
    required int bankAccountId,
    required double amount,
  }) async =>
      _request('POST', '/wallet/withdrawals', data: {
        'bankAccountId': bankAccountId,
        'amount': amount.round(),
      });

  Future<List<dynamic>> driverBankAccounts() async =>
      (await _request('GET', '/driver/bank-accounts'))['accounts']
          as List<dynamic>;

  Future<Map<String, dynamic>> addDriverBankAccount({
    required String bankName,
    required String accountNumber,
    required String accountHolder,
  }) async =>
      _request('POST', '/driver/bank-accounts', data: {
        'bankName': bankName.trim(),
        'accountNumber': accountNumber.trim(),
        'accountHolder': accountHolder.trim(),
      });

  Future<void> deleteDriverBankAccount(int id) async {
    await _request('DELETE', '/driver/bank-accounts/$id');
  }

  Future<List<dynamic>> driverWithdrawals() async =>
      (await _request('GET', '/driver/withdrawals'))['withdrawals']
          as List<dynamic>;

  Future<Map<String, dynamic>> requestDriverWithdrawal({
    required int bankAccountId,
    required double amount,
  }) async =>
      _request('POST', '/driver/withdrawals', data: {
        'bankAccountId': bankAccountId,
        'amount': amount.round(),
      });

  Future<Map<String, dynamic>> adminPricingSettings() async =>
      (await _request('GET', '/admin/settings/pricing'))['settings']
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> updateAdminPricingSettings({
    required double commissionPercent,
    double? rideCommissionPercent,
    double? shopCommissionPercent,
    required double includedWeightKg,
    required double feePerKg,
    required double volumeDivisor,
    bool applyToAllServices = true,
  }) async =>
      _request('PATCH', '/admin/settings/pricing', data: {
        'commissionPercent': commissionPercent,
        if (rideCommissionPercent != null)
          'rideCommissionPercent': rideCommissionPercent,
        if (shopCommissionPercent != null)
          'shopCommissionPercent': shopCommissionPercent,
        'includedWeightKg': includedWeightKg,
        'feePerKg': feePerKg,
        'volumeDivisor': volumeDivisor,
        'applyToAllServices': applyToAllServices,
      });

  Future<List<dynamic>> adminWithdrawals() async =>
      (await _request('GET', '/admin/withdrawals'))['withdrawals']
          as List<dynamic>;

  Future<Map<String, dynamic>> reviewAdminWithdrawal(
    int id,
    String status,
    String reviewNote,
  ) async =>
      _request('PATCH', '/admin/withdrawals/$id/review', data: {
        'status': status,
        'reviewNote': reviewNote,
      });

  Future<Map<String, dynamic>> getMySupportMessages({bool markRead = false}) =>
      _request('GET', '/support/my-messages${markRead ? '?markRead=1' : ''}');

  Future<Map<String, dynamic>> sendMySupportMessage(String message) =>
      _request('POST', '/support/my-messages', data: {'message': message});

  Future<List<dynamic>> adminSupportThreads() async =>
      (await _request('GET', '/support/admin/threads'))['threads']
          as List<dynamic>;

  Future<Map<String, dynamic>> adminSupportMessages(int userId) =>
      _request('GET', '/support/admin/threads/$userId/messages');

  Future<Map<String, dynamic>> adminReplySupport(int userId, String message) =>
      _request('POST', '/support/admin/threads/$userId/messages',
          data: {'message': message});

  Future<Map<String, dynamic>> getNotifications() =>
      _request('GET', '/notifications');

  Future<void> markNotificationRead(int id) async {
    await _request('PATCH', '/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _request('POST', '/notifications/read-all');
  }

  Future<Map<String, dynamic>> startParcelReturn(
    int orderId, {
    required String proofImageBase64,
    String? note,
  }) =>
      _request('POST', '/driver/orders/$orderId/start-return', data: {
        'proofImageBase64': proofImageBase64,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  Future<Map<String, dynamic>> reportFoodBombOrder(
    int orderId, {
    required String proofImageBase64,
    String? note,
  }) =>
      _request('POST', '/driver/orders/$orderId/report-bomb', data: {
        'proofImageBase64': proofImageBase64,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  Future<Map<String, dynamic>> registerBusiness(
          Map<String, dynamic> business) async =>
      _request('POST', '/businesses', data: business);
  Future<List<dynamic>> sessions() async =>
      (await _request('GET', '/auth/sessions'))['sessions'] as List<dynamic>;
  Future<void> logoutOtherSessions() async {
    await _request('POST', '/auth/logout-others');
  }

  Future<List<dynamic>> pendingDriverApplications() async =>
      (await _request('GET', '/admin/driver-applications'))['applications']
          as List<dynamic>;
  Future<Map<String, dynamic>> adminOverview(int days) =>
      _request('GET', '/admin/overview?days=$days');

  Future<Map<String, dynamic>> adminRecords(
    String dataset, int page, String query, String status,
  ) {
    final params = Uri(queryParameters: {
      'page': '$page', 'q': query, 'status': status,
    }).query;
    return _request('GET', '/admin/records/$dataset?$params');
  }

  Future<Map<String, dynamic>> adminRecordDetail(String dataset, Object id) =>
      _request('GET', '/admin/$dataset/${Uri.encodeComponent('$id')}');

  Future<List<dynamic>> adminUsers() async =>
      (await _request('GET', '/admin/users'))['users'] as List<dynamic>;
  Future<void> setAccountStatus(int id, String status, String reason) async {
    await _request('PATCH', '/admin/users/$id/status',
        data: {'status': status, 'reason': reason});
  }

  Future<void> reviewDriverApplication(
      int id, String status, String note) async {
    await _request('PATCH', '/admin/driver-applications/$id/review',
        data: {'status': status, 'reviewNote': note});
  }

  Future<List<dynamic>> adminVehicles() async =>
      (await _request('GET', '/admin/vehicles'))['vehicles'] as List<dynamic>;
  Future<void> reviewVehicle(int id, String status, String note) async {
    await _request('PATCH', '/admin/vehicles/$id/review',
        data: {'status': status, 'reviewNote': note});
  }

  Future<List<dynamic>> myBusinesses() async =>
      (await _request('GET', '/businesses/me'))['businesses'] as List<dynamic>;

  Future<Map<String, dynamic>> updateBusiness(
          int businessId, Map<String, dynamic> data) =>
      _request('PATCH', '/businesses/$businessId', data: data);

  Future<Map<String, dynamic>> businessOrders(int businessId) =>
      _request('GET', '/businesses/$businessId/orders');

  Future<Map<String, dynamic>> businessOrderDetail(
          int businessId, int orderId) =>
      _request('GET', '/businesses/$businessId/orders/$orderId');

  Future<Map<String, dynamic>> businessProductsDetail(int businessId) =>
      _request('GET', '/businesses/$businessId/products');

  Future<List<dynamic>> businessProducts(int businessId) async =>
      (await businessProductsDetail(businessId))['products'] as List<dynamic>;

  Future<Map<String, dynamic>> createBusinessProduct(
          int businessId, Map<String, dynamic> data) =>
      _request('POST', '/businesses/$businessId/products', data: data);

  Future<Map<String, dynamic>> updateBusinessProduct(
          int businessId, int productId, Map<String, dynamic> data) =>
      _request('PATCH', '/businesses/$businessId/products/$productId',
          data: data);

  Future<Map<String, dynamic>> deleteBusinessProduct(
          int businessId, int productId) =>
      _request('DELETE', '/businesses/$businessId/products/$productId');

  Future<List<dynamic>> marketplaceProducts({String? category}) async {
    final query = (category != null && category.isNotEmpty)
        ? '?${Uri(queryParameters: {'category': category}).query}'
        : '';
    return (await _request(
            'GET', '/businesses/marketplace/products$query'))['products']
        as List<dynamic>;
  }

  Future<List<dynamic>> adminBusinesses() async =>
      (await _request('GET', '/admin/businesses'))['businesses'] as List<dynamic>;

  Future<void> setAdminBusinessStatus(int id, String status) async {
    await _request('PATCH', '/admin/businesses/$id/status',
        data: {'status': status});
  }

  Future<List<dynamic>> deliveryServices(double weightKg) async {
    final query = Uri(queryParameters: {'weightKg': weightKg.toString()}).query;
    return (await _request('GET', '/services?$query'))['services']
        as List<dynamic>;
  }

  Future<Map<String, dynamic>> driverRoadRoute({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) => _request('POST', '/locations/route', data: {
    'start': {'latitude': startLatitude, 'longitude': startLongitude},
    'end': {'latitude': endLatitude, 'longitude': endLongitude},
  });

  Future<Map<String, dynamic>> geocodeDeliveryAddress(String address) =>
      _request('POST', '/locations/geocode', data: {'address': address});

  Future<Map<String, dynamic>> quoteDelivery(
          Map<String, dynamic> request) async =>
      _request('POST', '/services/quotes', data: request);

  Future<Map<String, dynamic>> estimateDelivery(Map<String, dynamic> request) =>
      _request('POST', '/services/estimate', data: request);

  Future<Map<String, dynamic>> adminPricing() async =>
      _request('GET', '/services/admin');

  Future<void> createDeliveryService(Map<String, dynamic> service) async {
    await _request('POST', '/services/admin/services', data: service);
  }

  Future<void> updateDeliveryService(
      int id, Map<String, dynamic> service) async {
    await _request('PATCH', '/services/admin/services/$id', data: service);
  }

  Future<void> addProhibitedGood(String name, String keyword) async {
    await _request('POST', '/services/admin/prohibited-goods',
        data: {'name': name, 'keyword': keyword});
  }

  Future<void> addDiscount(Map<String, dynamic> discount) async {
    await _request('POST', '/services/admin/discounts', data: discount);
  }

  Future<void> updateDiscount(int id, Map<String, dynamic> changes) async {
    await _request('PATCH', '/services/admin/discounts/$id', data: changes);
  }

  Future<Map<String, dynamic>> orders(
      {int page = 1, int limit = 20, String? status}) async {
    final params = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (status != null && status.isNotEmpty && status != 'all')
        'status': status,
    };
    final query = Uri(queryParameters: params).query;
    return _request('GET', '/orders?$query');
  }

  Future<Map<String, dynamic>> orderDetail(int orderId) async =>
      _request('GET', '/orders/$orderId');

  Future<List<dynamic>> orderTransitions(int orderId) async =>
      (await _request('GET', '/orders/$orderId/transitions'))['transitions']
          as List<dynamic>;

  Future<List<dynamic>> orderNotes(int orderId) async =>
      (await _request('GET', '/orders/$orderId/notes'))['notes']
          as List<dynamic>;

  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async =>
      _request('POST', '/orders', data: payload);

  // ═══════════════════════════════════════════════════════════════════════════
  // WALLET APIs
  // ═══════════════════════════════════════════════════════════════════════════
  Future<Map<String, dynamic>> getWallet() async =>
      _request('GET', '/wallet');

  Future<Map<String, dynamic>> createDeposit(
    double amount, {
    String provider = 'payos',
  }) async =>
      _request('POST', '/wallet/deposit', data: {
        'amount': amount.round(),
        'provider': provider,
      });

  Future<Map<String, dynamic>> confirmDeposit(
    String txnRef, {
    String provider = 'payos',
  }) async =>
      _request('POST', '/wallet/deposit/confirm', data: {
        'txnRef': txnRef,
        'provider': provider,
      });

  Future<Map<String, dynamic>> getCoins() async =>
      _request('GET', '/wallet/coins');

  Future<Map<String, dynamic>> redeemCoins(int coins) async =>
      _request('POST', '/wallet/coins/redeem', data: {'coins': coins});

  Future<Map<String, dynamic>> getWalletTransactions({int page = 1, int limit = 20}) async {
    final query = Uri(queryParameters: {
      'page': page.toString(),
      'limit': limit.toString(),
    }).query;
    return _request('GET', '/wallet/transactions?$query');
  }

  Map<String, dynamic> _decodeBody(String source) {
    try {
      return jsonDecode(source) as Map<String, dynamic>;
    } catch (_) {
      throw const AuthException('Máy chủ trả về dữ liệu không hợp lệ.');
    }
  }

  Future<void> logout() async {
    final token = await readToken();
    if (token != null && token.isNotEmpty) {
      try {
        await http.post(Uri.parse('$apiBaseUrl/auth/logout'), headers: {
          'Authorization': 'Bearer $token'
        }).timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    _sessionTokenFallback = null;
    try {
      await _storage.delete(key: 'access_token');
    } catch (_) {
      // The in-memory fallback is already cleared for this app session.
    }
  }

  Future<void> saveToken(String token) async {
    _sessionTokenFallback = token;
    try {
      await _storage.write(key: 'access_token', value: token);
    } catch (_) {}
  }

  Future<String> getGoogleAuthUrl({
    String? redirectOrigin,
    String mode = 'web',
    String? session,
  }) async {
    final params = <String, String>{
      'mode': mode,
      if (redirectOrigin != null && redirectOrigin.isNotEmpty)
        'redirect': redirectOrigin,
      if (session != null && session.isNotEmpty) 'session': session,
    };
    final uri = Uri.parse('$apiBaseUrl/auth/google/url')
        .replace(queryParameters: params);
    http.Response response;
    try {
      response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      throw const AuthException(
          'Không thể kết nối máy chủ để đăng nhập Google.');
    }
    final body = _decodeBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(
          (body['message'] as String?) ?? 'Không khởi tạo được đăng nhập Google.');
    }
    final url = body['authUrl']?.toString() ?? '';
    if (url.isEmpty) {
      throw const AuthException('Không nhận được đường dẫn đăng nhập Google.');
    }
    return url;
  }

  Future<Map<String, dynamic>> pollGoogleSession(String sessionId) async {
    final uri = Uri.parse('$apiBaseUrl/auth/google/session/$sessionId');
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 8));
    final body = _decodeBody(response.body);
    if (response.statusCode == 200) return body;
    throw AuthException(
        (body['message'] as String?) ?? 'Đăng nhập Google thất bại.');
  }

  Future<Map<String, dynamic>> googleLinkStatus() =>
      _request('GET', '/auth/google/link-status');

  Future<Map<String, dynamic>> unlinkGoogle() =>
      _request('DELETE', '/auth/google/link');

  Future<String> getGoogleLinkUrl({String? redirectOrigin, String? session}) async {
    final params = <String, String>{
      if (redirectOrigin != null && redirectOrigin.isNotEmpty)
        'redirect': redirectOrigin,
      if (session != null && session.isNotEmpty) 'session': session,
    };
    final path = Uri(path: '/auth/google/link-url', queryParameters: params)
        .toString();
    final body = await _request('GET', path);
    final url = body['authUrl']?.toString() ?? '';
    if (url.isEmpty) {
      throw const AuthException('Không nhận được đường dẫn liên kết Google.');
    }
    return url;
  }

  Future<String?> readToken() async {
    try {
      return await _storage.read(key: 'access_token') ?? _sessionTokenFallback;
    } catch (_) {
      return _sessionTokenFallback;
    }
  }
}
