part of '../dashboard_screen.dart';

class _DriverMapView extends StatefulWidget {
  const _DriverMapView(
      {super.key, required this.initialTripId, required this.onOpenOrders});

  final int? initialTripId;
  final VoidCallback onOpenOrders;

  @override
  State<_DriverMapView> createState() => _DriverMapViewState();
}

class _DriverMapViewState extends State<_DriverMapView> {
  final _auth = AuthService();
  late Future<List<dynamic>> _activity = _auth.driverActivity();
  late int? _selectedTripId = widget.initialTripId;
  ({double latitude, double longitude})? _position;
  bool _loadingPosition = false;
  bool? _pickupOverride;

  @override
  void initState() {
    super.initState();
    _locate();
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
                      'delivery_in_progress'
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
          final goingToPickup = _pickupOverride ??
              const {'driver_accepted', 'pickup_in_progress'}
                  .contains(trip['currentStatus']);
          final endpoint = goingToPickup ? 'pickup' : 'delivery';
          final endpointLabel =
              goingToPickup ? 'Điểm lấy hàng' : 'Điểm giao hàng';
          final latitude = _tripCoordinate(trip['${endpoint}Latitude'], 90);
          final longitude = _tripCoordinate(trip['${endpoint}Longitude'], 180);
          final address = trip['${endpoint}Address']?.toString() ?? '';
          final position = _position;
          final hasDestination = latitude != null && longitude != null;
          final nearby = position != null &&
              hasDestination &&
              routeDistanceMeters(position.latitude, position.longitude,
                      latitude, longitude) <=
                  minimumRouteDistanceMeters;
          final info = !hasDestination
              ? '$endpointLabel chưa có tọa độ.'
              : nearby
                  ? 'Bạn đã ở gần ${endpointLabel.toLowerCase()}.'
                  : _loadingPosition
                      ? 'Đang lấy GPS…'
                      : position == null
                          ? 'Chưa có GPS. Hãy bật quyền vị trí và thử lại.'
                          : null;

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
                            Text(endpointLabel,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                            if (address.trim().isNotEmpty)
                              Text(address,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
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
                        _pickupOverride = null;
                      }),
                    ),
                  ),
                ColoredBox(
                  color: AppColors.surfaceCard,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Wrap(spacing: 8, children: [
                      ChoiceChip(
                        label: const Text('Điểm lấy'),
                        selected: goingToPickup,
                        onSelected: (_) =>
                            setState(() => _pickupOverride = true),
                      ),
                      ChoiceChip(
                        label: const Text('Điểm giao'),
                        selected: !goingToPickup,
                        onSelected: (_) =>
                            setState(() => _pickupOverride = false),
                      ),
                    ]),
                  ),
                ),
                Expanded(
                    child: DeliveryRouteCard(
                  key: ValueKey((id, endpoint)),
                  pickupTitle: 'Vị trí shipper',
                  pickupAddress: '',
                  deliveryTitle: endpointLabel,
                  deliveryAddress: address,
                  status: trip['currentStatus'].toString(),
                  navigationPreview: true,
                  fillViewport: true,
                  pickupLatitude:
                      nearby || !hasDestination ? null : position?.latitude,
                  pickupLongitude:
                      nearby || !hasDestination ? null : position?.longitude,
                  deliveryLatitude: latitude,
                  deliveryLongitude: longitude,
                )),
                if (info != null)
                  ColoredBox(
                      color: AppColors.surfaceCard,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        child: Text(info,
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12)),
                      )),
              ]);
        },
      );
}
