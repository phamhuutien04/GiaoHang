part of '../dashboard_screen.dart';

class _DriverMapView extends StatefulWidget {
  const _DriverMapView({
    super.key,
    required this.initialTripId,
    required this.onOpenOrders,
    required this.onDelivered,
  });

  final int? initialTripId;
  final VoidCallback onOpenOrders;
  final VoidCallback onDelivered;

  @override
  State<_DriverMapView> createState() => _DriverMapViewState();
}

class _DriverMapViewState extends State<_DriverMapView> {
  static const double _arrivalRadiusMeters = 500.0;

  final _auth = AuthService();
  late Future<List<dynamic>> _activity = _auth.driverActivity();
  late int? _selectedTripId = widget.initialTripId;
  ({double latitude, double longitude})? _position;
  ({double latitude, double longitude})? _simPosition;
  List<MapCoordinates> _routePoints = const [];
  String? _routeKey;
  bool _loadingSimRoute = false;
  Timer? _simTimer;
  Timer? _liveGpsTimer;
  double _simProgress = 0;
  int _simSyncTick = 0;
  bool _loadingPosition = false;
  bool _liveNavigating = false;
  bool _advancing = false;
  String? _driverName;

  bool get _isSimulating => _simTimer != null;

  @override
  void dispose() {
    _simTimer?.cancel();
    _liveGpsTimer?.cancel();
    super.dispose();
  }

