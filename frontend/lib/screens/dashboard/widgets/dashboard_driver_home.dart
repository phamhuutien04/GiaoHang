part of '../dashboard_screen.dart';

// ─── Driver Home ──────────────────────────────────────────────────────────────
class _DriverHome extends StatefulWidget {
  const _DriverHome({required this.name, required this.onOpenMap});
  final String name;
  final ValueChanged<int> onOpenMap;
  @override
  State<_DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<_DriverHome> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile = _auth.driverProfile();
  late Future<List<dynamic>> _vehicles = _auth.driverVehicles();
  late Future<List<dynamic>> _activity = _auth.driverActivity();
  late Future<List<dynamic>> _offers = _auth.driverOffers();
  bool _savingAvailability = false;
  bool _locating = false;
  String? _currentLocation;
  int _visibleHistoryCount = 4;

  Future<void> _updateCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final location = await getCurrentBrowserLocation();
      final latitude = location['latitude']!;
      final longitude = location['longitude']!;
      await _auth.updateDriverLocation(
        latitude,
        longitude,
        location['accuracy'] ?? 0,
      );
      if (!mounted) return;
      setState(() => _currentLocation =
          '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}');
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Không lấy được vị trí. Hãy cho phép quyền Vị trí trên Chrome.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _reload() => setState(() {
        _profile = _auth.driverProfile();
        _vehicles = _auth.driverVehicles();
        _activity = _auth.driverActivity();
        _offers = _auth.driverOffers();
      });

