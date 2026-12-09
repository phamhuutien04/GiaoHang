import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../services/browser_location.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/delivery_route_map.dart';
import '../../widgets/driver_search_map.dart';
import 'order_address_picker.dart';

class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({
    super.key,
    this.initialCategory = 'delivery',
    this.businessId,
    this.initialFoodSubtotal,
    this.initialPickupName,
    this.initialPickupPhone,
    this.initialPickupAddress,
    this.initialPickupLatitude,
    this.initialPickupLongitude,
    this.initialDescription,
  });
  final String initialCategory;
  final int? businessId;
  final double? initialFoodSubtotal;
  final String? initialPickupName;
  final String? initialPickupPhone;
  final String? initialPickupAddress;
  final double? initialPickupLatitude;
  final double? initialPickupLongitude;
  final String? initialDescription;

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _auth = AuthService();

  String selectedService = 'standard';

  final pickupNameCtrl = TextEditingController();
  final pickupPhoneCtrl = TextEditingController();
  final pickupAddrCtrl = TextEditingController();
  final deliveryNameCtrl = TextEditingController();
  final deliveryPhoneCtrl = TextEditingController();
  final deliveryAddrCtrl = TextEditingController();
  Map<String, dynamic>? _accountUser;
  String _paymentMethod = 'cod';
  double? _walletBalance;
  int _availableCoins = 0;
  int _vndPerCoin = 1000;
  bool _useCoins = false;
  final descCtrl = TextEditingController();
  final weightCtrl = TextEditingController(text: '1.0');
  final lengthCtrl = TextEditingController(text: '20');
  final widthCtrl = TextEditingController(text: '15');
  final heightCtrl = TextEditingController(text: '10');
  final codCtrl = TextEditingController();
  final discountCtrl = TextEditingController();

  List<Map<String, dynamic>> _addresses = [];
  int? _pickupAddressId;
  int? _deliveryAddressId;
  Map<String, dynamic>? quote;
  ({int minimum, int maximum, int discount})? _estimate;
  bool _isEstimating = false;
  bool isCalculating = false;
  bool isSubmitting = false;
  bool isLocatingPickup = false;
  bool isLocatingDelivery = false;
  int _pickupSelectionVersion = 0;
  final pickupCoordinates = TextEditingController();
  final deliveryCoordinates = TextEditingController();
  String? errorMessage;

  bool get _isRide => widget.initialCategory == 'ride';
  bool get _isFoodOrder => widget.initialCategory == 'food';

  String get _rideVehicleLabel => 'Xe máy';

  String get _effectiveDescription {
    final raw = descCtrl.text.trim();
    if (!_isRide) return raw;
    final prefix = '[Đặt xe · $_rideVehicleLabel]';
    if (raw.isEmpty) return '$prefix Chuyến đi hành khách';
    if (raw.startsWith('[Đặt xe')) return raw;
    return '$prefix $raw';
  }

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
    if (widget.initialPickupName != null &&
        widget.initialPickupName!.trim().isNotEmpty) {
      pickupNameCtrl.text = widget.initialPickupName!.trim();
    }
    if (widget.initialPickupPhone != null &&
        widget.initialPickupPhone!.trim().isNotEmpty) {
      pickupPhoneCtrl.text = widget.initialPickupPhone!.trim();
    }
    if (widget.initialPickupAddress != null &&
        widget.initialPickupAddress!.trim().isNotEmpty) {
      pickupAddrCtrl.text = widget.initialPickupAddress!.trim();
    } else if (widget.initialCategory == 'food') {
      pickupAddrCtrl.text =
          widget.initialPickupName?.trim().isNotEmpty == true
              ? widget.initialPickupName!.trim()
              : 'Quán đối tác';
    }
    if (widget.initialPickupLatitude != null &&
        widget.initialPickupLongitude != null) {
      pickupCoordinates.text =
          '${widget.initialPickupLatitude!.toStringAsFixed(6)}, ${widget.initialPickupLongitude!.toStringAsFixed(6)}';
    }
    if (widget.initialDescription != null &&
        widget.initialDescription!.trim().isNotEmpty) {
      descCtrl.text = widget.initialDescription!.trim();
    } else if (widget.initialCategory == 'food') {
      descCtrl.text = 'Đồ ăn / Thức uống';
    } else if (widget.initialCategory == 'ride') {
      descCtrl.text = '';
    } else if (widget.initialCategory == 'mart') {
      descCtrl.text = 'Đơn đi chợ / Hàng tiêu dùng';
    }
    _loadAccountUser();
    _loadWalletBalance();
    _loadAddresses();
  }

  Future<void> _loadWalletBalance() async {
    try {
      final results = await Future.wait([
        _auth.getWallet().catchError((_) => <String, dynamic>{}),
        _auth.getCoins().catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final w = results[0];
      final c = results[1];
      setState(() {
        if (w['balance'] != null) {
          _walletBalance = (w['balance'] as num?)?.toDouble() ?? 0;
        }
        _availableCoins = (c['coins'] as num?)?.toInt() ?? 0;
        _vndPerCoin = (c['vndPerCoin'] as num?)?.toInt() ?? 1000;
      });
    } catch (_) {
      // Wallet & coins optional preview
    }
  }

  Future<void> _loadAccountUser() async {
    try {
      final user = await _auth.currentUser();
      if (!mounted) return;
      final fullName = (user['fullName'] ?? '').toString().trim();
      final phone = (user['phone'] ?? '').toString().trim();
      setState(() {
        _accountUser = user;
        if (_isFoodOrder) {
          if (deliveryNameCtrl.text.trim().isEmpty && fullName.isNotEmpty) {
            deliveryNameCtrl.text = fullName;
          }
          if (deliveryPhoneCtrl.text.trim().isEmpty && phone.isNotEmpty) {
            deliveryPhoneCtrl.text = phone;
          }
        } else {
          if (pickupNameCtrl.text.trim().isEmpty && fullName.isNotEmpty) {
            pickupNameCtrl.text = fullName;
          }
          if (pickupPhoneCtrl.text.trim().isEmpty && phone.isNotEmpty) {
            pickupPhoneCtrl.text = phone;
          }
        }
      });
    } catch (_) {
      // Optional autofill
    }
  }

  void _applyAccountInfo({required bool pickup}) {
    final user = _accountUser;
    if (user == null) return;
    final fullName = (user['fullName'] ?? '').toString().trim();
    final phone = (user['phone'] ?? '').toString().trim();
    setState(() {
      if (pickup) {
        if (fullName.isNotEmpty) pickupNameCtrl.text = fullName;
        if (phone.isNotEmpty) pickupPhoneCtrl.text = phone;
      } else {
        if (fullName.isNotEmpty) deliveryNameCtrl.text = fullName;
        if (phone.isNotEmpty) deliveryPhoneCtrl.text = phone;
      }
    });
  }

  @override
  void dispose() {
    for (final c in [
      pickupNameCtrl,
      pickupPhoneCtrl,
      pickupAddrCtrl,
      deliveryNameCtrl,
      deliveryPhoneCtrl,
      deliveryAddrCtrl,
      descCtrl,
      weightCtrl,
      lengthCtrl,
      widthCtrl,
      heightCtrl,
      codCtrl,
      discountCtrl,
      pickupCoordinates,
      deliveryCoordinates,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _savedAddressText(Map<String, dynamic> address) => [
        address['addressLine'],
        address['ward'],
        address['district'],
        address['city'],
      ]
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(', ');

  void _addressEdited({required bool pickup}) {
    setState(() {
      if (pickup) {
        _pickupSelectionVersion++;
        _pickupAddressId = null;
        pickupCoordinates.clear();
      } else {
        _deliveryAddressId = null;
        deliveryCoordinates.clear();
      }
      quote = null;
      errorMessage = null;
    });
  }

  void _applySavedAddress(Map<String, dynamic> address,
      {required bool pickup}) {
    final id = (address['id'] as num).toInt();
    final point =
        _coordinates('${address['latitude']}, ${address['longitude']}');
    final coordinateValue =
        point == null ? '' : '${point.latitude}, ${point.longitude}';
    if (pickup) {
      _pickupSelectionVersion++;
      _pickupAddressId = id;
      pickupNameCtrl.text = (address['contactName'] ?? '').toString();
      final savedPhone = (address['contactPhone'] ?? '').toString().trim();
      if (savedPhone.isNotEmpty) pickupPhoneCtrl.text = savedPhone;
      pickupAddrCtrl.text = _savedAddressText(address);
      pickupCoordinates.text = coordinateValue;
    } else {
      _deliveryAddressId = id;
      final savedName = (address['contactName'] ?? '').toString().trim();
      if (savedName.isNotEmpty) deliveryNameCtrl.text = savedName;
      final savedPhone = (address['contactPhone'] ?? '').toString().trim();
      if (savedPhone.isNotEmpty) deliveryPhoneCtrl.text = savedPhone;
      deliveryAddrCtrl.text = _savedAddressText(address);
      deliveryCoordinates.text = coordinateValue;
    }
    quote = null;
    errorMessage = null;
  }

  Widget _savedAddressField({required bool pickup}) {
    final selected = pickup ? _pickupAddressId : _deliveryAddressId;
    return DropdownButtonFormField<int>(
      key: ValueKey((pickup, selected)),
      initialValue: selected,
      isExpanded: true,
      dropdownColor: AppColors.surfaceElevated,
      decoration: InputDecoration(
        labelText: pickup
            ? (_isRide ? 'Chọn điểm đón đã lưu' : 'Chọn địa chỉ lấy đã lưu')
            : (_isRide ? 'Chọn điểm đến đã lưu' : 'Chọn địa chỉ giao đã lưu'),
        prefixIcon: const Icon(Icons.bookmark_border),
      ),
      items: [
        for (final address in _addresses)
          DropdownMenuItem(
            value: (address['id'] as num).toInt(),
            child: Text(
              '${address['label'] ?? 'Địa chỉ'} · ${_savedAddressText(address)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (id) {
        if (id == null) return;
        final address = _addresses
            .firstWhere((address) => (address['id'] as num).toInt() == id);
        setState(() => _applySavedAddress(address, pickup: pickup));
      },
    );
  }

  Future<void> _pickAddress({required bool pickup}) async {
    final controller = pickup ? pickupAddrCtrl : deliveryAddrCtrl;
    if (pickup) _pickupSelectionVersion++;
    final address = await showDialog<OrderAddress>(
      context: context,
      builder: (_) => OrderAddressPicker(
        title: pickup
            ? (_isRide ? 'Chọn địa chỉ điểm đón' : 'Chọn địa chỉ lấy hàng')
            : (_isRide ? 'Chọn địa chỉ điểm đến' : 'Chọn địa chỉ giao hàng'),
        initialStreet: controller.text.split(',').first.trim(),
      ),
    );
    if (!mounted || address == null) return;
    controller.text = address.fullAddress;
    _addressEdited(pickup: pickup);
  }

  Future<void> _searchPlace({required bool pickup}) async {
    final addrCtrl = pickup ? pickupAddrCtrl : deliveryAddrCtrl;
    final coordCtrl = pickup ? pickupCoordinates : deliveryCoordinates;
    final initial = addrCtrl.text.trim();
    final safeInitial =
        initial.startsWith('Điểm lấy GPS (') || initial.startsWith('Điểm đón GPS (')
            ? ''
            : initial;
    final place = await showDialog<PlaceSuggestion>(
      context: context,
      builder: (_) => PlaceSearchDialog(
        title: pickup
            ? (_isRide ? 'Tìm nhanh điểm đón' : 'Tìm nhanh điểm lấy hàng')
            : (_isRide ? 'Tìm nhanh điểm đến' : 'Tìm nhanh điểm giao hàng'),
        initialQuery: safeInitial,
      ),
    );
    if (!mounted || place == null) return;
    setState(() {
      if (pickup) {
        _pickupSelectionVersion++;
        _pickupAddressId = null;
      } else {
        _deliveryAddressId = null;
      }
      addrCtrl.text = place.fullAddress;
      coordCtrl.text =
          '${place.latitude.toStringAsFixed(6)}, ${place.longitude.toStringAsFixed(6)}';
      quote = null;
      errorMessage = null;
    });
  }

  Widget _addressField({required bool pickup}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextFormField(
              controller: pickup ? pickupAddrCtrl : deliveryAddrCtrl,
              onChanged: (_) => _addressEdited(pickup: pickup),
              maxLength: 255,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: pickup
                    ? (_isRide ? 'Địa chỉ điểm đón' : 'Địa chỉ lấy hàng đầy đủ')
                    : (_isRide
                        ? 'Địa chỉ điểm đến'
                        : 'Địa chỉ giao hàng đầy đủ'),
                hintText: 'Số nhà, tên đường, phường/xã, tỉnh/thành',
                prefixIcon: const Icon(Icons.location_on_outlined),
                suffixIcon: IconButton(
                  tooltip: 'Chọn tỉnh/thành và phường/xã',
                  onPressed:
                      isSubmitting ? null : () => _pickAddress(pickup: pickup),
                  icon: const Icon(Icons.list_alt_outlined,
                      color: AppColors.accent),
                ),
                helperText: 'Bấm "Tìm" để điền nhanh địa chỉ + tọa độ',
                helperMaxLines: 2,
                counterText: '',
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed:
                  isSubmitting ? null : () => _searchPlace(pickup: pickup),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: Text(
                'Tìm',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      );

  ({double latitude, double longitude})? _coordinates(String text) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    final latitude = double.tryParse(parts[0].trim());
    final longitude = double.tryParse(parts[1].trim());
    if (latitude == null ||
        !latitude.isFinite ||
        latitude.abs() > 90 ||
        longitude == null ||
        !longitude.isFinite ||
        longitude.abs() > 180) {
      return null;
    }
    return (latitude: latitude, longitude: longitude);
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
          tooltip: 'Chọn trên bản đồ',
          icon: const Icon(Icons.add_location_alt_outlined),
          onPressed: () => _pickOnMap(controller, label),
        ),
      ),
    );
  }

  Future<void> _pickOnMap(
      TextEditingController controller, String label) async {
    if (controller == pickupCoordinates) _pickupSelectionVersion++;
    final point = await _showPointPicker(label, _coordinates(controller.text));
    if (!mounted || point == null) return;
    setState(() {
      if (controller == pickupCoordinates) _pickupSelectionVersion++;
      controller.text =
          '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';
      quote = null;
      errorMessage = null;
    });
  }

  Future<MapCoordinates?> _showPointPicker(
      String label, MapCoordinates? initial) {
    final center = initial ??
        _coordinates(pickupCoordinates.text) ??
        _coordinates(deliveryCoordinates.text) ??
        (latitude: 10.98, longitude: 106.70);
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
        final latitude = location['latitude']!.toStringAsFixed(6);
        final longitude = location['longitude']!.toStringAsFixed(6);
        pickupCoordinates.text = '$latitude, $longitude';
        if (pickupAddrCtrl.text.trim().isEmpty ||
            _pickupAddressId != null ||
            pickupAddrCtrl.text.startsWith('Điểm lấy GPS (') ||
            pickupAddrCtrl.text.startsWith('Điểm đón GPS (')) {
          pickupAddrCtrl.text = _isRide
              ? 'Điểm đón GPS ($latitude, $longitude)'
              : 'Điểm lấy GPS ($latitude, $longitude)';
        }
        _pickupAddressId = null;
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

  Future<void> _useCurrentDeliveryLocation() async {
    if (isLocatingDelivery) return;
    setState(() {
      isLocatingDelivery = true;
      errorMessage = null;
    });
    try {
      final location = await getCurrentBrowserLocation();
      if (!mounted) return;
      setState(() {
        final latitude = location['latitude']!.toStringAsFixed(6);
        final longitude = location['longitude']!.toStringAsFixed(6);
        deliveryCoordinates.text = '$latitude, $longitude';
        if (deliveryAddrCtrl.text.trim().isEmpty ||
            _deliveryAddressId != null ||
            deliveryAddrCtrl.text.startsWith('Vị trí GPS (')) {
          deliveryAddrCtrl.text = 'Vị trí GPS ($latitude, $longitude)';
        }
        _deliveryAddressId = null;
        quote = null;
        errorMessage = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => errorMessage =
            'Không lấy được GPS vị trí nhận món. Hãy cho phép quyền Vị trí.');
      }
    } finally {
      if (mounted) setState(() => isLocatingDelivery = false);
    }
  }

  Future<void> _loadAddresses() async {
    final selectionVersion = _pickupSelectionVersion;
    try {
      final list = (await _auth.addresses())
          .whereType<Map<String, dynamic>>()
          .where(
            (address) =>
                address['id'] is num && _savedAddressText(address).isNotEmpty,
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        if (_isFoodOrder) {
          if (list.isNotEmpty && deliveryAddrCtrl.text.trim().isEmpty) {
            _applySavedAddress(list.first, pickup: false);
          }
        } else if (list.isNotEmpty &&
            selectionVersion == _pickupSelectionVersion &&
            pickupNameCtrl.text.trim().isEmpty) {
          _applySavedAddress(list.first, pickup: true);
        }
      });
    } catch (_) {
      // Fallback to manual entry if user has no saved addresses yet
    }
  }

  String _formatVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  (String, String, String, String, String, String) get _estimateInputs => (
        selectedService,
        weightCtrl.text,
        lengthCtrl.text,
        widthCtrl.text,
        heightCtrl.text,
        discountCtrl.text.trim(),
      );

  Future<void> _estimatePrice() async {
    if (_isEstimating || isCalculating || isSubmitting) return;
    final inputs = _estimateInputs;
    final (serviceType, weightText, length, width, height, discountCode) = inputs;
    setState(() {
      _isEstimating = true;
      _estimate = null;
      errorMessage = null;
    });
    try {
      final result = await _auth.estimateDelivery({
        'serviceType': serviceType,
        'weightKg': _isRide ? 1.0 : double.tryParse(weightText.trim()),
        if (discountCode.isNotEmpty) 'discountCode': discountCode,
        'dimensions': [
          _isRide ? 20 : (double.tryParse(length.trim()) ?? 20),
          _isRide ? 15 : (double.tryParse(width.trim()) ?? 15),
          _isRide ? 10 : (double.tryParse(height.trim()) ?? 10),
        ],
      });
      if (!mounted || inputs != _estimateInputs) return;
      setState(() => _estimate = (
            minimum: (result['minimum'] as num).round(),
            maximum: (result['maximum'] as num).round(),
            discount: (result['discount'] as num?)?.round() ?? 0,
          ));
    } on AuthException catch (error) {
      if (mounted && inputs == _estimateInputs) {
        setState(() => errorMessage = error.message);
      }
    } finally {
      if (mounted) setState(() => _isEstimating = false);
    }
  }

  bool _validateRoute() {
    final message = switch ((
      !_isFoodOrder && pickupAddrCtrl.text.trim().isEmpty,
      deliveryAddrCtrl.text.trim().isEmpty,
    )) {
      (true, _) => _isRide
          ? 'Vui lòng nhập điểm đón hoặc lấy vị trí GPS.'
          : 'Vui lòng nhập địa chỉ lấy hàng hoặc lấy vị trí GPS.',
      (_, true) => _isRide
          ? 'Vui lòng nhập điểm đến.'
          : (_isFoodOrder
              ? 'Vui lòng nhập địa chỉ nhận món hoặc dùng GPS.'
              : 'Vui lòng nhập địa chỉ giao hàng.'),
      _ => null,
    };
    if (message == null) return true;
    setState(() => errorMessage = message);
    return false;
  }

  Future<void> _calculatePrice() async {
    if (!_validateRoute()) return;

    final weight = _isRide ? 1.0 : double.tryParse(weightCtrl.text.trim());
    if (weight == null || weight <= 0) {
      setState(() => errorMessage = 'Vui lòng nhập khối lượng hợp lệ (> 0).');
      return;
    }
    if (!_isRide && descCtrl.text.trim().length < 2) {
      setState(() => errorMessage = 'Vui lòng nhập mô tả hàng hóa.');
      return;
    }

    if (isCalculating) return;
    final pickupAddress = pickupAddrCtrl.text.trim();
    final deliveryAddress = deliveryAddrCtrl.text.trim();
    final pickupInput = pickupCoordinates.text;
    final deliveryInput = deliveryCoordinates.text;
    final serviceType = selectedService;
    final discountCode = discountCtrl.text.trim();
    bool currentSelection() =>
        pickupAddress == pickupAddrCtrl.text.trim() &&
        deliveryAddress == deliveryAddrCtrl.text.trim() &&
        pickupInput == pickupCoordinates.text &&
        deliveryInput == deliveryCoordinates.text &&
        serviceType == selectedService &&
        discountCode == discountCtrl.text.trim();
    setState(() {
      isCalculating = true;
      quote = null;
      errorMessage = null;
    });

    try {
      final pickupPoint = _coordinates(pickupInput);
      final deliveryPoint = _coordinates(deliveryInput);
      final result = await _auth.quoteDelivery({
        'serviceType': serviceType,
        if (widget.businessId != null) 'businessId': widget.businessId,
        if (pickupAddress.isNotEmpty) 'pickupAddress': pickupAddress,
        if (deliveryAddress.isNotEmpty) 'deliveryAddress': deliveryAddress,
        if (pickupPoint != null)
          'pickup': {
            'latitude': pickupPoint.latitude,
            'longitude': pickupPoint.longitude,
          },
        if (deliveryPoint != null)
          'delivery': {
            'latitude': deliveryPoint.latitude,
            'longitude': deliveryPoint.longitude,
          },
        'package': {
          'description': _effectiveDescription,
          'weightKg': weight,
          'lengthCm':
              _isRide ? 20 : (double.tryParse(lengthCtrl.text.trim()) ?? 20),
          'widthCm':
              _isRide ? 15 : (double.tryParse(widthCtrl.text.trim()) ?? 15),
          'heightCm':
              _isRide ? 10 : (double.tryParse(heightCtrl.text.trim()) ?? 10),
        },
        if (discountCode.isNotEmpty) 'discountCode': discountCode,
      });
      if (!mounted || !currentSelection()) return;
      setState(() => quote = result);
    } on AuthException catch (e) {
      if (mounted && currentSelection())
        setState(() => errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => errorMessage = 'Không thể tính giá lúc này.');
      }
    } finally {
      if (mounted) setState(() => isCalculating = false);
    }
  }

  Future<void> _applyDiscountCode() async {
    final code = discountCtrl.text.trim();
    if (code.isEmpty) {
      setState(() => errorMessage = 'Vui lòng nhập mã giảm giá trước khi áp dụng.');
      return;
    }
    if (!_validateRoute()) return;
    await _calculatePrice();
    if (!mounted || quote == null) return;
    final breakdown = quote?['breakdown'] as Map<String, dynamic>?;
    final discountAmt = (breakdown?['discount'] as num?)?.toDouble() ?? 0;
    if (discountAmt > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã áp dụng mã $code (giảm ${_formatVnd(discountAmt)})',
          ),
        ),
      );
    }
  }

  Future<void> _submitOrder() async {
    if (isSubmitting || isCalculating || _isEstimating || !_validateRoute())
      return;
    final pickupPoint = _coordinates(pickupCoordinates.text);
    final deliveryPoint = _coordinates(deliveryCoordinates.text);
    final hasCoordinates = pickupPoint != null && deliveryPoint != null;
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
        if (widget.businessId != null) 'businessId': widget.businessId,
        'paymentMethod': _paymentMethod,
        if (_useCoins && _availableCoins > 0) 'useCoins': true,
        if (widget.initialFoodSubtotal != null &&
            widget.initialFoodSubtotal! > 0)
          'foodSubtotal': widget.initialFoodSubtotal!.round(),
        if (widget.initialCategory == 'delivery' &&
            (double.tryParse(codCtrl.text.trim()) ?? 0) > 0)
          'codAmount': (double.tryParse(codCtrl.text.trim()) ?? 0).round(),
        if (quoteId != null)
          'quoteId': quoteId
        else ...{
          'addressOnly': true,
          if (discountCtrl.text.trim().isNotEmpty)
            'discountCode': discountCtrl.text.trim(),
          if (pickupPoint != null)
            'pickup': {
              'latitude': pickupPoint.latitude,
              'longitude': pickupPoint.longitude,
            },
          if (deliveryPoint != null)
            'delivery': {
              'latitude': deliveryPoint.latitude,
              'longitude': deliveryPoint.longitude,
            },
          'serviceType': selectedService,
        },
        'pickupName': pickupNameCtrl.text.trim().isEmpty && _isRide
            ? 'Hành khách'
            : pickupNameCtrl.text.trim(),
        'pickupPhone': pickupPhoneCtrl.text.trim(),
        'pickupAddress': pickupAddrCtrl.text.trim(),
        'deliveryName': _isRide
            ? (pickupNameCtrl.text.trim().isEmpty
                ? 'Hành khách'
                : pickupNameCtrl.text.trim())
            : deliveryNameCtrl.text.trim(),
        'deliveryPhone': _isRide
            ? pickupPhoneCtrl.text.trim()
            : deliveryPhoneCtrl.text.trim(),
        'deliveryAddress': deliveryAddrCtrl.text.trim(),
        'package': {
          'description': _effectiveDescription,
          'weightKg':
              _isRide ? 1.0 : (double.tryParse(weightCtrl.text.trim()) ?? 1.0),
          'lengthCm':
              _isRide ? 20 : (double.tryParse(lengthCtrl.text.trim()) ?? 20),
          'widthCm':
              _isRide ? 15 : (double.tryParse(widthCtrl.text.trim()) ?? 15),
          'heightCm':
              _isRide ? 10 : (double.tryParse(heightCtrl.text.trim()) ?? 10),
        },
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(quoteId == null
                ? (_isRide
                    ? 'Đã đặt xe thành công! Đang tìm tài xế gần bạn.'
                    : (_isFoodOrder
                        ? 'Đã đặt đồ ăn thành công! Đang tìm shipper gần quán.'
                        : 'Đã tạo đơn. Cước theo địa chỉ, chưa gồm phí quãng đường.'))
                : (_isRide
                    ? 'Đã đặt xe thành công! Đang kết nối tài xế.'
                    : (_isFoodOrder
                        ? 'Đã đặt đồ ăn thành công! Đang kết nối shipper.'
                        : 'Đã tạo đơn giao hàng thành công!')))),
      );
      final order = result['order'] as Map<String, dynamic>?;
      final orderId = (order?['id'] as num?)?.toInt();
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
        'ride' => 'VD: Đón tại cổng trước, mặc áo xanh...',
        'food' => 'VD: 2 Trà sữa trân châu, 1 Cơm tấm sườn bì...',
        'mart' => 'VD: 1kg thịt heo, rau xanh, sữa tươi...',
        _ => 'VD: Tài liệu, Linh kiện điện tử...',
      };

  @override
  Widget build(BuildContext context) {
    final breakdown = quote?['breakdown'] as Map<String, dynamic>?;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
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
                        child: Icon(Icons.arrow_back_ios_new_rounded,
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
                              SectionTitle(_isRide
                                  ? '1. Điểm đón & Điểm đến'
                                  : (_isFoodOrder
                                      ? '1. Thông tin nhận món'
                                      : '1. Tuyến đường & Địa chỉ')),
                              const SizedBox(height: 16),
                              if (_isFoodOrder) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.accent
                                          .withValues(alpha: .28),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.storefront_rounded,
                                              color: AppColors.accent,
                                              size: 18),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              pickupNameCtrl.text
                                                      .trim()
                                                      .isNotEmpty
                                                  ? pickupNameCtrl.text.trim()
                                                  : 'Quán đối tác',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          if (widget.initialFoodSubtotal !=
                                                  null &&
                                              widget.initialFoodSubtotal! > 0)
                                            Text(
                                              _formatVnd(
                                                  widget.initialFoodSubtotal!),
                                              style: GoogleFonts.inter(
                                                color: AppColors.gold,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (descCtrl.text.trim().isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          descCtrl.text.trim(),
                                          style: GoogleFonts.inter(
                                            color: AppColors.textSecondary,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        'Shipper sẽ tự động đến quán lấy món và giao tận nơi cho bạn.',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textMuted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ] else ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _pickupLabel,
                                        style: GoogleFonts.inter(
                                          color: AppColors.accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: .8,
                                        ),
                                      ),
                                    ),
                                    if (_accountUser != null)
                                      TextButton.icon(
                                        onPressed: () =>
                                            _applyAccountInfo(pickup: true),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                        ),
                                        icon: const Icon(
                                            Icons.person_pin_rounded,
                                            size: 15),
                                        label: const Text(
                                          'Dùng thông tin tài khoản',
                                          style: TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                  ],
                                ),
                                if (_addresses.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  _savedAddressField(pickup: true),
                                ],
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: pickupNameCtrl,
                                  onChanged: (_) => setState(() {}),
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14),
                                  decoration: InputDecoration(
                                    labelText: _isRide
                                        ? 'Tên hành khách'
                                        : 'Tên người gửi / Liên hệ',
                                    prefixIcon:
                                        const Icon(Icons.person_outline),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: pickupPhoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14),
                                  decoration: InputDecoration(
                                    labelText: _isRide
                                        ? 'Số điện thoại liên hệ đón'
                                        : 'Số điện thoại người gửi',
                                    hintText: '09xx xxx xxx',
                                    prefixIcon: const Icon(Icons.phone_outlined),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _addressField(pickup: true),
                                const SizedBox(height: 10),
                                _coordinateField(
                                    pickupCoordinates,
                                    _isRide
                                        ? 'Tọa độ điểm đón'
                                        : 'Tọa độ điểm lấy hàng'),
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
                                          _isRide
                                              ? 'Dùng GPS để lấy đúng vị trí đón bạn.'
                                              : 'Dùng GPS nếu bạn đang ở điểm lấy hàng.',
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
                                            : (_isRide
                                                ? 'Dùng GPS điểm đón'
                                                : 'Dùng GPS cho điểm lấy')),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _deliveryLabel,
                                      style: GoogleFonts.inter(
                                        color: AppColors.success,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .8,
                                      ),
                                    ),
                                  ),
                                  if (!_isRide && _accountUser != null)
                                    TextButton.icon(
                                      onPressed: () =>
                                          _applyAccountInfo(pickup: false),
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                      ),
                                      icon: const Icon(
                                          Icons.person_pin_rounded,
                                          size: 15),
                                      label: const Text(
                                        'Dùng thông tin tài khoản',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                ],
                              ),
                              if (_addresses.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _savedAddressField(pickup: false),
                              ],
                              if (!_isRide) ...[
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: deliveryNameCtrl,
                                  onChanged: (_) => setState(() {}),
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14),
                                  decoration: const InputDecoration(
                                    labelText: 'Tên người nhận *',
                                    hintText: 'Nhập tên người nhận',
                                    prefixIcon:
                                        Icon(Icons.person_pin_circle_outlined),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: deliveryPhoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14),
                                  decoration: const InputDecoration(
                                    labelText: 'Số điện thoại người nhận',
                                    hintText: '09xx xxx xxx',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              _addressField(pickup: false),
                              if (_isFoodOrder) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.success
                                          .withValues(alpha: .28),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.my_location_rounded,
                                          color: AppColors.success, size: 18),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Lấy nhanh vị trí hiện tại để giao món.',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: isLocatingDelivery
                                            ? null
                                            : _useCurrentDeliveryLocation,
                                        child: Text(isLocatingDelivery
                                            ? 'Đang lấy…'
                                            : 'Dùng GPS'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // ── Service Selection / Discount ────────────
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: AppDeco.card(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SectionTitle(_isRide
                                  ? '2. Xe máy & Ghi chú đón'
                                  : (_isFoodOrder
                                      ? '2. Mã giảm giá'
                                      : '2. Chọn dịch vụ & Hàng hóa')),
                              if (!_isFoodOrder) ...[
                                const SizedBox(height: 14),
                                if (_isRide)
                                  _ServiceChoiceCard(
                                    title: 'Xe máy',
                                    subtitle: 'Nhanh gọn · Tiết kiệm',
                                    icon: Icons.two_wheeler_rounded,
                                    selected: true,
                                    onTap: () {},
                                  )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ServiceChoiceCard(
                                          title: 'Tiêu chuẩn',
                                          subtitle: '24 - 48 giờ',
                                          icon: Icons.local_shipping_outlined,
                                          selected:
                                              selectedService == 'standard',
                                          onTap: () => setState(() {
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
                                          selected:
                                              selectedService == 'express',
                                          onTap: () => setState(() {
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
                                      color: AppColors.textPrimary,
                                      fontSize: 14),
                                  decoration: InputDecoration(
                                    labelText: _isRide
                                        ? 'Ghi chú cho tài xế (không bắt buộc)'
                                        : 'Mô tả hàng hóa / món ăn',
                                    hintText: _packageHint,
                                    prefixIcon: Icon(_isRide
                                        ? Icons.edit_note_rounded
                                        : Icons.inventory_2_outlined),
                                  ),
                                ),
                                if (!_isRide) ...[
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: weightCtrl,
                                    onChanged: (_) =>
                                        setState(() => _estimate = null),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    style: GoogleFonts.inter(
                                        color: AppColors.textPrimary,
                                        fontSize: 14),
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
                                          onChanged: (_) =>
                                              setState(() => _estimate = null),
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
                                          onChanged: (_) =>
                                              setState(() => _estimate = null),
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
                                          onChanged: (_) =>
                                              setState(() => _estimate = null),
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
                                  if (widget.initialCategory == 'delivery') ...[
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: codCtrl,
                                      keyboardType: TextInputType.number,
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 14),
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Tiền thu hộ COD (đ - không bắt buộc)',
                                        hintText:
                                            'VD: 250000 (để trống nếu không thu hộ)',
                                        prefixIcon:
                                            Icon(Icons.payments_outlined),
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: discountCtrl,
                                      onChanged: (_) => setState(() {
                                        quote = null;
                                          _estimate = null;
                                        errorMessage = null;
                                      }),
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 14),
                                      decoration: const InputDecoration(
                                        labelText: 'Mã giảm giá (nếu có)',
                                        prefixIcon: Icon(
                                            Icons.confirmation_num_outlined),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 54,
                                    child: FilledButton(
                                      onPressed: isCalculating || isSubmitting
                                          ? null
                                          : _applyDiscountCode,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.accent,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: isCalculating
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              'Áp dụng',
                                              style: GoogleFonts.inter(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                              if (breakdown != null &&
                                  ((breakdown['discount'] as num?) ?? 0) >
                                      0) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded,
                                        color: AppColors.success, size: 15),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Đã áp dụng mã ${discountCtrl.text.trim().toUpperCase()} (-${_formatVnd(breakdown['discount'] as num)})',
                                        style: GoogleFonts.inter(
                                          color: AppColors.success,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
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
                          label: (isCalculating || _isEstimating)
                              ? 'Đang tính phí ship...'
                              : (_isFoodOrder
                                  ? 'Tính phí ship theo khoảng cách'
                                  : 'Tính giá cước dự kiến'),
                          icon: Icons.calculate_outlined,
                          onPressed:
                              _isEstimating || isCalculating || isSubmitting
                                  ? null
                                  : () {
                                      if (_isFoodOrder ||
                                          (pickupAddrCtrl.text
                                                  .trim()
                                                  .isNotEmpty &&
                                              deliveryAddrCtrl.text
                                                  .trim()
                                                  .isNotEmpty)) {
                                        _calculatePrice();
                                      } else {
                                        _estimatePrice();
                                      }
                                    },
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
                          if (estimate.discount > 0)
                            _PriceRow(
                              'Giảm giá',
                              '-${_formatVnd(estimate.discount)}',
                              valueColor: AppColors.success,
                            ),
                          const Text('Cước theo địa chỉ, chưa gồm phí quãng đường.'),
                        ],
                        const SizedBox(height: 16),

                        // ── Phương thức thanh toán ─────────────────
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: AppDeco.card(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SectionTitle('3. Phương thức thanh toán'),
                              const SizedBox(height: 12),
                              _paymentOptionTile(
                                value: 'cod',
                                icon: Icons.payments_outlined,
                                title: _isRide
                                    ? 'Tiền mặt khi kết thúc chuyến'
                                    : (widget.initialCategory == 'food'
                                        ? 'Thanh toán khi nhận đồ ăn'
                                        : 'Thanh toán khi nhận hàng (COD)'),
                                subtitle: _isRide
                                    ? 'Trả tiền mặt trực tiếp cho tài xế'
                                    : 'Thanh toán tiền mặt cho shipper khi nhận',
                              ),
                              const SizedBox(height: 10),
                              _paymentOptionTile(
                                value: 'wallet',
                                icon: Icons.account_balance_wallet_outlined,
                                title: 'Thanh toán qua Ví ShipMatch',
                                subtitle: _walletBalance != null
                                    ? 'Số dư ví: ${_formatVnd(_walletBalance!)}'
                                    : 'Trừ trực tiếp từ ví điện tử (tự hoàn nếu hủy)',
                              ),
                              if (widget.initialFoodSubtotal != null &&
                                  widget.initialFoodSubtotal! > 0) ...[
                                const SizedBox(height: 10),
                                _PriceRow(
                                  'Tiền món ăn',
                                  _formatVnd(widget.initialFoodSubtotal!),
                                  valueColor: AppColors.gold,
                                ),
                              ],
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.gold.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.gold.withValues(alpha: .35),
                                  ),
                                ),
                                child: SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  secondary: const Icon(
                                    Icons.monetization_on_rounded,
                                    color: AppColors.gold,
                                    size: 24,
                                  ),
                                  title: Text(
                                    'Dùng Xu thưởng ($_availableCoins xu)',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    _availableCoins > 0
                                        ? 'Giảm tối đa ${_formatVnd(_availableCoins * _vndPerCoin)} vào chuyến này (1 xu = ${_formatVnd(_vndPerCoin)})'
                                        : 'Hoàn thành chuyến để tích xu (10.000đ = 1 xu)',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  value: _useCoins && _availableCoins > 0,
                                  onChanged: _availableCoins > 0 && !isSubmitting
                                      ? (v) => setState(() => _useCoins = v)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Price Breakdown & Submit ────────────────
                        if (quote != null && breakdown != null)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: AppDeco.glassCard(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    _isFoodOrder
                                        ? 'Chi tiết phí ship & thanh toán'
                                        : 'Chi tiết cước phí',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    )),
                                const SizedBox(height: 14),
                                if (quote!['distanceKm'] != null)
                                  _PriceRow(
                                    _isFoodOrder
                                        ? 'Khoảng cách từ quán'
                                        : 'Quãng đường',
                                    '${(quote!['distanceKm'] as num).toStringAsFixed(1)} km',
                                  ),
                                _PriceRow(
                                    _isFoodOrder
                                        ? 'Phí ship cơ bản'
                                        : 'Phí cơ bản',
                                    _formatVnd(breakdown['baseFee'] ?? 0)),
                                _PriceRow(
                                    _isFoodOrder
                                        ? 'Phí ship theo khoảng cách'
                                        : 'Phí khoảng cách',
                                    _formatVnd(breakdown['distanceFee'] ?? 0)),
                                if (!_isFoodOrder) ...[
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
                                ],
                                if (widget.initialFoodSubtotal != null &&
                                    widget.initialFoodSubtotal! > 0)
                                  _PriceRow(
                                    'Tiền món ăn',
                                    _formatVnd(widget.initialFoodSubtotal!),
                                    valueColor: AppColors.gold,
                                  ),
                                if ((breakdown['discount'] ?? 0) > 0)
                                  _PriceRow(
                                    'Giảm giá',
                                    '-${_formatVnd(breakdown['discount'] ?? 0)}',
                                    valueColor: AppColors.success,
                                  ),
                                if (_useCoins && _availableCoins > 0) ...[
                                  Builder(builder: (_) {
                                    final baseTotal =
                                        ((quote!['quotedAmount'] as num?) ?? 0)
                                                .toDouble() +
                                            (widget.initialFoodSubtotal ?? 0);
                                    final maxCoinDiscount =
                                        (_availableCoins * _vndPerCoin)
                                            .toDouble();
                                    final appliedCoinDiscount =
                                        maxCoinDiscount > baseTotal
                                            ? baseTotal
                                            : maxCoinDiscount;
                                    return _PriceRow(
                                      'Dùng Xu thưởng',
                                      '-${_formatVnd(appliedCoinDiscount)}',
                                      valueColor: AppColors.gold,
                                    );
                                  }),
                                ],
                                Divider(
                                    color: AppColors.textMuted
                                        .withValues(alpha: .2),
                                    height: 24),
                                Builder(builder: (_) {
                                  final baseTotal =
                                      ((quote!['quotedAmount'] as num?) ?? 0)
                                              .toDouble() +
                                          (widget.initialFoodSubtotal ?? 0);
                                  final coinDiscount =
                                      (_useCoins && _availableCoins > 0)
                                          ? ((_availableCoins * _vndPerCoin)
                                                  .toDouble())
                                              .clamp(0.0, baseTotal)
                                          : 0.0;
                                  return _PriceRow(
                                    'Tổng thanh toán',
                                    _formatVnd(baseTotal - coinDiscount),
                                    bold: true,
                                    valueColor: AppColors.accent,
                                  );
                                }),
                                const SizedBox(height: 18),
                                GlowButton(
                                  label: _isRide
                                      ? 'Xác nhận đặt xe'
                                      : (_isFoodOrder
                                          ? 'Xác nhận đặt đồ ăn'
                                          : 'Xác nhận tạo đơn giao hàng'),
                                  icon: Icons.check_circle_outline_rounded,
                                  onPressed: isSubmitting ? null : _submitOrder,
                                  isLoading: isSubmitting,
                                ),
                              ],
                            ),
                          )
                        else
                          GlowButton(
                            label: _isRide
                                ? 'Đặt xe ngay'
                                : (_isFoodOrder
                                    ? 'Đặt đồ ăn ngay'
                                    : 'Tạo đơn giao hàng ngay'),
                            icon: _isRide
                                ? Icons.two_wheeler_rounded
                                : (_isFoodOrder
                                    ? Icons.restaurant_rounded
                                    : Icons.send_rounded),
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
  Widget _paymentOptionTile({
    required String value,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _paymentMethod == value;
    return GestureDetector(
      onTap: isSubmitting ? null : () => setState(() => _paymentMethod = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: .12)
              : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppColors.accent
                : AppColors.textMuted.withValues(alpha: .22),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.accent : AppColors.textSecondary,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.accent : AppColors.textMuted,
              size: 20,
            ),
          ],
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
  const _PriceRow(this.label, this.value, {this.bold = false, this.valueColor});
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