  Future<void> _callCustomer(String rawPhone) async {
    final phone = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final launched = await launchUrl(uri);
      if (!launched && mounted) {
        await Clipboard.setData(ClipboardData(text: phone));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Đã sao chép số điện thoại: $phone')),
          );
        }
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: phone));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã sao chép số điện thoại: $phone')),
        );
      }
    }
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã sao chép SĐT: $phone')),
      );
    }
  }

  void _stopLiveNavigation() {
    _liveGpsTimer?.cancel();
    _liveGpsTimer = null;
    _liveNavigating = false;
  }

  Future<void> _toggleLiveNavigation() async {
    if (_liveNavigating) {
      setState(_stopLiveNavigation);
      return;
    }
    setState(() {
      _stopSimulation(reset: true);
      _liveNavigating = true;
    });
    final ok = await _pollRealGps(showError: true);
    if (!mounted) return;
    if (!ok) {
      setState(_stopLiveNavigation);
      return;
    }
    _liveGpsTimer?.cancel();
    _liveGpsTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_liveNavigating) return;
      _pollRealGps(showError: false);
    });
  }

  Future<bool> _pollRealGps({required bool showError}) async {
    try {
      final location = await getCurrentBrowserLocation();
      final lat = _tripCoordinate(location['latitude'], 90);
      final lon = _tripCoordinate(location['longitude'], 180);
      if (lat == null || lon == null) return false;
      if (mounted) {
        setState(() {
          _position = (latitude: lat, longitude: lon);
        });
      }
      _auth
          .updateDriverLocation(lat, lon, location['accuracy'] ?? 0)
          .catchError((_) {});
      return true;
    } catch (_) {
      if (showError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không lấy được GPS thật. Hãy bật quyền vị trí hoặc dùng "Giả lập di chuyển".',
            ),
          ),
        );
      }
      return false;
    }
  }

  void _stopSimulation({bool reset = false}) {
    _simTimer?.cancel();
    _simTimer = null;
    if (reset) {
      _simPosition = null;
      _simProgress = 0;
      _routePoints = const [];
      _routeKey = null;
    }
  }

  MapCoordinates _interpolatePath(List<MapCoordinates> path, double t) {
    if (path.length == 1) return path.first;
    final clamped = t.clamp(0.0, 1.0);
    final segments = <double>[];
    var total = 0.0;
    for (var i = 0; i < path.length - 1; i++) {
      final d = routeDistanceMeters(
        path[i].latitude,
        path[i].longitude,
        path[i + 1].latitude,
        path[i + 1].longitude,
      );
      segments.add(d);
      total += d;
    }
    if (total <= 0) return path.last;
    var target = total * clamped;
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      if (target <= seg || i == segments.length - 1) {
        final ratio = seg <= 0 ? 1.0 : (target / seg).clamp(0.0, 1.0);
        return (
          latitude: path[i].latitude +
              (path[i + 1].latitude - path[i].latitude) * ratio,
          longitude: path[i].longitude +
              (path[i + 1].longitude - path[i].longitude) * ratio,
        );
      }
      target -= seg;
    }
    return path.last;
  }

  Future<List<MapCoordinates>> _fetchRoadRoutePoints(
      MapCoordinates start, MapCoordinates end) async {
    try {
      final json = await _auth.driverRoadRoute(
        startLatitude: start.latitude,
        startLongitude: start.longitude,
        endLatitude: end.latitude,
        endLongitude: end.longitude,
      );
      final routes = json['routes'] as List<dynamic>?;
      if (routes != null && routes.isNotEmpty) {
        final route = routes.first as Map<String, dynamic>;
        final coords =
            (route['geometry'] as Map<String, dynamic>)['coordinates']
                as List<dynamic>;
        if (coords.length >= 2) {
          return coords.map((raw) {
            final pair = raw as List<dynamic>;
            return (
              latitude: (pair[1] as num).toDouble(),
              longitude: (pair[0] as num).toDouble(),
            );
          }).toList(growable: false);
        }
      }
    } catch (_) {}
    return const [];
  }

  Future<void> _toggleSimulation(
    MapCoordinates start,
    MapCoordinates end,
    String legKey,
  ) async {
    if (_isSimulating) {
      setState(() => _stopSimulation());
      return;
    }
    if (_loadingSimRoute) return;
    _stopLiveNavigation();

    List<MapCoordinates> path =
        (_routeKey == legKey && _routePoints.length >= 2)
            ? List<MapCoordinates>.from(_routePoints)
            : const [];

    if (path.length < 2) {
      setState(() => _loadingSimRoute = true);
      final fetched = await _fetchRoadRoutePoints(start, end);
      if (!mounted) return;
      setState(() => _loadingSimRoute = false);
      if (fetched.length >= 2) {
        _routePoints = fetched;
        _routeKey = legKey;
        path = List<MapCoordinates>.from(fetched);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa tải được tuyến đường thực tế để giả lập. Vui lòng thử lại sau vài giây.',
            ),
          ),
        );
        return;
      }
    }

    if (_simProgress >= 1.0) {
      _simProgress = 0;
    }
    setState(() {
      _simPosition = _interpolatePath(path, _simProgress);
    });
    _simTimer = Timer.periodic(const Duration(milliseconds: 130), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextProgress = (_simProgress + 0.0075).clamp(0.0, 1.0);
      final nextPos = _interpolatePath(path, nextProgress);
      _simSyncTick++;
      if (_simSyncTick % 15 == 0 || nextProgress >= 1.0) {
        _auth
            .updateDriverLocation(nextPos.latitude, nextPos.longitude, 5)
            .catchError((_) {});
      }
      setState(() {
        _simProgress = nextProgress;
        _simPosition = nextPos;
        if (_simProgress >= 1.0) {
          timer.cancel();
          _simTimer = null;
        }
      });
    });
  }

  Future<void> _openGoogleMaps({
    required double? destLat,
    required double? destLon,
    required String address,
    MapCoordinates? origin,
  }) async {
    final destination = (destLat != null && destLon != null)
        ? '$destLat,$destLon'
        : address.trim();
    if (destination.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa có địa chỉ hoặc tọa độ điểm đến.')),
        );
      }
      return;
    }
    final params = <String, String>{
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
      if (origin != null) 'origin': '${origin.latitude},${origin.longitude}',
    };
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được Google Maps.')),
      );
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  Future<void> _advanceTrip(Map<String, dynamic> trip) async {
    if (_advancing) return;
    final id = (trip['id'] as num).toInt();
    final isRide = _isRideTrip(trip);
    final status = trip['currentStatus']?.toString() ?? '';
    String? proofImageBase64;
    String? note;
    if (!isRide &&
        (status == 'pickup_in_progress' ||
            status == 'delivery_in_progress' ||
            status == 'return_in_progress')) {
      final isPickup = status == 'pickup_in_progress';
      final isReturnComplete = status == 'return_in_progress';
      final pos = _simPosition ?? _position;
      final usePickupCoords = isPickup || isReturnComplete;
      final fallbackLat = _tripCoordinate(
          trip[usePickupCoords ? 'pickupLatitude' : 'deliveryLatitude'], 90);
      final fallbackLon = _tripCoordinate(
          trip[usePickupCoords ? 'pickupLongitude' : 'deliveryLongitude'], 180);
      final isFood = !isRide &&
          (trip['isFood'] == true ||
              trip['businessId'] != null ||
              (trip['packageDescription'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase()
                  .startsWith('[đặt đồ ăn'));
      final result = await showProofPhotoDialog(
        context,
        isPickup: isPickup,
        isFood: isFood,
        isReturnComplete: isReturnComplete,
        orderCode: trip['orderCode']?.toString(),
        driverName: _driverName,
        address: trip[usePickupCoords ? 'pickupAddress' : 'deliveryAddress']
            ?.toString(),
        latitude: pos?.latitude ?? fallbackLat,
        longitude: pos?.longitude ?? fallbackLon,
      );
      if (result == null || !mounted) return;
      proofImageBase64 = result.base64DataUrl;
      note = result.note;
    }
    setState(() => _advancing = true);
    try {
      final res = await _auth.advanceDriverOrder(
        id,
        proofImageBase64: proofImageBase64,
        note: note,
      );
      if (!mounted) return;
      final nextStatus = res['currentStatus']?.toString() ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                res['message']?.toString() ?? 'Đã cập nhật trạng thái.')),
      );
      if (nextStatus == 'delivered' || nextStatus == 'returned') {
        _stopSimulation(reset: true);
        _stopLiveNavigation();
        widget.onDelivered();
        return;
      }
      setState(() {
        if (nextStatus == 'picked_up' ||
            nextStatus == 'delivery_in_progress') {
          _stopSimulation(reset: true);
        }
        _activity = _auth.driverActivity();
      });
    } on AuthException catch (error) {
      if (mounted) {
        if (error.message.contains('thu hộ COD')) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surfaceCard,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded,
                      color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Số dư ví chưa đủ khấu trừ COD',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                error.message,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Để sau'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await showWalletDepositFlow(
                      context,
                      auth: _auth,
                      onSuccess: () {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Đã nạp tiền! Bạn có thể bấm chụp minh chứng & xác nhận giao ngay.',
                              ),
                            ),
                          );
                        }
                      },
                    );
                  },
                  icon: const Icon(Icons.add_card_rounded, size: 18),
                  label: const Text('Nạp tiền vào ví ngay'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  Future<void> _reportBombOrder(Map<String, dynamic> trip) async {
    if (_advancing) return;
    final id = (trip['id'] as num).toInt();
    final pos = _simPosition ?? _position;
    final fallbackLat = _tripCoordinate(trip['deliveryLatitude'], 90);
    final fallbackLon = _tripCoordinate(trip['deliveryLongitude'], 180);
    final result = await showProofPhotoDialog(
      context,
      isPickup: false,
      isFood: true,
      isBombReport: true,
      orderCode: trip['orderCode']?.toString(),
      driverName: _driverName,
      address: trip['deliveryAddress']?.toString(),
      latitude: pos?.latitude ?? fallbackLat,
      longitude: pos?.longitude ?? fallbackLon,
    );
    if (result == null || !mounted) return;
    setState(() => _advancing = true);
    try {
      final res = await _auth.reportFoodBombOrder(
        id,
        proofImageBase64: result.base64DataUrl,
        note: result.note,
      );
      if (!mounted) return;
      _stopSimulation(reset: true);
      _stopLiveNavigation();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Đã ghi nhận bom đơn.',
          ),
        ),
      );
      widget.onDelivered();
    } on AuthException catch (error) {
      if (mounted) {
        if (error.message.contains('thu hộ COD')) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surfaceCard,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded,
                      color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Số dư ví chưa đủ khấu trừ COD',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                error.message,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Để sau'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await showWalletDepositFlow(
                      context,
                      auth: _auth,
                      onSuccess: () {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Đã nạp tiền! Bạn có thể bấm chụp minh chứng & xác nhận giao ngay.',
                              ),
                            ),
                          );
                        }
                      },
                    );
                  },
                  icon: const Icon(Icons.add_card_rounded, size: 18),
                  label: const Text('Nạp tiền vào ví ngay'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  Future<void> _startParcelReturn(Map<String, dynamic> trip) async {
    if (_advancing) return;
    final id = (trip['id'] as num).toInt();
    final pos = _simPosition ?? _position;
    final fallbackLat = _tripCoordinate(trip['deliveryLatitude'], 90);
    final fallbackLon = _tripCoordinate(trip['deliveryLongitude'], 180);
    final result = await showProofPhotoDialog(
      context,
      isPickup: false,
      isMissedCallReturn: true,
      orderCode: trip['orderCode']?.toString(),
      driverName: _driverName,
      address: trip['deliveryAddress']?.toString(),
      latitude: pos?.latitude ?? fallbackLat,
      longitude: pos?.longitude ?? fallbackLon,
    );
    if (result == null || !mounted) return;
    setState(() => _advancing = true);
    try {
      final res = await _auth.startParcelReturn(
        id,
        proofImageBase64: result.base64DataUrl,
        note: result.note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                'Đã ghi nhận 3 cuộc gọi nhỡ. Quay về điểm lấy để trả hàng.',
          ),
        ),
      );
      setState(() {
        _stopSimulation(reset: true);
        _stopLiveNavigation();
        _activity = _auth.driverActivity();
      });
    } on AuthException catch (error) {
      if (mounted) {
        if (error.message.contains('thu hộ COD')) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surfaceCard,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_rounded,
                      color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Số dư ví chưa đủ khấu trừ COD',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                error.message,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Để sau'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await showWalletDepositFlow(
                      context,
                      auth: _auth,
                      onSuccess: () {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Đã nạp tiền! Bạn có thể bấm chụp minh chứng & xác nhận giao ngay.',
                              ),
                            ),
                          );
                        }
                      },
                    );
                  },
                  icon: const Icon(Icons.add_card_rounded, size: 18),
                  label: const Text('Nạp tiền vào ví ngay'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error.message)));
        }
      }
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _locate();
    _loadDriverName();
  }

  Future<void> _loadDriverName() async {
    try {
      final profile = await _auth.driverProfile();
      final name = profile['fullName']?.toString().trim();
      if (mounted && name != null && name.isNotEmpty) {
        setState(() => _driverName = name);
      }
    } catch (_) {
      // Optional metadata for watermark.
    }
  }

  Future<void> _locate() async {
    if (_loadingPosition) return;
    setState(() => _loadingPosition = true);
    Map<String, double>? location;
    try {
      location = await getCurrentBrowserLocation();
    } catch (_) {
      try {
        final profile = await _auth.driverProfile();
        final recent = DateTime.tryParse('${profile['lastLocationAt']}');
        final latitude = _tripCoordinate(profile['currentLatitude'], 90);
        final longitude = _tripCoordinate(profile['currentLongitude'], 180);
        if (recent != null &&
            DateTime.now().difference(recent).abs() <=
                const Duration(minutes: 5) &&
            latitude != null &&
            longitude != null) {
          location = {'latitude': latitude, 'longitude': longitude};
        }
      } catch (_) {
        // Keep the destination visible if the driver's position is unavailable.
      }
    }
    if (!mounted) return;
    final latitude = _tripCoordinate(location?['latitude'], 90);
    final longitude = _tripCoordinate(location?['longitude'], 180);
    setState(() {
      _position = latitude != null && longitude != null
          ? (latitude: latitude, longitude: longitude)
          : null;
      _loadingPosition = false;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        future: _activity,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
                child: TextButton.icon(
              onPressed: () =>
                  setState(() => _activity = _auth.driverActivity()),
              icon: const Icon(Icons.refresh),
              label: const Text('Không tải được chuyến. Thử lại'),
            ));
          }
          final trips = (snapshot.data ?? [])
              .whereType<Map<String, dynamic>>()
              .where(
                (trip) =>
                    const {
                      'driver_accepted',
                      'pickup_in_progress',
                      'picked_up',
                      'delivery_in_progress',
                      'return_in_progress',
                    }.contains(trip['currentStatus']) &&
                    trip['id'] is num,
              )
              .toList();
          if (trips.isEmpty) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.map_outlined,
                    size: 38, color: AppColors.accent),
                const SizedBox(height: 12),
                const Text('Chưa có chuyến đang thực hiện.',
                    textAlign: TextAlign.center),
                TextButton(
                    onPressed: widget.onOpenOrders,
                    child: const Text('Về Chuyến xe')),
              ]),
            ));
          }
          final trip = trips.firstWhere(
            (trip) => (trip['id'] as num).toInt() == _selectedTripId,
            orElse: () => trips.first,
          );
          final id = (trip['id'] as num).toInt();
          final isRide = _isRideTrip(trip);
          final currentStatus = trip['currentStatus']?.toString() ?? '';
          final isReturning = currentStatus == 'return_in_progress';
          final goingToPickup = const {
            'driver_accepted',
            'pickup_in_progress',
            'return_in_progress',
          }.contains(currentStatus);
          final endpoint = goingToPickup ? 'pickup' : 'delivery';
          final endpointLabel = isReturning
              ? 'Điểm trả hàng (Người gửi)'
              : (goingToPickup
                  ? (isRide ? 'Điểm đón khách' : 'Điểm lấy hàng')
                  : (isRide ? 'Điểm đến' : 'Điểm giao hàng'));
          final latitude = _tripCoordinate(trip['${endpoint}Latitude'], 90);
          final longitude = _tripCoordinate(trip['${endpoint}Longitude'], 180);
          final orderPickupLat = _tripCoordinate(trip['pickupLatitude'], 90);
          final orderPickupLon = _tripCoordinate(trip['pickupLongitude'], 180);
          final orderDeliveryLat = _tripCoordinate(trip['deliveryLatitude'], 90);
          final orderDeliveryLon =
              _tripCoordinate(trip['deliveryLongitude'], 180);
          final address = trip['${endpoint}Address']?.toString() ?? '';
          final position = _position;
          final fallbackOriginLat = isReturning
              ? (position?.latitude ?? orderDeliveryLat)
              : (!goingToPickup && position == null ? orderPickupLat : null);
          final fallbackOriginLon = isReturning
              ? (position?.longitude ?? orderDeliveryLon)
              : (!goingToPickup && position == null ? orderPickupLon : null);
          final startLat = isReturning
              ? (orderDeliveryLat ?? position?.latitude)
              : (position?.latitude ?? fallbackOriginLat);
          final startLon = isReturning
              ? (orderDeliveryLon ?? position?.longitude)
              : (position?.longitude ?? fallbackOriginLon);
          final hasDestination = latitude != null && longitude != null;
          final MapCoordinates? simStart = startLat != null && startLon != null
              ? (latitude: startLat, longitude: startLon)
              : (hasDestination
                  ? (
                      latitude: latitude - 0.012,
                      longitude: longitude - 0.010,
                    )
                  : null);
          final MapCoordinates? destPoint = hasDestination
              ? (latitude: latitude, longitude: longitude)
              : null;
          final effectiveDriverPos = _simPosition ??
              (isReturning
                  ? (orderDeliveryLat != null && orderDeliveryLon != null
                      ? (latitude: orderDeliveryLat, longitude: orderDeliveryLon)
                      : position)
                  : (position ??
                      (!goingToPickup &&
                              orderPickupLat != null &&
                              orderPickupLon != null
                          ? (latitude: orderPickupLat, longitude: orderPickupLon)
                          : null)));
          final rawPinDist = effectiveDriverPos != null && hasDestination
              ? routeDistanceMeters(
                  effectiveDriverPos.latitude,
                  effectiveDriverPos.longitude,
                  latitude,
                  longitude,
                )
              : null;
          final roadEndDist = effectiveDriverPos != null &&
                  _routePoints.length >= 2
              ? routeDistanceMeters(
                  effectiveDriverPos.latitude,
                  effectiveDriverPos.longitude,
                  _routePoints.last.latitude,
                  _routePoints.last.longitude,
                )
              : null;
          final distanceToTargetMeters = (rawPinDist != null && roadEndDist != null)
              ? (roadEndDist < rawPinDist ? roadEndDist : rawPinDist)
              : (rawPinDist ?? roadEndDist);
          final requires500m = currentStatus == 'driver_accepted' ||
              currentStatus == 'pickup_in_progress' ||
              currentStatus == 'delivery_in_progress' ||
              currentStatus == 'return_in_progress';
          final within500m = distanceToTargetMeters != null &&
              distanceToTargetMeters <= _arrivalRadiusMeters;
          final canAdvance = !requires500m || within500m;
          final isFood = !isRide &&
              (trip['isFood'] == true ||
                  trip['businessId'] != null ||
                  (trip['packageDescription'] ?? '')
                      .toString()
                      .trim()
                      .toLowerCase()
                      .startsWith('[đặt đồ ăn'));
          final contactRole = goingToPickup
              ? (isRide ? 'Khách đặt xe' : (isFood ? 'Quán ăn' : 'Người gửi'))
              : (isRide ? 'Khách đặt xe' : 'Người nhận');
          final rawContactName = goingToPickup
              ? (trip['pickupContactName'] ?? trip['customerName'])
              : (trip['deliveryContactName'] ?? trip['customerName']);
          final contactName = (rawContactName?.toString().trim().isNotEmpty == true)
              ? rawContactName.toString().trim()
              : contactRole;
          final rawContactPhone = goingToPickup
              ? (trip['pickupContactPhone'] ?? trip['customerPhone'])
              : (trip['deliveryContactPhone'] ?? trip['customerPhone']);
          final contactPhone = rawContactPhone?.toString().trim() ?? '';
          final codAmount = (trip['codAmount'] as num?)?.toDouble() ?? 0;
          final shopPayoutAmount =
              (trip['shopPayoutAmount'] as num?)?.toDouble() ?? 0;
          final customerCollectAmount =
              (trip['customerCollectAmount'] as num?)?.toDouble() ?? codAmount;
          final paymentMethod =
              (trip['paymentMethod'] ?? 'cod').toString().toLowerCase();
          String fmtVnd(double v) =>
              '${v.round().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
          final nearby = startLat != null &&
              startLon != null &&
              hasDestination &&
              routeDistanceMeters(startLat, startLon, latitude, longitude) <=
                  minimumRouteDistanceMeters;
          final stepMeta = switch (currentStatus) {
            'driver_accepted' => (
                step: isRide
                    ? 'Bước 1/4 · Đang đến điểm đón'
                    : (isFood
                        ? 'Bước 1/4 · Đang đến quán lấy món'
                        : 'Bước 1/4 · Đang đến điểm lấy'),
                label: isRide
                    ? 'Xác nhận đã đến điểm đón'
                    : (isFood
                        ? 'Xác nhận đã đến quán'
                        : 'Xác nhận đã đến điểm lấy'),
                icon: Icons.where_to_vote_rounded,
                color: AppColors.accent,
              ),
            'pickup_in_progress' => (
                step: isRide
                    ? 'Bước 2/4 · Đã đến điểm đón'
                    : (isFood
                        ? 'Bước 2/4 · Đã đến quán lấy món'
                        : 'Bước 2/4 · Đã đến điểm lấy'),
                label: isRide
                    ? 'Xác nhận đã đón khách'
                    : (isFood
                        ? 'Chụp minh chứng & Lấy món'
                        : 'Chụp minh chứng & Lấy hàng'),
                icon: isRide
                    ? Icons.person_pin_circle_rounded
                    : Icons.camera_alt_rounded,
                color: AppColors.warning,
              ),
            'picked_up' => (
                step: isRide
                    ? 'Bước 3/4 · Đã đón khách'
                    : (isFood
                        ? 'Bước 3/4 · Đã lấy món tại quán'
                        : 'Bước 3/4 · Đã lấy hàng'),
                label: isRide
                    ? 'Bắt đầu chở khách'
                    : (isFood ? 'Bắt đầu đi giao món' : 'Bắt đầu đi giao hàng'),
                icon: isRide
                    ? Icons.two_wheeler_rounded
                    : (isFood
                        ? Icons.restaurant_rounded
                        : Icons.local_shipping_rounded),
                color: AppColors.accent,
              ),
            'delivery_in_progress' => (
                step: isRide
                    ? 'Bước 4/4 · Đang chở khách'
                    : (isFood
                        ? 'Bước 4/4 · Đang giao món cho khách'
                        : 'Bước 4/4 · Đang đến điểm giao'),
                label: isRide
                    ? 'Hoàn tất chuyến xe'
                    : (isFood
                        ? 'Chụp minh chứng & Giao món thành công'
                        : 'Chụp minh chứng & Giao thành công'),
                icon: Icons.verified_rounded,
                color: AppColors.success,
              ),
            'return_in_progress' => (
                step: 'Hoàn trả · Đang quay về trả hàng cho người gửi',
                label: 'Chụp minh chứng & Hoàn trả hàng',
                icon: Icons.assignment_return_rounded,
                color: AppColors.warning,
              ),
            _ => null,
          };
          final info = !hasDestination
              ? '$endpointLabel chưa có tọa độ.'
              : _loadingPosition
                  ? 'Đang lấy GPS…'
                  : distanceToTargetMeters != null
                      ? (within500m
                          ? 'Đã vào phạm vi 500m (${_formatDistance(distanceToTargetMeters)}) · Có thể xác nhận / chụp minh chứng.'
                          : 'Còn ${_formatDistance(distanceToTargetMeters)} tới ${endpointLabel.toLowerCase()} · Vào trong 500m mới mở nút xác nhận.')
                      : (goingToPickup
                          ? 'Chưa có GPS. Bật quyền vị trí hoặc bấm "Giả lập chạy" để di chuyển tới điểm lấy.'
                          : 'Chưa có GPS — bấm "Giả lập chạy" để mô phỏng giao hàng.');

          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  color: AppColors.surfaceCard,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    child: Row(children: [
                      IconButton(
                          tooltip: 'Về Chuyến xe',
                          onPressed: widget.onOpenOrders,
                          icon: const Icon(Icons.arrow_back)),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(endpointLabel,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                                if (isFood &&
                                    (trip['orderCode'] ?? '')
                                        .toString()
                                        .trim()
                                        .isNotEmpty)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      final code =
                                          trip['orderCode'].toString().trim();
                                      Clipboard.setData(
                                          ClipboardData(text: code));
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                            content:
                                                Text('Đã sao chép mã đơn: $code')),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.gold
                                            .withValues(alpha: .16),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.gold
                                              .withValues(alpha: .5),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.restaurant_rounded,
                                              size: 13, color: AppColors.gold),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Mã đơn: ${trip['orderCode']}',
                                            style: GoogleFonts.inter(
                                              color: AppColors.gold,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (address.trim().isNotEmpty)
                              Text(address,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12)),
                          ])),
                      IconButton(
                        tooltip: 'Cập nhật GPS',
                        onPressed: _loadingPosition ? null : _locate,
                        icon: const Icon(Icons.my_location,
                            color: AppColors.accent),
                      ),
                    ]),
                  ),
                ),
                if (trips.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: id,
                      items: [
                        for (final trip in trips)
                          DropdownMenuItem(
                            value: (trip['id'] as num).toInt(),
                            child: Text('${trip['orderCode'] ?? trip['id']}'),
                          )
                      ],
                      onChanged: (value) => setState(() {
                        _selectedTripId = value;
                        _stopSimulation(reset: true);
                      }),
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DeliveryRouteCard(
                          key: ValueKey((id, endpoint, currentStatus)),
                          pickupTitle: position != null
                              ? 'Vị trí shipper'
                              : 'Điểm lấy hàng',
                          pickupAddress: '',
                          deliveryTitle: endpointLabel,
                          deliveryAddress: address,
                          status: currentStatus,
                          navigationPreview: true,
                          fillViewport: true,
                          pickupPinLabel: goingToPickup
                              ? 'XUẤT PHÁT'
                              : (isRide ? 'ĐIỂM ĐÓN' : 'ĐIỂM LẤY'),
                          deliveryPinLabel: goingToPickup
                              ? (isRide ? 'ĐIỂM ĐÓN' : 'ĐIỂM LẤY')
                              : (isRide ? 'ĐIỂM ĐẾN' : 'ĐIỂM GIAO'),
                          pickupLatitude: nearby || !hasDestination
                              ? null
                              : (startLat ?? simStart?.latitude),
                          pickupLongitude: nearby || !hasDestination
                              ? null
                              : (startLon ?? simStart?.longitude),
                          deliveryLatitude: latitude,
                          deliveryLongitude: longitude,
                          driverLatitude: effectiveDriverPos?.latitude,
                          driverLongitude: effectiveDriverPos?.longitude,
                          followDriver: _liveNavigating || _isSimulating,
                          showGeofence500m: requires500m && hasDestination,
                          geofenceSatisfied: within500m,
                          onRouteLoaded: (pts) {
                            _routePoints = pts;
                            _routeKey = '$id|$endpoint|$currentStatus';
                          },
                        ),
                      ),
                      Positioned(
                        left: 12,
                        bottom: 14,
                        child: Tooltip(
                          message: 'Mở bằng Google Maps',
                          child: Material(
                            color: Colors.white,
                            elevation: 4,
                            borderRadius: BorderRadius.circular(14),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _openGoogleMaps(
                                destLat: latitude,
                                destLon: longitude,
                                address: address,
                                origin: effectiveDriverPos,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(7),
                                child: Image.asset(
                                  'assets/images/google_maps_logo.png',
                                  width: 32,
                                  height: 32,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (info != null)
                  ColoredBox(
                      color: AppColors.surfaceCard,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text(info,
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 12)),
                      )),
                if (stepMeta != null)
                  Material(
                    color: AppColors.surfaceCard,
                    elevation: 6,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: stepMeta.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    stepMeta.step,
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (isFood && goingToPickup && shopPayoutAmount > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent
                                          .withValues(alpha: .16),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.accent
                                            .withValues(alpha: .45),
                                      ),
                                    ),
                                    child: Text(
                                      'Trả quán: ${fmtVnd(shopPayoutAmount)}',
                                      style: GoogleFonts.inter(
                                        color: AppColors.accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  )
                                else if (isFood && !goingToPickup)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: (paymentMethod == 'wallet' ||
                                                  customerCollectAmount <= 0
                                              ? AppColors.success
                                              : AppColors.gold)
                                          .withValues(alpha: .16),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: (paymentMethod == 'wallet' ||
                                                    customerCollectAmount <= 0
                                                ? AppColors.success
                                                : AppColors.gold)
                                            .withValues(alpha: .45),
                                      ),
                                    ),
                                    child: Text(
                                      paymentMethod == 'wallet' ||
                                              customerCollectAmount <= 0
                                          ? 'Đã trả Ví · 0 đ'
                                          : 'Thu khách: ${fmtVnd(customerCollectAmount)}',
                                      style: GoogleFonts.inter(
                                        color: paymentMethod == 'wallet' ||
                                                customerCollectAmount <= 0
                                            ? AppColors.success
                                            : AppColors.gold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  )
                                else if (!isRide && !isFood && codAmount > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.gold.withValues(alpha: .16),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.gold
                                            .withValues(alpha: .45),
                                      ),
                                    ),
                                    child: Text(
                                      'COD: ${fmtVnd(codAmount)}',
                                      style: GoogleFonts.inter(
                                        color: AppColors.gold,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (contactPhone.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.success
                                        .withValues(alpha: .35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: AppDeco.iconBox(
                                        AppColors.success
                                            .withValues(alpha: .16),
                                        radius: 10,
                                      ),
                                      child: const Icon(
                                        Icons.person_rounded,
                                        color: AppColors.success,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '$contactRole: $contactName',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: AppColors.textPrimary,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            contactPhone,
                                            style: GoogleFonts.inter(
                                              color: AppColors.accent,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Sao chép SĐT',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _copyPhone(contactPhone),
                                      icon: Icon(
                                        Icons.copy_rounded,
                                        size: 17,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    FilledButton.icon(
                                      onPressed: () =>
                                          _callCustomer(contactPhone),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.success,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: const Icon(Icons.call_rounded,
                                          size: 16),
                                      label: const Text(
                                        'Gọi',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            if (simStart != null &&
                                destPoint != null &&
                                requires500m) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _toggleLiveNavigation,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: _liveNavigating
                                            ? AppColors.error
                                            : AppColors.accent,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 10),
                                      ),
                                      icon: Icon(
                                        _liveNavigating
                                            ? Icons.stop_circle_outlined
                                            : Icons.navigation_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _liveNavigating
                                            ? 'Dừng hành trình'
                                            : 'Bắt đầu hành trình',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _loadingSimRoute
                                          ? null
                                          : () => _toggleSimulation(
                                                simStart,
                                                destPoint,
                                                '$id|$endpoint|$currentStatus',
                                              ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 10),
                                      ),
                                      icon: _loadingSimRoute
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.gold,
                                              ),
                                            )
                                          : Icon(
                                              _isSimulating
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                              size: 18,
                                              color: AppColors.gold,
                                            ),
                                      label: Text(
                                        _loadingSimRoute
                                            ? 'Đang tìm đường...'
                                            : (_isSimulating
                                                ? 'Tạm dừng'
                                                : 'Giả lập di chuyển'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          color: AppColors.gold,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_simPosition != null) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Đặt lại giả lập',
                                      onPressed: () => setState(() {
                                        _stopSimulation(reset: true);
                                      }),
                                      icon: Icon(Icons.replay_rounded,
                                          size: 20,
                                          color: AppColors.textSecondary),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                            FilledButton.icon(
                              onPressed: (_advancing || !canAdvance)
                                  ? null
                                  : () => _advanceTrip(trip),
                              style: FilledButton.styleFrom(
                                backgroundColor: stepMeta.color,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                              ),
                              icon: _advancing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(canAdvance
                                      ? stepMeta.icon
                                      : Icons.lock_clock_rounded),
                                label: Text(
                                  canAdvance
                                      ? stepMeta.label
                                      : (distanceToTargetMeters != null
                                          ? 'Cần vào phạm vi 500m (còn ${_formatDistance(distanceToTargetMeters)})'
                                          : 'Cần vào phạm vi 500m để xác nhận'),
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (isFood &&
                                  (currentStatus == 'picked_up' ||
                                      currentStatus ==
                                          'delivery_in_progress')) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _advancing
                                      ? null
                                      : () => _reportBombOrder(trip),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: BorderSide(
                                      color: AppColors.error
                                          .withValues(alpha: .65),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                  ),
                                  icon: const Icon(
                                      Icons.report_problem_outlined,
                                      size: 18),
                                  label: Text(
                                    'Khách bom đơn (chụp 3 cuộc gọi / 10p)',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                              if (!isRide &&
                                  !isFood &&
                                  currentStatus == 'delivery_in_progress') ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _advancing
                                      ? null
                                      : () => _startParcelReturn(trip),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    side: BorderSide(
                                      color: AppColors.error
                                          .withValues(alpha: .65),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                  ),
                                  icon: const Icon(
                                      Icons.assignment_return_outlined,
                                      size: 18),
                                  label: Text(
                                    'Người nhận không lấy hàng (3 cuộc gọi nhỡ / 10p)',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ]);
        },
      );
}