  Future<void> _toggleAvailability(bool current) async {
    setState(() => _savingAvailability = true);
    try {
      if (!current) {
        await _updateCurrentLocation();
      }
      await _auth.setDriverAvailability(!current);
      _reload();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(!current ? 'Đã bật trạng thái sẵn sàng.' : 'Đã tạm dừng nhận đơn.')));
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _savingAvailability = false);
    }
  }

  Future<void> _editPersonal() async {
    try {
      final user = await _auth.currentUser();
      if (!mounted) return;
      final saved = await showDialog<bool>(
          context: context, builder: (_) => _EditProfileDialog(user: user));
      if (saved == true) _reload();
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  double _grossFee(Map<String, dynamic> item) {
    final gross = double.tryParse((item['deliveryFee'] ?? '').toString());
    if (gross != null && gross > 0) return gross;
    return double.tryParse((item['driverEarning'] ?? 0).toString()) ?? 0;
  }

  double _netEarning(Map<String, dynamic> item) {
    final direct = double.tryParse((item['driverEarning'] ?? '').toString());
    if (direct != null) return direct;
    final gross = double.tryParse((item['deliveryFee'] ?? 0).toString()) ?? 0;
    return (gross * 0.8).roundToDouble();
  }

  String _tripStatusLabel(String status, {bool isRide = false}) => switch (status) {
        'driver_proposed' => 'Chờ nhận chuyến',
        'driver_accepted' => isRide ? 'Đang đến điểm đón' : 'Đang đến điểm lấy',
        'pickup_in_progress' => isRide ? 'Đã đến điểm đón' : 'Đã đến điểm lấy',
        'picked_up' => isRide ? 'Đã đón khách' : 'Đã lấy hàng',
        'delivery_in_progress' => isRide ? 'Đang chở khách' : 'Đang giao hàng',
        'return_in_progress' => 'Đang quay về trả hàng',
        'returned' => 'Đã trả hàng',
        'delivered' => isRide ? 'Hoàn tất chuyến xe' : 'Giao hàng thành công',
        'delivery_failed' => 'Giao thất bại',
        'cancelled' => 'Đã hủy',
        _ => status,
      };

  Future<void> _acceptOffer(int orderId) async {
    try {
      await _auth.acceptDriverOffer(orderId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã nhận đơn! Đang mở bản đồ…')),
      );
      _reload();
      widget.onOpenMap(orderId);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _rejectOffer(int orderId) async {
    try {
      await _auth.rejectDriverOffer(orderId, 'Không phù hợp với lộ trình');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã từ chối đơn.')),
      );
      _reload();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final approved = profile?['approvalStatus'] == 'approved';
          final available = profile?['isAvailable'] == 1 || profile?['isAvailable'] == true;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'Xin chào, ${widget.name} 👋',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                StatusBadge(
                  label: snapshot.hasError
                      ? 'Chưa tải được'
                      : approved
                          ? available ? 'Đang sẵn sàng' : 'Đang tạm nghỉ'
                          : 'Chờ duyệt',
                  color: approved && available ? AppColors.success : AppColors.warning,
                ),
              ]),
              const SizedBox(height: 20),

              // ── Driver hero banner ───────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: AppGradients.driverHero,
                  border: Border.all(
                      color: AppColors.textMuted.withValues(alpha: .2)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: .4),
                        blurRadius: 32,
                        offset: const Offset(0, 12))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BẢNG ĐIỀU KHIỂN TÀI XẾ',
                        style: GoogleFonts.inter(
                          color: AppColors.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        )),
                    const SizedBox(height: 12),
                    Text(
                      approved
                          ? available
                              ? 'Bạn đang sẵn sàng cho chuyến giao mới.'
                              : 'Chủ động bật trạng thái khi bạn sẵn sàng chạy đơn.'
                          : 'Hoàn tất hồ sơ để bắt đầu hành trình.',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      approved
                          ? 'Theo dõi phương tiện và hoạt động giao hàng tại đây.'
                          : 'Hồ sơ tài xế cần được quản trị viên duyệt trước khi nhận đơn.',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary, height: 1.5, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent,
                      )
                    else if (snapshot.hasError)
                      OutlineGlowButton(
                          label: 'Tải lại hồ sơ',
                          icon: Icons.refresh_rounded,
                          onPressed: _reload,
                          height: 44)
                    else
                      GlowButton(
                        label: _savingAvailability
                            ? '...'
                            : available ? 'Tạm dừng nhận đơn' : 'Bật sẵn sàng',
                        icon: available
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        onPressed: _savingAvailability
                            ? null
                            : () => _toggleAvailability(available),
                        isLoading: _savingAvailability,
                        height: 46,
                        gradient: available
                            ? const LinearGradient(
                                colors: [
                                  AppColors.error,
                                  Color(0xFFCC2200)
                                ])
                            : null,
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: _locating ? null : _updateCurrentLocation,
                      icon: Icon(
                          _locating
                              ? Icons.sync_rounded
                              : Icons.my_location_rounded,
                          size: 16,
                          color: AppColors.success),
                      label: Text(
                          _locating
                              ? 'Đang lấy vị trí…'
                              : 'Cập nhật vị trí hiện tại',
                          style: GoogleFonts.inter(
                              color: AppColors.success, fontSize: 13)),
                    ),
                    TextButton.icon(
                      onPressed: _editPersonal,
                      icon: const Icon(Icons.edit_outlined,
                          size: 15, color: AppColors.accent),
                      label: Text('Thông tin cá nhân',
                          style: GoogleFonts.inter(
                              color: AppColors.accent, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              if (_currentLocation != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: AppDeco.card(radius: 14),
                  child: Row(children: [
                    const Icon(Icons.location_on_rounded,
                        color: AppColors.success, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('GPS hiện tại: $_currentLocation',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 12)),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 18),

              // ── Nhận đơn & Đơn đang thực hiện ngay trên Tổng quan ──
              Row(
                children: [
                  Expanded(
                    child: Text('Đơn gần bạn (trong 5 km)',
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        )),
                  ),
                  IconButton(
                    tooltip: 'Tải lại đơn',
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppColors.accent, size: 20),
                  ),
                ],
              ),
              FutureBuilder<List<dynamic>>(
                future: _offers,
                builder: (context, s) {
                  final offers = s.data ?? [];
                  if (s.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator(
                        color: AppColors.accent);
                  }
                  if (offers.isEmpty) {
                    return _EmptyCard(
                        icon: Icons.near_me_outlined,
                        text: available
                            ? 'Đang tìm đơn trong bán kính 5 km.'
                            : 'Bật sẵn sàng để nhận đơn gần bạn.');
                  }
                  return Column(
                    children: offers.map((raw) {
                      final offer = raw as Map<String, dynamic>;
                      final matching =
                          offer['matching'] as Map<String, dynamic>? ?? {};
                      final offerId = (offer['id'] as num).toInt();
                      final isRide = _isRideTrip(offer);
                      final isFood = !isRide &&
                          (offer['isFood'] == true ||
                              offer['businessId'] != null ||
                              (offer['packageDescription'] ?? '')
                                  .toString()
                                  .trim()
                                  .toLowerCase()
                                  .startsWith('[đặt đồ ăn'));
                      final codAmt = (offer['codAmount'] as num?)?.toDouble() ?? 0;
                      final shopPayout =
                          (offer['shopPayoutAmount'] as num?)?.toDouble() ?? 0;
                      final customerCollect =
                          (offer['customerCollectAmount'] as num?)?.toDouble() ??
                              codAmt;
                      final payMethod =
                          (offer['paymentMethod'] ?? 'cod').toString().toLowerCase();
                      String fmtMoney(double v) =>
                          '${v.round().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: AppDeco.card(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      offer['orderCode']?.toString() ??
                                          (isRide
                                              ? 'Chuyến xe'
                                              : (isFood
                                                  ? 'Đơn đồ ăn'
                                                  : 'Đơn giao')),
                                      style: GoogleFonts.inter(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (isRide)
                                      const StatusBadge(
                                        label: 'Chở khách · Xe máy',
                                        color: AppColors.success,
                                        small: true,
                                      )
                                    else if (isFood)
                                      const StatusBadge(
                                        label: 'Đồ ăn',
                                        color: AppColors.gold,
                                        small: true,
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                '${_grossFee(offer).toStringAsFixed(0)} đ',
                                style: GoogleFonts.inter(
                                  color: AppColors.accent,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ]),
                            const SizedBox(height: 6),
                            Text(
                              '${isRide ? 'Đón' : (isFood ? 'Quán' : 'Lấy')}: ${offer['pickupAddress'] ?? 'Chưa cập nhật'}',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${isRide ? 'Đến' : 'Giao'}: ${offer['deliveryAddress'] ?? 'Chưa cập nhật'}',
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary, fontSize: 12),
                            ),
                            if (isFood &&
                                (offer['packageDescription'] ?? '')
                                    .toString()
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                offer['packageDescription'].toString().trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: AppColors.gold,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (isFood && shopPayout > 0) ...[
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    'Trả quán: ${fmtMoney(shopPayout)}',
                                    style: GoogleFonts.inter(
                                      color: AppColors.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    payMethod == 'wallet' || customerCollect <= 0
                                        ? 'Khách đã trả Ví (0 đ)'
                                        : 'Thu khách: ${fmtMoney(customerCollect)}',
                                    style: GoogleFonts.inter(
                                      color: payMethod == 'wallet' ||
                                              customerCollect <= 0
                                          ? AppColors.success
                                          : AppColors.warning,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ] else if (!isFood && codAmt > 0) ...[
                              const SizedBox(height: 3),
                              Text(
                                'Thu hộ COD: ${fmtMoney(codAmt)}',
                                style: GoogleFonts.inter(
                                  color: AppColors.warning,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(
                                child: Text(
                                  '${matching['distanceKm'] ?? '?'} km · ${matching['etaMinutes'] ?? '?'} phút đến ${isRide ? 'điểm đón' : 'điểm lấy'}',
                                  style: GoogleFonts.inter(
                                    color: AppColors.success,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () => _rejectOffer(offerId),
                                child: const Text('Từ chối'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () => _acceptOffer(offerId),
                                child: Text(isRide ? 'Nhận chuyến' : 'Nhận đơn'),
                              ),
                            ]),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 18),

              // ── Đơn đang thực hiện ───────────────────
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, s) {
                  final activeTrips = (s.data ?? [])
                      .whereType<Map<String, dynamic>>()
                      .where((o) => const {
                            'driver_accepted',
                            'pickup_in_progress',
                            'picked_up',
                            'delivery_in_progress',
                          }.contains(o['currentStatus']?.toString() ?? ''))
                      .toList();
                  if (activeTrips.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Đơn đang thực hiện',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          )),
                      const SizedBox(height: 10),
                      ...activeTrips.map((trip) {
                        final id = (trip['id'] as num).toInt();
                        final status = trip['currentStatus']?.toString() ?? '';
                        final isRide = _isRideTrip(trip);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: AppDeco.card(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    trip['orderCode']?.toString() ??
                                        (isRide ? 'Chuyến xe' : 'Đơn giao'),
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                StatusBadge(
                                  label: _tripStatusLabel(status, isRide: isRide),
                                  color: AppColors.accent,
                                  small: true,
                                ),
                              ]),
                              const SizedBox(height: 6),
                              Text(
                                '${isRide ? 'Đón' : 'Lấy'}: ${trip['pickupAddress'] ?? 'Chưa cập nhật'}',
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${isRide ? 'Đến' : 'Giao'}: ${trip['deliveryAddress'] ?? 'Chưa cập nhật'}',
                                style: TextStyle(
                                    color: AppColors.textPrimary, fontSize: 12),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: () => widget.onOpenMap(id),
                                  icon: const Icon(Icons.navigation_rounded,
                                      size: 18),
                                  label: const Text('Mở bản đồ & Điều hướng'),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 14),
                    ],
                  );
                },
              ),

              // ── Metrics ──────────────────────────────
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  final vehicles = s.data ?? [];
                  final approved = vehicles
                      .where((v) =>
                          (v as Map<String, dynamic>)['reviewStatus'] ==
                          'approved')
                      .length;
                  final metrics = [
                    MetricCard(
                      icon: Icons.directions_car_outlined,
                      label: 'Phương tiện',
                      value: '$approved/${vehicles.length}',
                      hint: 'đã được duyệt',
                      accentColor: AppColors.accent,
                    ),
                    MetricCard(
                      icon: Icons.star_outline_rounded,
                      label: 'Đánh giá',
                      value: profile?['rating']?.toString() ?? '--',
                      hint: 'điểm tài xế',
                      accentColor: AppColors.gold,
                    ),
                    MetricCard(
                      icon: Icons.task_alt_rounded,
                      label: 'Hoàn tất',
                      value: profile?['completedOrders']?.toString() ?? '0',
                      hint: 'chuyến giao',
                      accentColor: AppColors.success,
                    ),
                  ];
                  return LayoutBuilder(builder: (context, constraints) {
                    const gap = 12.0;
                    final columns = ((constraints.maxWidth + gap) / 126).floor().clamp(1, 3);
                    final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final card in metrics) SizedBox(width: width, child: card),
                    ]);
                  });
                },
              ),
              const SizedBox(height: 22),

              // ── Vehicles ─────────────────────────────
              Row(children: [
                Expanded(
                  child: Text('Phương tiện của tôi',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      )),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _DriverVehicleForm(onSaved: _reload).show(context),
                  icon: const Icon(Icons.add, color: AppColors.accent, size: 16),
                  label: Text('Thêm xe',
                      style: GoogleFonts.inter(color: AppColors.accent)),
                ),
              ]),
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting)
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  if (s.hasError)
                    return Text('Không tải được danh sách phương tiện.',
                        style: GoogleFonts.inter(color: AppColors.textMuted));
                  final vehicles = s.data ?? [];
                  if (vehicles.isEmpty)
                    return _EmptyCard(
                        icon: Icons.directions_car_outlined,
                        text: 'Chưa đăng ký phương tiện.');
                  return Column(
                    children: vehicles.map((raw) {
                      final v = raw as Map<String, dynamic>;
                      final status = v['reviewStatus'] as String? ?? 'pending';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: AppDeco.card(),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.iconBox(
                                AppColors.accent.withValues(alpha: .12)),
                            child: const Icon(Icons.two_wheeler,
                                color: AppColors.accent, size: 20),
                          ),
                          title: Text(v['plateNumber'] as String? ?? 'Xe',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              )),
                          subtitle: Text(v['vehicleType'] as String? ?? '',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusBadge(
                                label: status == 'approved'
                                    ? 'Đã duyệt'
                                    : status == 'rejected'
                                        ? 'Từ chối'
                                        : 'Chờ duyệt',
                                color: status == 'approved'
                                    ? AppColors.success
                                    : status == 'rejected'
                                        ? AppColors.error
                                        : AppColors.warning,
                                small: true,
                              ),
                              PopupMenuButton<String>(
                                color: AppColors.surfaceElevated,
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _DriverVehicleForm(onSaved: _reload)
                                        .show(context, vehicle: v);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Chỉnh sửa',
                                        style: GoogleFonts.inter(
                                            color: AppColors.textPrimary)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 20),

              // ── Recent activity ───────────────────────
              Text('Lịch sử chuyến',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting) {
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  }
                  if (s.hasError) {
                    return const _EmptyCard(
                        icon: Icons.history, text: 'Không tải được lịch sử.');
                  }
                  final orders = (s.data ?? [])
                      .whereType<Map<String, dynamic>>()
                      .where((o) =>
                          (o['currentStatus'] ?? o['status'] ?? '')
                              .toString() !=
                          'driver_proposed')
                      .toList();
                  if (orders.isEmpty) {
                    return const _EmptyCard(
                        icon: Icons.route_outlined,
                        text: 'Chuyến giao hoàn tất sẽ hiển thị tại đây.');
                  }
                  final shownOrders =
                      orders.take(_visibleHistoryCount).toList();
                  final remainingOrders = orders.length - shownOrders.length;
                  return Column(
                    children: [
                      ...shownOrders.map((o) {
                      final status = (o['currentStatus'] ?? o['status'] ?? '')
                          .toString();
                      final isDelivered = status == 'delivered';
                      final isRide = _isRideTrip(o);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: AppDeco.card(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: AppDeco.iconBox(
                                      (isDelivered
                                              ? AppColors.success
                                              : AppColors.accent)
                                          .withValues(alpha: .14)),
                                  child: Icon(
                                    isDelivered
                                        ? Icons.verified_rounded
                                        : (isRide
                                            ? Icons.two_wheeler_rounded
                                            : Icons.local_shipping_outlined),
                                    color: isDelivered
                                        ? AppColors.success
                                        : AppColors.accent,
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
                                        o['orderCode']?.toString() ??
                                            (isRide ? 'Chuyến xe' : 'Đơn giao'),
                                        style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        _tripStatusLabel(status, isRide: isRide),
                                        style: GoogleFonts.inter(
                                          color: isDelivered
                                              ? AppColors.success
                                              : AppColors.warning,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${_netEarning(o).toStringAsFixed(0)} đ',
                                  style: GoogleFonts.inter(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${isRide ? 'Đón' : 'Lấy'}: ${o['pickupAddress'] ?? 'Chưa cập nhật'}',
                              style: TextStyle(
                                  color: AppColors.textSecondary, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${isRide ? 'Đến' : 'Giao'}: ${o['deliveryAddress'] ?? 'Chưa cập nhật'}',
                              style: TextStyle(
                                  color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      );
                    }),
                      if (remainingOrders > 0 || _visibleHistoryCount > 4)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (remainingOrders > 0)
                                OutlinedButton.icon(
                                  onPressed: () => setState(
                                      () => _visibleHistoryCount += 5),
                                  icon: const Icon(Icons.expand_more_rounded,
                                      size: 18),
                                  label: Text(
                                      'Xem thêm (còn $remainingOrders chuyến)'),
                                ),
                              if (remainingOrders > 0 &&
                                  _visibleHistoryCount > 4)
                                const SizedBox(width: 8),
                              if (_visibleHistoryCount > 4)
                                TextButton.icon(
                                  onPressed: () => setState(
                                      () => _visibleHistoryCount = 4),
                                  icon: const Icon(Icons.expand_less_rounded,
                                      size: 18),
                                  label: const Text('Thu gọn'),
                                ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      );
}
