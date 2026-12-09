import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../services/browser_location.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/delivery_route_map.dart';
import '../../widgets/driver_search_map.dart';

class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({super.key, this.initialCategory = 'delivery'});
  final String initialCategory;

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _auth = AuthService();

  String selectedCity = 'Bình Dương';
  String selectedService = 'standard';
  String? selectedPickupDistrict;
  String? selectedPickupWard;
  String? selectedDeliveryDistrict;
  String? selectedDeliveryWard;

  final pickupNameCtrl = TextEditingController();
  final pickupAddrCtrl = TextEditingController();
  final pickupHouseNumberCtrl = TextEditingController();
  final deliveryNameCtrl = TextEditingController();
  final deliveryAddrCtrl = TextEditingController();
  final deliveryHouseNumberCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final weightCtrl = TextEditingController(text: '1.0');
  final lengthCtrl = TextEditingController(text: '20');
  final widthCtrl = TextEditingController(text: '15');
  final heightCtrl = TextEditingController(text: '10');
  final discountCtrl = TextEditingController();

  List<dynamic> _addresses = [];
  int? _pickupAddressId;
  Map<String, dynamic>? quote;
  ({int minimum, int maximum})? _estimate;
  bool _isEstimating = false;
  bool isCalculating = false;
  bool isSubmitting = false;
  bool isLocatingPickup = false;
  int _pickupSelectionVersion = 0;
  final pickupCoordinates = TextEditingController();
  final deliveryCoordinates = TextEditingController();
  String? errorMessage;

  String get _screenTitle => switch (widget.initialCategory) {
        'ride' => 'Đặt xe di chuyển',
        'food' => 'Đặt & Giao đồ ăn',
        'mart' => 'Đi chợ & Mua hộ',
        _ => 'Tạo đơn giao hàng',
      };

  String get _pickupLabel => switch (widget.initialCategory) {
        'ride' => 'ĐIỂM ĐÓN BẠN',
        'food' => 'QUÁN ĂN / ĐIỂM LẤY MÓN',
        'mart' => 'SIÊU THỊ / CỬA HÀNG',
        _ => 'ĐIỂM LẤY HÀNG (NGƯỜI GỬI)',
      };

  String get _deliveryLabel => switch (widget.initialCategory) {
        'ride' => 'ĐIỂM ĐẾN',
        'food' => 'ĐỊA CHỈ NHẬN MÓN',
        'mart' => 'ĐỊA CHỈ NHẬN HÀNG',
        _ => 'ĐIỂM TRẢ HÀNG (NGƯỜI NHẬN)',
      };

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory == 'food') {
      descCtrl.text = 'Đồ ăn / Thức uống';
    } else if (widget.initialCategory == 'ride') {
      descCtrl.text = 'Chuyến xe di chuyển';
    } else if (widget.initialCategory == 'mart') {
      descCtrl.text = 'Đơn đi chợ / Hàng tiêu dùng';
    }
    _loadAddresses();
  }

  @override
  void dispose() {
    for (final c in [
      pickupNameCtrl,
      pickupAddrCtrl,
      pickupHouseNumberCtrl,
      deliveryNameCtrl,
      deliveryAddrCtrl,
      deliveryHouseNumberCtrl,
      descCtrl,
      weightCtrl,
      lengthCtrl,
      widthCtrl,
      heightCtrl,
      discountCtrl,
      pickupCoordinates,
      deliveryCoordinates,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // Danh sách quận/huyện và phường/xã Bình Dương
  final _binhDuongDistricts = {
    'Thủ Dầu Một': [
      'Phú Hòa',
      'Phú Thọ',
      'Phú Lợi',
      'Phú Cường',
      'Phú Tân',
      'Hiệp Thành',
      'Chánh Mỹ',
      'Tương Bình Hiệp',
    ],
    'Dĩ An': [
      'Dĩ An',
      'Tân Bình',
      'Tân Đông Hiệp',
      'Bình An',
      'Bình Thắng',
      'Đông Hòa',
    ],
    'Thuận An': [
      'An Thạnh',
      'Lái Thiêu',
      'Bình Chuẩn',
      'Thuận Giao',
      'An Phú',
      'Vĩnh Phú',
    ],
    'Bến Cát': [
      'Mỹ Phước',
      'Chánh Phú Hòa',
      'An Điền',
      'An Tây',
    ],
    'Tân Uyên': [
      'Uyên Hưng',
      'Tân Phước Khánh',
      'Vĩnh Tân',
      'Hiệp Thành',
    ],
  };

  void _updatePickupAddress() {
    _pickupSelectionVersion++;
    // Once the user edits any manual address field, the saved-address ID no
    // longer represents what is shown on screen. Use the manual address and
    // coordinates for quoting instead of validating the stale saved record.
    _pickupAddressId = null;
    pickupCoordinates.clear();
    quote = null;
    final parts = <String>[];
    if (pickupHouseNumberCtrl.text.trim().isNotEmpty) {
      parts.add(pickupHouseNumberCtrl.text.trim());
    }
    if (selectedPickupWard != null) parts.add('Phường $selectedPickupWard');
    if (selectedPickupDistrict != null) parts.add(selectedPickupDistrict!);
    parts.add(selectedCity);
    
    pickupAddrCtrl.text = parts.join(', ');
  }

  void _updateDeliveryAddress() {
    deliveryCoordinates.clear();
    quote = null;
    final parts = <String>[];
    if (deliveryHouseNumberCtrl.text.trim().isNotEmpty) {
      parts.add(deliveryHouseNumberCtrl.text.trim());
    }
    if (selectedDeliveryWard != null) parts.add('Phường $selectedDeliveryWard');
    if (selectedDeliveryDistrict != null) parts.add(selectedDeliveryDistrict!);
    parts.add(selectedCity);
    
    deliveryAddrCtrl.text = parts.join(', ');
  }

  ({double latitude, double longitude})? _coordinates(String text) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final latitude = double.tryParse(parts[0].trim());
    final longitude = double.tryParse(parts[1].trim());
    if (latitude == null || !latitude.isFinite || latitude.abs() > 90 ||
        longitude == null || !longitude.isFinite || longitude.abs() > 180) {
      return null;
    }
    return (latitude: latitude, longitude: longitude);
  }

  void _setSavedPickupCoordinates(Map<String, dynamic> address) {
    _pickupSelectionVersion++;
    final point = _coordinates('${address['latitude']}, ${address['longitude']}');
    pickupCoordinates.text =
        point == null ? '' : '${point.latitude}, ${point.longitude}';
    quote = null;
  }

  Widget _coordinateField(TextEditingController controller, String label) {
    return TextFormField(
      controller: controller,
      onChanged: (_) => setState(() {
        if (controller == pickupCoordinates) {
          _pickupSelectionVersion++;
        }
        quote = null;
      }),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Có thể để trống rồi ghim trên bản đồ',
        prefixIcon: const Icon(Icons.map_outlined),
        suffixIcon: IconButton(
          tooltip: 'Chọn trên OpenStreetMap',
          icon: const Icon(Icons.add_location_alt_outlined),
          onPressed: () => _pickOnMap(controller, label),
        ),
      ),
    );
  }

  Future<void> _pickOnMap(TextEditingController controller, String label) async {
    if (controller == pickupCoordinates) _pickupSelectionVersion++;
    final point = await _showPointPicker(
        label, selectedCity, _coordinates(controller.text));
    if (!mounted || point == null) return;
    setState(() {
      if (controller == pickupCoordinates) _pickupSelectionVersion++;
      controller.text = '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';
      quote = null;
      errorMessage = null;
    });
  }

  Future<MapCoordinates?> _showPointPicker(
      String label, String city, MapCoordinates? initial) {
    final center = initial ?? switch (city) {
      'Hà Nội' => (latitude: 21.0285, longitude: 105.8542),
      'TP.HCM' => (latitude: 10.7769, longitude: 106.7009),
      _ => (latitude: 10.98, longitude: 106.70),
    };
    return showDialog<MapCoordinates>(
      context: context,
      builder: (_) => OpenStreetPointPicker(
        title: label,
        center: center,
        initialPoint: initial,
      ),
    );
  }

  Future<void> _useCurrentPickupLocation() async {
    final selectionVersion = ++_pickupSelectionVersion;
    setState(() => isLocatingPickup = true);
    try {
      final location = await getCurrentBrowserLocation();
      if (!mounted || selectionVersion != _pickupSelectionVersion) return;
      setState(() {
        pickupCoordinates.text =
            '${location['latitude']}, ${location['longitude']}';
        quote = null;
        errorMessage = null;
      });
    } catch (_) {
      if (mounted && selectionVersion == _pickupSelectionVersion) {
        setState(() => errorMessage =
            'Không lấy được GPS điểm lấy. Hãy cho phép quyền Vị trí trên Chrome.');
      }
    } finally {
      if (mounted) setState(() => isLocatingPickup = false);
    }
  }

  Future<void> _loadAddresses() async {
    final selectionVersion = _pickupSelectionVersion;
    try {
      final list = await _auth.addresses();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        if (list.isNotEmpty && selectionVersion == _pickupSelectionVersion) {
          final first = list.first as Map<String, dynamic>;
          _pickupAddressId = (first['id'] as num).toInt();
          _setSavedPickupCoordinates(first);
          pickupNameCtrl.text =
              (first['contactName'] ?? first['label'] ?? 'Người gửi').toString();
          pickupAddrCtrl.text =
              '${first['addressLine'] ?? first['address_line'] ?? ''}, ${first['city'] ?? selectedCity}';
        }
        // Điểm giao / điểm đến để trống để người dùng tự nhập
      });
    } catch (_) {
      // Fallback to manual entry if user has no saved addresses yet
    }
  }

  String _formatVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  (String, String, String, String, String, String) get _estimateInputs =>
      (selectedCity, selectedService, weightCtrl.text, lengthCtrl.text,
          widthCtrl.text, heightCtrl.text);

  Future<void> _estimatePrice() async {
    if (_isEstimating || isCalculating || isSubmitting) return;
    final inputs = _estimateInputs;
    final (city, serviceType, weightText, length, width, height) = inputs;
    setState(() {
      _isEstimating = true;
      _estimate = null;
      errorMessage = null;
    });
    try {
      final result = await _auth.estimateDelivery({
        'city': city,
        'serviceType': serviceType,
        'weightKg': double.tryParse(weightText.trim()),
        'dimensions': [
          double.tryParse(length.trim()) ?? 20,
          double.tryParse(width.trim()) ?? 15,
          double.tryParse(height.trim()) ?? 10,
        ],
      });
      if (!mounted || inputs != _estimateInputs) return;
      setState(() => _estimate = (
        minimum: (result['minimum'] as num).round(),
        maximum: (result['maximum'] as num).round(),
      ));
    } on AuthException catch (error) {
      if (mounted && inputs == _estimateInputs) {
        setState(() => errorMessage = error.message);
      }
    } finally {
      if (mounted) setState(() => _isEstimating = false);
    }
  }

  Future<void> _calculatePrice() async {
    // Validation địa chỉ (chấp nhận saved address hoặc manual input)
    if (pickupAddrCtrl.text.trim().isEmpty) {
      setState(() => errorMessage = 'Vui lòng nhập địa chỉ điểm lấy hàng.');
      return;
    }
    
    if (deliveryAddrCtrl.text.trim().isEmpty) {
      setState(() => errorMessage = 'Vui lòng nhập địa chỉ điểm giao hàng.');
      return;
    }
    
    final weight = double.tryParse(weightCtrl.text.trim());
    if (weight == null || weight <= 0) {
      setState(() => errorMessage = 'Vui lòng nhập khối lượng hợp lệ (> 0).');
      return;
    }
    if (descCtrl.text.trim().length < 2) {
      setState(() => errorMessage = 'Vui lòng nhập mô tả hàng hóa.');
      return;
    }

    if (isCalculating) return;
    final pickupAddress = pickupAddrCtrl.text.trim();
    final deliveryAddress = deliveryAddrCtrl.text.trim();
    var pickupInput = pickupCoordinates.text;
    var deliveryInput = deliveryCoordinates.text;
    final city = selectedCity;
    final serviceType = selectedService;
    bool currentSelection() =>
        pickupAddress == pickupAddrCtrl.text.trim() &&
        deliveryAddress == deliveryAddrCtrl.text.trim() &&
        pickupInput == pickupCoordinates.text &&
        deliveryInput == deliveryCoordinates.text &&
        city == selectedCity && serviceType == selectedService;
    setState(() {
      isCalculating = true;
      quote = null;
      errorMessage = null;
    });

    try {
      final pickupPoint = _coordinates(pickupInput)!;
      final deliveryPoint = _coordinates(deliveryInput)!;      final result = await _auth.quoteDelivery({
        'serviceType': serviceType,
        'city': city,
        'pickup': {
          'latitude': pickupPoint.latitude,
          'longitude': pickupPoint.longitude,
        },
        'delivery': {
          'latitude': deliveryPoint.latitude,
          'longitude': deliveryPoint.longitude,
        },
        'package': {
          'description': descCtrl.text.trim(),
          'weightKg': weight,
          'lengthCm': double.tryParse(lengthCtrl.text.trim()) ?? 20,
          'widthCm': double.tryParse(widthCtrl.text.trim()) ?? 15,
          'heightCm': double.tryParse(heightCtrl.text.trim()) ?? 10,
        },
        if (discountCtrl.text.trim().isNotEmpty)
          'discountCode': discountCtrl.text.trim(),
      });
      if (!mounted || !currentSelection()) return;
      setState(() => quote = result);
    } on AuthException catch (e) {
      if (mounted && currentSelection()) setState(() => errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => errorMessage = 'Không thể tính giá lúc này.');
      }
    } finally {
      if (mounted) setState(() => isCalculating = false);
    }
  }

  Future<void> _submitOrder() async {
    if (isSubmitting || isCalculating || _isEstimating) return;
    final hasCoordinates = _coordinates(pickupCoordinates.text) != null &&
        _coordinates(deliveryCoordinates.text) != null;
    if (quote == null && hasCoordinates) {
      await _calculatePrice();
      if (!mounted || quote == null) return;
    }
    final quoteId = quote?['quoteId'];
    setState(() {
      isSubmitting = true;
      errorMessage = null;
    });
    try {
      final result = await _auth.createOrder({
        if (quoteId != null)
          'quoteId': quoteId
        else ...{
          'addressOnly': true,
          'city': selectedCity,
          'serviceType': selectedService,
        },
        'pickupName': pickupNameCtrl.text.trim(),
        'pickupAddress': pickupAddrCtrl.text.trim(),
        'deliveryName': deliveryNameCtrl.text.trim(),
        'deliveryAddress': deliveryAddrCtrl.text.trim(),
        'package': {
          'description': descCtrl.text.trim(),
          'weightKg': double.tryParse(weightCtrl.text.trim()) ?? 1.0,
          'lengthCm': double.tryParse(lengthCtrl.text.trim()) ?? 20,
          'widthCm': double.tryParse(widthCtrl.text.trim()) ?? 15,
          'heightCm': double.tryParse(heightCtrl.text.trim()) ?? 10,
        },
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(quoteId == null
            ? 'Đã tạo đơn. Cước chưa gồm phí theo quãng đường và mã giảm giá.'
            : 'Đã tạo đơn giao hàng thành công!')),
      );
      final order = result['order'] as Map<String, dynamic>?;
      final orderId = (order?['id'] as num?)?.toInt();
      final pickupPoint = _coordinates(pickupCoordinates.text);
      if (quoteId != null && orderId != null && pickupPoint != null) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => DriverSearchMapDialog(
            orderId: orderId,
            latitude: pickupPoint.latitude,
            longitude: pickupPoint.longitude,
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (mounted) setState(() => errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => errorMessage = 'Tạo đơn chưa thành công. Thử lại.');
      }
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  String get _packageHint => switch (widget.initialCategory) {
        'ride' => 'VD: Đón tại sảnh A, cần xe 4 chỗ / xe máy...',
        'food' => 'VD: 2 Trà sữa trân châu, 1 Cơm tấm sườn bì...',
        'mart' => 'VD: 1kg thịt heo, rau xanh, sữa tươi...',
        _ => 'VD: Tài liệu, Linh kiện điện tử...',
      };

  @override
  Widget build(BuildContext context) {
    final breakdown = quote?['breakdown'] as Map<String, dynamic>?;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: AppDeco.card(radius: 12),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textSecondary, size: 17),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      _screenTitle,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              // Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Route & Addresses (Nhập trước) ─────────
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: AppDeco.card(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionTitle('1. Tuyến đường & Địa chỉ'),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<String>(
                                value: selectedCity,
                                dropdownColor: AppColors.surfaceElevated,
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Tỉnh / Thành phố',
                                  prefixIcon: Icon(Icons.map_outlined),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'Bình Dương',
                                      child: Text('Bình Dương')),
                                  DropdownMenuItem(
                                      value: 'TP.HCM', child: Text('TP.HCM')),
                                  DropdownMenuItem(
                                      value: 'Hà Nội', child: Text('Hà Nội')),
                                ],
                                onChanged: (value) {
                                  if (value == null || value == selectedCity) return;
                                  setState(() {
                                    selectedCity = value;
                                    _estimate = null;
                                    _updatePickupAddress();
                                    _updateDeliveryAddress();
                                  });
                                },
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _pickupLabel,
                                style: GoogleFonts.inter(
                                  color: AppColors.accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .8,
                                ),
                              ),
                              if (_addresses.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                DropdownButtonFormField<int>(
                                  value: _pickupAddressId,
                                  dropdownColor: AppColors.surfaceElevated,
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 13),
                                  decoration: const InputDecoration(
                                    labelText: 'Chọn nhanh điểm lấy hàng',
                                    prefixIcon:
                                        Icon(Icons.storefront_outlined),
                                  ),
                                  items: _addresses.map((raw) {
                                    final a = raw as Map<String, dynamic>;
                                    return DropdownMenuItem<int>(
                                      value: (a['id'] as num).toInt(),
                                      child: Text(
                                          '${a['label'] ?? 'Địa chỉ'} · ${a['addressLine'] ?? a['address_line'] ?? ''}'),
                                    );
                                  }).toList(),
                                  onChanged: (id) {
                                    setState(() => _pickupAddressId = id);
                                    final found = _addresses.firstWhere(
                                        (e) => (e['id'] as num).toInt() == id,
                                        orElse: () => null);
                                    if (found != null) {
                                      _setSavedPickupCoordinates(found as Map<String, dynamic>);
                                      pickupNameCtrl.text =
                                          (found['contactName'] ?? 'Người gửi')
                                              .toString();
                                      pickupAddrCtrl.text =
                                          '${found['addressLine'] ?? found['address_line'] ?? ''}, ${found['city'] ?? selectedCity}';
                                    }
                                  },
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: pickupNameCtrl,
                                onChanged: (_) => setState(() {}),
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Tên người gửi / Liên hệ',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: selectedPickupDistrict,
                                dropdownColor: AppColors.surfaceElevated,
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Quận / Huyện / Thành phố *',
                                  prefixIcon: Icon(Icons.location_city_outlined),
                                ),
                                items: _binhDuongDistricts.keys.map((district) {
                                  return DropdownMenuItem(
                                    value: district,
                                    child: Text(district),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() {
                                    selectedPickupDistrict = value;
                                    selectedPickupWard = null;
                                    _updatePickupAddress();
                                  });
                                },
                              ),
                              if (selectedPickupDistrict != null) ...[
                                const SizedBox(height: 10),
                                DropdownButtonFormField<String>(
                                  value: selectedPickupWard,
                                  dropdownColor: AppColors.surfaceElevated,
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary, fontSize: 14),
                                  decoration: const InputDecoration(
                                    labelText: 'Phường / Xã *',
                                    prefixIcon: Icon(Icons.maps_home_work_outlined),
                                  ),
                                  items: _binhDuongDistricts[selectedPickupDistrict]!
                                      .map((ward) {
                                    return DropdownMenuItem(
                                      value: ward,
                                      child: Text('Phường $ward'),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedPickupWard = value;
                                      _updatePickupAddress();
                                    });
                                  },
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: pickupHouseNumberCtrl,
                                onChanged: (_) {
                                  _updatePickupAddress();
                                  setState(() {});
                                },
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Số nhà (tên đường nếu biết)',
                                  hintText: 'VD: 123 Đại lộ Bình Dương',
                                  prefixIcon: Icon(Icons.home_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(

                                controller: pickupAddrCtrl,
                                readOnly: true,
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary, fontSize: 13),
                                decoration: const InputDecoration(
                                  labelText: 'Địa chỉ đầy đủ (tự động)',
                                  prefixIcon: Icon(Icons.my_location_rounded),
                                  filled: true,
                                  fillColor: AppColors.surfaceElevated,
                                ),
                                maxLines: 2,
                              ),
                              const SizedBox(height: 10),
                              _coordinateField(pickupCoordinates, 'Tọa độ điểm lấy hàng'),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.accent
                                        .withValues(alpha: .25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.gps_fixed_rounded,
                                        color: AppColors.accent, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Dùng GPS nếu bạn đang ở điểm lấy hàng.',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: isLocatingPickup
                                          ? null
                                          : _useCurrentPickupLocation,
                                      child: Text(isLocatingPickup
                                          ? 'Đang lấy…'
                                          : 'Dùng GPS cho điểm lấy'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                _deliveryLabel,
                                style: GoogleFonts.inter(
                                  color: AppColors.success,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .8,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: deliveryNameCtrl,
                                onChanged: (_) => setState(() {}),
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Tên người nhận *',
                                  hintText: 'Nhập tên người nhận',
                                  prefixIcon:
                                      Icon(Icons.person_pin_circle_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: selectedDeliveryDistrict,
                                dropdownColor: AppColors.surfaceElevated,
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Quận / Huyện / Thành phố *',
                                  prefixIcon: Icon(Icons.location_city_outlined),
                                ),
                                items: _binhDuongDistricts.keys.map((district) {
                                  return DropdownMenuItem(
                                    value: district,
                                    child: Text(district),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() {
                                    selectedDeliveryDistrict = value;
                                    selectedDeliveryWard = null;
                                    _updateDeliveryAddress();
                                  });
                                },
                              ),
                              if (selectedDeliveryDistrict != null) ...[
                                const SizedBox(height: 10),
                                DropdownButtonFormField<String>(
                                  value: selectedDeliveryWard,
                                  dropdownColor: AppColors.surfaceElevated,
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary, fontSize: 14),
                                  decoration: const InputDecoration(
                                    labelText: 'Phường / Xã *',
                                    prefixIcon: Icon(Icons.maps_home_work_outlined),
                                  ),
                                  items: _binhDuongDistricts[selectedDeliveryDistrict]!
                                      .map((ward) {
                                    return DropdownMenuItem(
                                      value: ward,
                                      child: Text('Phường $ward'),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedDeliveryWard = value;
                                      _updateDeliveryAddress();
                                    });
                                  },
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: deliveryHouseNumberCtrl,
                                onChanged: (_) {
                                  _updateDeliveryAddress();
                                  setState(() {});
                                },
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Số nhà (tên đường nếu biết)',
                                  hintText: 'VD: 456 Nguyễn Thị Minh Khai',
                                  prefixIcon: Icon(Icons.home_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(

                                controller: deliveryAddrCtrl,
                                readOnly: true,
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary, fontSize: 13),
                                decoration: const InputDecoration(
                                  labelText: 'Địa chỉ đầy đủ (tự động)',
                                  prefixIcon: Icon(Icons.location_on_outlined),
                                  filled: true,
                                  fillColor: AppColors.surfaceElevated,
                                ),
                                maxLines: 2,
                              ),
                              const SizedBox(height: 10),
                              _coordinateField(deliveryCoordinates, 'Tọa độ điểm giao hàng'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // ── Live Route Preview ──────────────────────
                        DeliveryRouteCard(
                          pickupTitle: pickupNameCtrl.text.trim().isEmpty
                              ? 'Người gửi'
                              : pickupNameCtrl.text.trim(),
                          pickupAddress: pickupAddrCtrl.text.trim().isEmpty
                              ? 'Vui lòng nhập điểm lấy hàng ở trên'
                              : pickupAddrCtrl.text.trim(),
                          deliveryTitle: deliveryNameCtrl.text.trim().isEmpty
                              ? 'Người nhận'
                              : deliveryNameCtrl.text.trim(),
                          deliveryAddress: deliveryAddrCtrl.text.trim().isEmpty
                              ? 'Vui lòng nhập điểm giao hàng ở trên'
                              : deliveryAddrCtrl.text.trim(),
                          status: 'searching_driver',
                          pickupLatitude: _coordinates(pickupCoordinates.text)?.latitude,
                          pickupLongitude: _coordinates(pickupCoordinates.text)?.longitude,
                          deliveryLatitude: _coordinates(deliveryCoordinates.text)?.latitude,
                          deliveryLongitude: _coordinates(deliveryCoordinates.text)?.longitude,
                        ),
                        const SizedBox(height: 18),

                        // ── Service Selection ───────────────────────
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: AppDeco.card(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionTitle('2. Chọn dịch vụ & Hàng hóa'),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ServiceChoiceCard(
                                      title: 'Tiêu chuẩn',
                                      subtitle: '24 - 48 giờ',
                                      icon: Icons.local_shipping_outlined,
                                      selected: selectedService == 'standard',
                                      onTap: () => setState(
                                          () {
                                            selectedService = 'standard';
                                            quote = null;
                                          }),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _ServiceChoiceCard(
                                      title: 'Hỏa tốc',
                                      subtitle: '4 - 6 giờ',
                                      icon: Icons.bolt_rounded,
                                      selected: selectedService == 'express',
                                      onTap: () => setState(
                                          () {
                                            selectedService = 'express';
                                            quote = null;
                                          }),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: descCtrl,
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: InputDecoration(
                                  labelText: widget.initialCategory == 'ride'
                                      ? 'Ghi chú chuyến đi'
                                      : 'Mô tả hàng hóa / món ăn',
                                  hintText: _packageHint,
                                  prefixIcon:
                                      const Icon(Icons.inventory_2_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: weightCtrl,
                                onChanged: (_) => setState(() => _estimate = null),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Khối lượng (kg)',
                                  prefixIcon: Icon(Icons.scale_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: lengthCtrl,
                                      onChanged: (_) => setState(() => _estimate = null),
                                      keyboardType: TextInputType.number,
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 13),
                                      decoration: const InputDecoration(
                                          labelText: 'Dài (cm)'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      controller: widthCtrl,
                                      onChanged: (_) => setState(() => _estimate = null),
                                      keyboardType: TextInputType.number,
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 13),
                                      decoration: const InputDecoration(
                                          labelText: 'Rộng (cm)'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      controller: heightCtrl,
                                      onChanged: (_) => setState(() => _estimate = null),
                                      keyboardType: TextInputType.number,
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 13),
                                      decoration: const InputDecoration(
                                          labelText: 'Cao (cm)'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: discountCtrl,
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary, fontSize: 14),
                                decoration: const InputDecoration(
                                  labelText: 'Mã giảm giá (nếu có)',
                                  prefixIcon:
                                      Icon(Icons.confirmation_num_outlined),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: AppColors.error.withValues(alpha: .4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline,
                                    color: AppColors.error, size: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(errorMessage!,
                                      style: GoogleFonts.inter(
                                          color: AppColors.error,
                                          fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        OutlineGlowButton(
                          label: _isEstimating
                              ? 'Đang tính cước...'
                              : 'Tính giá cước dự kiến',
                          icon: Icons.calculate_outlined,
                          onPressed: _isEstimating || isCalculating || isSubmitting
                              ? null
                              : _estimatePrice,
                        ),
                        if (_estimate case final estimate?) ...[
                          const SizedBox(height: 12),
                          _PriceRow(
                            'Cước dự kiến',
                            estimate.minimum == estimate.maximum
                                ? _formatVnd(estimate.minimum)
                                : '${_formatVnd(estimate.minimum)} – ${_formatVnd(estimate.maximum)}',
                            bold: true,
                            valueColor: AppColors.accent,
                          ),
                          const Text('Chưa gồm phí theo quãng đường và mã giảm giá.'),
                        ],
                        const SizedBox(height: 16),

                        // ── Price Breakdown & Submit ────────────────
                        if (quote != null && breakdown != null)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: AppDeco.glassCard(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Chi tiết cước phí',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    )),
                                const SizedBox(height: 14),
                                _PriceRow('Phí cơ bản',
                                    _formatVnd(breakdown['baseFee'] ?? 0)),
                                _PriceRow('Phí khoảng cách',
                                    _formatVnd(breakdown['distanceFee'] ?? 0)),
                                _PriceRow('Phí khối lượng',
                                    _formatVnd(breakdown['weightFee'] ?? 0)),
                                _PriceRow(
                                    'Phụ phí dịch vụ',
                                    _formatVnd(
                                        breakdown['serviceSurcharge'] ?? 0)),
                                if ((breakdown['bulkySurcharge'] ?? 0) > 0)
                                  _PriceRow(
                                      'Phí hàng cồng kềnh',
                                      _formatVnd(
                                          breakdown['bulkySurcharge'] ?? 0)),
                                if ((breakdown['discount'] ?? 0) > 0)
                                  _PriceRow(
                                    'Giảm giá',
                                    '-${_formatVnd(breakdown['discount'] ?? 0)}',
                                    valueColor: AppColors.success,
                                  ),
                                Divider(
                                    color:
                                        AppColors.textMuted.withValues(alpha: .2),
                                    height: 24),
                                _PriceRow(
                                  'Tổng thanh toán',
                                  _formatVnd(quote!['quotedAmount'] ?? 0),
                                  bold: true,
                                  valueColor: AppColors.accent,
                                ),
                                const SizedBox(height: 18),
                                GlowButton(
                                  label: 'Xác nhận tạo đơn giao hàng',
                                  icon: Icons.check_circle_outline_rounded,
                                  onPressed:
                                      isSubmitting ? null : _submitOrder,
                                  isLoading: isSubmitting,
                                ),
                              ],
                            ),
                          )
                        else
                          GlowButton(
                            label: 'Tạo đơn giao hàng ngay',
                            icon: Icons.send_rounded,
                            onPressed: isSubmitting ? null : _submitOrder,
                            isLoading: isSubmitting,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceChoiceCard extends StatelessWidget {
  const _ServiceChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: .14)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.accent
                  : AppColors.textMuted.withValues(alpha: .25),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon,
                  color: selected ? AppColors.accent : AppColors.textMuted,
                  size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _PriceRow extends StatelessWidget {
  const _PriceRow(this.label, this.value,
      {this.bold = false, this.valueColor});
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                fontSize: bold ? 15 : 13,
              ),
            ),
            Text(
              value,
              style: GoogleFonts.inter(
                color: valueColor ?? AppColors.textPrimary,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                fontSize: bold ? 18 : 13,
              ),
            ),
          ],
        ),
      );
}
